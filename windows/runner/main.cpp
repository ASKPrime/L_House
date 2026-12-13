#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <cwchar>
#include <string>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Une seule L House à la fois : une 2e ouverture fait réapparaître la
  // fenêtre de celle qui tourne en arrière-plan.
  ::CreateMutexW(nullptr, TRUE, L"LHouseSingleInstance");
  if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND other = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"L House");
    if (other) ::PostMessageW(other, WM_APP + 2, 0, 0);
    return EXIT_SUCCESS;
  }

  // Lancée avec Windows, en arrière-plan (icône près de l'horloge).
  FlutterWindow::start_hidden =
      command_line != nullptr && wcsstr(command_line, L"--background") != nullptr;
  if (!::IsDebuggerPresent()) {
    wchar_t exe[MAX_PATH];
    const DWORD n = ::GetModuleFileNameW(nullptr, exe, MAX_PATH);
    if (n > 0 && n < MAX_PATH) {
      std::wstring value = L"\"" + std::wstring(exe) + L"\" --background";
      ::RegSetKeyValueW(HKEY_CURRENT_USER,
                        L"Software\\Microsoft\\Windows\\CurrentVersion\\Run",
                        L"L House", REG_SZ, value.c_str(),
                        static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
    }
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(980, 670);
  if (!window.Create(L"L House", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
