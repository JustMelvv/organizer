#include "flutter_window.h"

#include <optional>
#include <flutter/standard_method_codec.h>
#include <winrt/Windows.UI.Notifications.h>

#include "app_identity.h"
#include "flutter/generated_plugin_registrant.h"
#include "taskbar_identity.h"

#include <string>
#include <vector>

namespace {

bool ReadAutostartEnabled(LSTATUS* error_out) {
  DWORD size_bytes = 0;
  const LSTATUS probe = ::RegGetValueW(
      HKEY_CURRENT_USER, kAutostartRunRegSubkey, kAutostartRunValueName,
      RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ | RRF_NOEXPAND, nullptr, nullptr,
      &size_bytes);
  if (probe == ERROR_FILE_NOT_FOUND || probe == ERROR_PATH_NOT_FOUND) {
    if (error_out) *error_out = ERROR_SUCCESS;
    return false;
  }
  if (probe != ERROR_SUCCESS) {
    if (error_out) *error_out = probe;
    return false;
  }
  if (size_bytes <= sizeof(wchar_t)) {
    if (error_out) *error_out = ERROR_SUCCESS;
    return false;
  }

  std::vector<wchar_t> buffer((size_bytes / sizeof(wchar_t)) + 1, L'\0');
  DWORD read_bytes = static_cast<DWORD>(buffer.size() * sizeof(wchar_t));
  const LSTATUS read = ::RegGetValueW(
      HKEY_CURRENT_USER, kAutostartRunRegSubkey, kAutostartRunValueName,
      RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ | RRF_NOEXPAND, nullptr,
      buffer.data(), &read_bytes);
  if (read == ERROR_FILE_NOT_FOUND || read == ERROR_PATH_NOT_FOUND) {
    if (error_out) *error_out = ERROR_SUCCESS;
    return false;
  }
  if (read != ERROR_SUCCESS) {
    if (error_out) *error_out = read;
    return false;
  }
  if (error_out) *error_out = ERROR_SUCCESS;

  const std::wstring value(buffer.data());
  return value.find_first_not_of(L" \t\r\n") != std::wstring::npos;
}

LSTATUS WriteAutostartEnabled(bool enabled) {
  if (!enabled) {
    HKEY key = nullptr;
    const LSTATUS open_status = ::RegOpenKeyExW(
        HKEY_CURRENT_USER, kAutostartRunRegSubkey, 0, KEY_SET_VALUE, &key);
    if (open_status == ERROR_FILE_NOT_FOUND ||
        open_status == ERROR_PATH_NOT_FOUND) {
      return ERROR_SUCCESS;
    }
    if (open_status != ERROR_SUCCESS) {
      return open_status;
    }
    const LSTATUS del_status =
        ::RegDeleteValueW(key, kAutostartRunValueName);
    ::RegCloseKey(key);
    if (del_status == ERROR_FILE_NOT_FOUND ||
        del_status == ERROR_PATH_NOT_FOUND) {
      return ERROR_SUCCESS;
    }
    return del_status;
  }

  const std::wstring exe_path = GetCurrentExecutablePath();
  if (exe_path.empty()) {
    return ERROR_FILE_NOT_FOUND;
  }
  const std::wstring command =
      L"\"" + exe_path + L"\" " + kStartMinimizedFlag;

  HKEY key = nullptr;
  const LSTATUS create_status = ::RegCreateKeyExW(
      HKEY_CURRENT_USER, kAutostartRunRegSubkey, 0, nullptr,
      REG_OPTION_NON_VOLATILE, KEY_SET_VALUE, nullptr, &key, nullptr);
  if (create_status != ERROR_SUCCESS) {
    return create_status;
  }
  const DWORD byte_count =
      static_cast<DWORD>((command.size() + 1) * sizeof(wchar_t));
  const LSTATUS set_status = ::RegSetValueExW(
      key, kAutostartRunValueName, 0, REG_SZ,
      reinterpret_cast<const BYTE*>(command.c_str()), byte_count);
  ::RegCloseKey(key);
  return set_status;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project,
                             bool start_minimized)
    : project_(project), start_minimized_(start_minimized) {}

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
  notification_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "organizer/windows_notifications",
          &flutter::StandardMethodCodec::GetInstance());
  notification_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() != "status") {
          result->NotImplemented();
          return;
        }
        try {
          using namespace winrt::Windows::UI::Notifications;
          const auto notifier = ToastNotificationManager::CreateToastNotifier(
              kAppUserModelId);
          std::string status;
          switch (notifier.Setting()) {
            case NotificationSetting::Enabled: status = "enabled"; break;
            case NotificationSetting::DisabledForApplication:
              status = "disabledForApplication"; break;
            case NotificationSetting::DisabledForUser:
              status = "disabledForUser"; break;
            case NotificationSetting::DisabledByGroupPolicy:
              status = "disabledByGroupPolicy"; break;
            case NotificationSetting::DisabledByManifest:
              status = "disabledByManifest"; break;
            default: status = "unavailable";
          }
          result->Success(flutter::EncodableValue(status));
        } catch (const winrt::hresult_error& error) {
          result->Error("windows_notifications", winrt::to_string(error.message()));
        }
      });
  autostart_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "organizer/windows_autostart",
          &flutter::StandardMethodCodec::GetInstance());
  autostart_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "isEnabled") {
          LSTATUS error = ERROR_SUCCESS;
          const bool enabled = ReadAutostartEnabled(&error);
          if (error != ERROR_SUCCESS) {
            result->Error(
                "windows_autostart",
                "RegGetValueW failed with code " + std::to_string(error));
            return;
          }
          result->Success(flutter::EncodableValue(enabled));
          return;
        }
        if (call.method_name() == "setEnabled") {
          const auto* args =
              std::get_if<flutter::EncodableMap>(call.arguments());
          bool requested = false;
          bool has_arg = false;
          if (args) {
            const auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<bool>(&it->second)) {
                requested = *val;
                has_arg = true;
              }
            }
          } else if (const auto* val = std::get_if<bool>(call.arguments())) {
            requested = *val;
            has_arg = true;
          }
          if (!has_arg) {
            result->Error("invalid_args", "Expected boolean 'enabled' argument");
            return;
          }
          const LSTATUS status = WriteAutostartEnabled(requested);
          if (status != ERROR_SUCCESS) {
            result->Error(
                "windows_autostart",
                "Failed to update Run registry key (code " +
                    std::to_string(status) + ")");
            return;
          }
          result->Success(flutter::EncodableValue(requested));
          return;
        }
        result->NotImplemented();
      });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    if (!start_minimized_) {
      this->Show();
    }
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  autostart_channel_.reset();
  notification_channel_.reset();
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
