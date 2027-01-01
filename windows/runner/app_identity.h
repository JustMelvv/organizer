#ifndef RUNNER_APP_IDENTITY_H_
#define RUNNER_APP_IDENTITY_H_

// Canonical Windows application identity constants shared across the runner.
// Keep kAppUserModelId in sync with installer/organizer.iss (MyAppUserModelID)
// and lib/platform/notifications/notification_service.dart.
inline constexpr const wchar_t kAppDisplayName[] = L"Organizer";
inline constexpr const wchar_t kAppUserModelId[] = L"dev.personal.Organizer";
inline constexpr const wchar_t kSingleInstanceMutexName[] =
    L"Local\\OrganizerSingleInstanceMutex_v1";
inline constexpr const wchar_t kRestoreWindowMessageName[] =
    L"ORGANIZER_RESTORE_WINDOW_MSG_V1";
inline constexpr const wchar_t kSyncTaskbarPinFlag[] = L"--sync-taskbar-pin";
inline constexpr const wchar_t kStartMinimizedFlag[] = L"--minimized";
inline constexpr const wchar_t kAutostartRunRegSubkey[] =
    L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
inline constexpr const wchar_t kAutostartRunValueName[] = L"Organizer";
inline constexpr const wchar_t kWindowClassName[] =
    L"FLUTTER_RUNNER_WIN32_WINDOW";

#endif  // RUNNER_APP_IDENTITY_H_
