#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>
#include <set>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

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
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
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
