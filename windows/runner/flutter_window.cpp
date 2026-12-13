#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <set>
#include <string>
#include <vector>

#include <shellapi.h>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

bool FlutterWindow::start_hidden = false;

// ---------- Application d'arrière-plan ----------
// Fermer la fenêtre la cache seulement : L House (et l'agent) continuent près
// de l'horloge, sans rien dessiner. Clic sur l'icône : la fenêtre revient ;
// clic droit : Ouvrir / Quitter.
namespace {

constexpr UINT kTrayMessage = WM_APP + 1;
constexpr UINT kShowMessage = WM_APP + 2;  // envoyé par une 2e ouverture
bool g_quitting = false;
UINT g_taskbar_created = 0;

void AddTrayIcon(HWND hwnd) {
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hwnd;
  nid.uID = 1;
  nid.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  nid.uCallbackMessage = kTrayMessage;
  nid.hIcon = LoadIcon(GetModuleHandle(nullptr), MAKEINTRESOURCE(IDI_APP_ICON));
  wcscpy_s(nid.szTip, L"L House");
  Shell_NotifyIconW(NIM_ADD, &nid);
}

void RemoveTrayIcon(HWND hwnd) {
  NOTIFYICONDATAW nid = {};
  nid.cbSize = sizeof(nid);
  nid.hWnd = hwnd;
  nid.uID = 1;
  Shell_NotifyIconW(NIM_DELETE, &nid);
}

void ShowFromTray(HWND hwnd) {
  ShowWindow(hwnd, IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(hwnd);
}

void TrayMenu(HWND hwnd) {
  HMENU menu = CreatePopupMenu();
  AppendMenuW(menu, MF_STRING, 1, L"Ouvrir L House");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, 2, L"Quitter L House");
  POINT p;
  GetCursorPos(&p);
  SetForegroundWindow(hwnd);
  const int cmd = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON, p.x,
                                 p.y, 0, hwnd, nullptr);
  DestroyMenu(menu);
  if (cmd == 1) ShowFromTray(hwnd);
  if (cmd == 2) {
    g_quitting = true;
    DestroyWindow(hwnd);
  }
}

}  // namespace

// ---------- Raccourcis système pendant la prise en main ----------
// Crochet clavier bas niveau actif seulement quand l'app le demande et que
// L House est au premier plan : la touche Windows, Alt+Tab, Alt+F4,
// Alt+Échap, Alt+Espace et Ctrl+Échap partent vers l'ordinateur contrôlé au
// lieu d'agir sur ce PC.
namespace {

HHOOK g_hook = nullptr;
HWND g_window = nullptr;
flutter::MethodChannel<flutter::EncodableValue>* g_keys = nullptr;
bool g_win_down = false;
bool g_win_used = false;
std::set<DWORD> g_swallowed;

bool Held(int vk) { return (GetAsyncKeyState(vk) & 0x8000) != 0; }

void SendCombo(int vk, const std::vector<int>& mods) {
  if (!g_keys) return;
  flutter::EncodableList list;
  for (int m : mods) list.push_back(flutter::EncodableValue(m));
  flutter::EncodableMap args{
      {flutter::EncodableValue("vk"), flutter::EncodableValue(vk)},
      {flutter::EncodableValue("mods"), flutter::EncodableValue(list)},
  };
  g_keys->InvokeMethod("combo",
                       std::make_unique<flutter::EncodableValue>(args));
}

LRESULT CALLBACK KeyHook(int code, WPARAM wparam, LPARAM lparam) {
  if (code == HC_ACTION && g_window && GetForegroundWindow() == g_window) {
    auto* k = reinterpret_cast<KBDLLHOOKSTRUCT*>(lparam);
    if (!(k->flags & LLKHF_INJECTED)) {
      const bool down = wparam == WM_KEYDOWN || wparam == WM_SYSKEYDOWN;
      const DWORD vk = k->vkCode;
      if (vk == VK_LWIN || vk == VK_RWIN) {
        if (down) {
          if (!g_win_down) {
            g_win_down = true;
            g_win_used = false;
          }
        } else {
          if (!g_win_used) SendCombo(0x5B, {});  // Windows seule : Démarrer
          g_win_down = false;
        }
        return 1;
      }
      if (!down) {
        if (g_swallowed.erase(vk)) return 1;
      } else {
        const bool alt = (k->flags & LLKHF_ALTDOWN) != 0;
        const bool ctrl = Held(VK_CONTROL);
        const bool system =
            g_win_down ||
            (alt && (vk == VK_TAB || vk == VK_F4 || vk == VK_ESCAPE ||
                     vk == VK_SPACE)) ||
            (ctrl && vk == VK_ESCAPE);
        if (system) {
          if (g_win_down) g_win_used = true;
          std::vector<int> mods;
          if (Held(VK_SHIFT)) mods.push_back(0x10);
          if (ctrl) mods.push_back(0x11);
          if (alt) mods.push_back(0x12);
          if (g_win_down) mods.push_back(0x5B);
          g_swallowed.insert(vk);
          SendCombo(static_cast<int>(vk), mods);
          return 1;
        }
      }
    }
  }
  return CallNextHookEx(g_hook, code, wparam, lparam);
}

void StopKeyHook() {
  if (g_hook) {
    UnhookWindowsHookEx(g_hook);
    g_hook = nullptr;
  }
  g_win_down = false;
  g_win_used = false;
  g_swallowed.clear();
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  g_window = GetHandle();
  keys_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "lhouse/keys",
          &flutter::StandardMethodCodec::GetInstance());
  g_keys = keys_channel_.get();
  keys_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() != "capture") {
          result->NotImplemented();
          return;
        }
        const auto* on = std::get_if<bool>(call.arguments());
        if (on && *on) {
          if (!g_hook) {
            g_hook = SetWindowsHookEx(WH_KEYBOARD_LL, KeyHook,
                                      GetModuleHandle(nullptr), 0);
          }
        } else {
          StopKeyHook();
        }
        result->Success(flutter::EncodableValue(g_hook != nullptr));
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (!start_hidden) this->Show();
  });
  g_taskbar_created = RegisterWindowMessageW(L"TaskbarCreated");
  AddTrayIcon(GetHandle());
  // Raccourcis globaux, même fenêtre cachée : Ctrl+Alt+J mode jeu,
  // Ctrl+Alt+B mode bureau, Ctrl+Alt+T TV seule.
  RegisterHotKey(GetHandle(), 1, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, 'J');
  RegisterHotKey(GetHandle(), 2, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, 'B');
  RegisterHotKey(GetHandle(), 3, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, 'T');

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (GetHandle()) RemoveTrayIcon(GetHandle());
  StopKeyHook();
  g_keys = nullptr;
  g_window = nullptr;
  keys_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  switch (message) {
    case WM_CLOSE:
      if (!g_quitting) {
        ShowWindow(hwnd, SW_HIDE);  // reste en arrière-plan
        return 0;
      }
      break;
    case WM_QUERYENDSESSION:
    case WM_ENDSESSION:
      g_quitting = true;  // arrêt de Windows ou mise à jour
      break;
    case kTrayMessage:
      switch (LOWORD(lparam)) {
        case WM_LBUTTONUP:
        case WM_LBUTTONDBLCLK:
          ShowFromTray(hwnd);
          return 0;
        case WM_RBUTTONUP:
        case WM_CONTEXTMENU:
          TrayMenu(hwnd);
          return 0;
      }
      return 0;
    case kShowMessage:
      ShowFromTray(hwnd);
      return 0;
    case WM_HOTKEY:
      if (g_keys && wparam >= 1 && wparam <= 3) {
        const char* modes[] = {"gaming", "desk", "tv"};
        g_keys->InvokeMethod("hotkey", std::make_unique<flutter::EncodableValue>(
                                           std::string(modes[wparam - 1])));
      }
      return 0;
  }
  if (g_taskbar_created != 0 && message == g_taskbar_created) {
    AddTrayIcon(hwnd);  // l'Explorateur a redémarré
    return 0;
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
