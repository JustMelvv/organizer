#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <shobjidl.h>
#include <windows.h>

#include <cwchar>
#include <string>

#include "app_identity.h"
#include "flutter_window.h"
#include "taskbar_identity.h"
#include "utils.h"

namespace {

BOOL CALLBACK FindOrganizerWindowByExeProc(HWND hwnd, LPARAM lparam) {
  wchar_t class_name[64];
  if (::GetClassNameW(hwnd, class_name, ARRAYSIZE(class_name)) == 0 ||
      ::wcscmp(class_name, kWindowClassName) != 0) {
    return TRUE;
  }

  DWORD pid = 0;
  ::GetWindowThreadProcessId(hwnd, &pid);
  if (pid == 0) {
    return TRUE;
  }

  HANDLE proc = ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (proc == nullptr) {
    return TRUE;
  }

  wchar_t image_path[MAX_PATH * 2];
  DWORD size = ARRAYSIZE(image_path);
  const bool got_path =
      ::QueryFullProcessImageNameW(proc, 0, image_path, &size) != FALSE;
  ::CloseHandle(proc);
  if (!got_path) {
    return TRUE;
  }

  const std::wstring current_exe = GetCurrentExecutablePath();
  if (!current_exe.empty() &&
      ::CompareStringOrdinal(image_path, -1, current_exe.c_str(), -1, TRUE) ==
          CSTR_EQUAL) {
    *reinterpret_cast<HWND*>(lparam) = hwnd;
    return FALSE;
  }
  return TRUE;
}

HWND FindExistingOrganizerWindow() {
  HWND existing = nullptr;
  ::EnumWindows(FindOrganizerWindowByExeProc,
                reinterpret_cast<LPARAM>(&existing));
  if (!existing) {
    existing = ::FindWindowW(kWindowClassName, kAppDisplayName);
  }
  return existing;
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  if (HasSyncTaskbarPinFlag()) {
    const HRESULT com_hr =
        ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    const bool ok = SyncPinnedTaskbarShortcuts();
    if (SUCCEEDED(com_hr)) {
      ::CoUninitialize();
    }
    return ok ? EXIT_SUCCESS : EXIT_FAILURE;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  const bool start_minimized = HasStartMinimizedFlag();

  // Enforce a single running instance and restore existing window from tray.
  HANDLE single_instance_mutex =
      ::CreateMutexW(nullptr, TRUE, kSingleInstanceMutexName);
  if (single_instance_mutex != nullptr &&
      ::GetLastError() == ERROR_ALREADY_EXISTS) {
    if (!start_minimized) {
      const UINT restore_msg =
          ::RegisterWindowMessageW(kRestoreWindowMessageName);
      HWND existing = FindExistingOrganizerWindow();
      if (existing && restore_msg != 0) {
        ::AllowSetForegroundWindow(ASFW_ANY);
        ::PostMessageW(existing, restore_msg, 0, 0);
      }
    }
    ::CloseHandle(single_instance_mutex);
    return EXIT_SUCCESS;
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  ::SetCurrentProcessExplicitAppUserModelID(kAppUserModelId);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_minimized);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 800);
  if (!window.Create(kAppDisplayName, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (single_instance_mutex != nullptr) {
    ::CloseHandle(single_instance_mutex);
  }
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
