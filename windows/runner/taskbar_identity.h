#ifndef RUNNER_TASKBAR_IDENTITY_H_
#define RUNNER_TASKBAR_IDENTITY_H_

#include <windows.h>

#include <string>

// Returns the full path to the current executable, or an empty string on error.
std::wstring GetCurrentExecutablePath();

// Applies explicit AppUserModelID and relaunch metadata to |window| so Windows
// taskbar grouping and pinning consistently bind to this app identity.
void ApplyWindowTaskbarIdentity(HWND window);

// Clears explicit AppUserModelID and relaunch metadata from |window| prior to
// destruction, per SHGetPropertyStoreForWindow guidance.
void ClearWindowTaskbarIdentity(HWND window);

// Updates any pinned taskbar shortcuts (*.lnk) whose target path matches the
// current executable so their PKEY_AppUserModel_ID matches kAppUserModelId.
// Returns true on success (including when no matching pinned shortcuts exist).
bool SyncPinnedTaskbarShortcuts();

// Returns true if the current process command line includes
// kSyncTaskbarPinFlag as a standalone argument.
bool HasSyncTaskbarPinFlag();

// Returns true if the current process command line includes
// kStartMinimizedFlag as a standalone argument.
bool HasStartMinimizedFlag();

#endif  // RUNNER_TASKBAR_IDENTITY_H_
