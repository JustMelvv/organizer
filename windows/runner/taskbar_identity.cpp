#include "taskbar_identity.h"

#include <objbase.h>
#include <propkey.h>
#include <propvarutil.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>

#include <cwchar>
#include <vector>

#include "app_identity.h"

namespace {

std::wstring ExpandAndNormalizePath(const std::wstring& raw_path) {
  if (raw_path.empty()) {
    return L"";
  }

  std::wstring expanded = raw_path;
  const DWORD needed = ::ExpandEnvironmentStringsW(raw_path.c_str(), nullptr, 0);
  if (needed > 0) {
    std::vector<wchar_t> buf(needed);
    const DWORD written =
        ::ExpandEnvironmentStringsW(raw_path.c_str(), buf.data(), needed);
    if (written > 0 && written <= needed) {
      expanded.assign(buf.data());
    }
  }

  const DWORD full_needed =
      ::GetFullPathNameW(expanded.c_str(), 0, nullptr, nullptr);
  if (full_needed == 0) {
    return expanded;
  }
  std::vector<wchar_t> full_buf(full_needed);
  const DWORD full_written = ::GetFullPathNameW(
      expanded.c_str(), full_needed, full_buf.data(), nullptr);
  if (full_written == 0 || full_written >= full_needed) {
    return expanded;
  }
  return std::wstring(full_buf.data(), full_written);
}

bool PathsEqualInsensitive(const std::wstring& lhs, const std::wstring& rhs) {
  if (lhs.empty() || rhs.empty()) {
    return false;
  }
  return ::CompareStringOrdinal(lhs.c_str(), -1, rhs.c_str(), -1, TRUE) ==
         CSTR_EQUAL;
}

HRESULT SetStoreStringProperty(IPropertyStore* store,
                               const PROPERTYKEY& key,
                               const wchar_t* value) {
  PROPVARIANT var;
  HRESULT hr = ::InitPropVariantFromString(value, &var);
  if (FAILED(hr)) {
    return hr;
  }
  hr = store->SetValue(key, var);
  ::PropVariantClear(&var);
  return hr;
}

void ClearStoreProperty(IPropertyStore* store, const PROPERTYKEY& key) {
  PROPVARIANT var;
  ::PropVariantInit(&var);
  store->SetValue(key, var);
}

bool ShortcutMatchesExeAndNeedsAumidUpdate(const std::wstring& shortcut_path,
                                           const std::wstring& normalized_exe) {
  IShellLinkW* link = nullptr;
  HRESULT hr = ::CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(&link));
  if (FAILED(hr) || !link) {
    return false;
  }

  bool needs_update = false;
  IPersistFile* persist = nullptr;
  if (SUCCEEDED(link->QueryInterface(IID_PPV_ARGS(&persist))) && persist) {
    if (SUCCEEDED(persist->Load(shortcut_path.c_str(), STGM_READ))) {
      wchar_t target[MAX_PATH * 2];
      target[0] = L'\0';
      if (SUCCEEDED(link->GetPath(target, ARRAYSIZE(target), nullptr,
                                  SLGP_RAWPATH))) {
        const std::wstring normalized_target = ExpandAndNormalizePath(target);
        if (PathsEqualInsensitive(normalized_target, normalized_exe)) {
          IPropertyStore* store = nullptr;
          if (SUCCEEDED(link->QueryInterface(IID_PPV_ARGS(&store))) && store) {
            PROPVARIANT value;
            ::PropVariantInit(&value);
            bool matches_aumid = false;
            if (SUCCEEDED(store->GetValue(PKEY_AppUserModel_ID, &value))) {
              PWSTR aumid = nullptr;
              if (SUCCEEDED(::PropVariantToStringAlloc(value, &aumid)) &&
                  aumid) {
                matches_aumid = (::wcscmp(aumid, kAppUserModelId) == 0);
                ::CoTaskMemFree(aumid);
              }
              ::PropVariantClear(&value);
            }
            needs_update = !matches_aumid;
            store->Release();
          }
        }
      }
    }
    persist->Release();
  }
  link->Release();
  return needs_update;
}

bool UpdateShortcutAumid(const std::wstring& shortcut_path) {
  IShellLinkW* link = nullptr;
  HRESULT hr = ::CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(&link));
  if (FAILED(hr) || !link) {
    return false;
  }

  bool updated = false;
  IPersistFile* persist = nullptr;
  if (SUCCEEDED(link->QueryInterface(IID_PPV_ARGS(&persist))) && persist) {
    if (SUCCEEDED(persist->Load(shortcut_path.c_str(), STGM_READWRITE))) {
      IPropertyStore* store = nullptr;
      if (SUCCEEDED(link->QueryInterface(IID_PPV_ARGS(&store))) && store) {
        if (SUCCEEDED(SetStoreStringProperty(store, PKEY_AppUserModel_ID,
                                             kAppUserModelId)) &&
            SUCCEEDED(store->Commit()) &&
            SUCCEEDED(persist->Save(shortcut_path.c_str(), TRUE))) {
          ::SHChangeNotify(SHCNE_UPDATEITEM, SHCNF_PATHW | SHCNF_FLUSHNOWAIT,
                           shortcut_path.c_str(), nullptr);
          updated = true;
        }
        store->Release();
      }
    }
    persist->Release();
  }
  link->Release();
  return updated;
}

}  // namespace

std::wstring GetCurrentExecutablePath() {
  std::vector<wchar_t> buffer(MAX_PATH);
  for (;;) {
    const DWORD len = ::GetModuleFileNameW(
        nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    if (len == 0) {
      return L"";
    }
    if (len < buffer.size()) {
      return std::wstring(buffer.data(), len);
    }
    if (buffer.size() >= 32768) {
      return L"";
    }
    buffer.resize(buffer.size() * 2);
  }
}

void ApplyWindowTaskbarIdentity(HWND window) {
  if (!window) {
    return;
  }
  IPropertyStore* store = nullptr;
  if (FAILED(::SHGetPropertyStoreForWindow(window, IID_PPV_ARGS(&store))) ||
      !store) {
    return;
  }

  const std::wstring exe_path = GetCurrentExecutablePath();
  SetStoreStringProperty(store, PKEY_AppUserModel_ID, kAppUserModelId);
  if (!exe_path.empty()) {
    const std::wstring relaunch_command = L"\"" + exe_path + L"\"";
    const std::wstring relaunch_icon = exe_path + L",0";
    SetStoreStringProperty(store, PKEY_AppUserModel_RelaunchCommand,
                           relaunch_command.c_str());
    SetStoreStringProperty(store, PKEY_AppUserModel_RelaunchIconResource,
                           relaunch_icon.c_str());
  }
  SetStoreStringProperty(store, PKEY_AppUserModel_RelaunchDisplayNameResource,
                         kAppDisplayName);
  store->Commit();
  store->Release();
}

void ClearWindowTaskbarIdentity(HWND window) {
  if (!window) {
    return;
  }
  IPropertyStore* store = nullptr;
  if (FAILED(::SHGetPropertyStoreForWindow(window, IID_PPV_ARGS(&store))) ||
      !store) {
    return;
  }

  ClearStoreProperty(store, PKEY_AppUserModel_ID);
  ClearStoreProperty(store, PKEY_AppUserModel_RelaunchCommand);
  ClearStoreProperty(store, PKEY_AppUserModel_RelaunchDisplayNameResource);
  ClearStoreProperty(store, PKEY_AppUserModel_RelaunchIconResource);
  store->Commit();
  store->Release();
}

bool SyncPinnedTaskbarShortcuts() {
  const std::wstring normalized_exe =
      ExpandAndNormalizePath(GetCurrentExecutablePath());
  if (normalized_exe.empty()) {
    return false;
  }

  PWSTR roaming_appdata = nullptr;
  if (FAILED(::SHGetKnownFolderPath(FOLDERID_RoamingAppData, 0, nullptr,
                                    &roaming_appdata)) ||
      !roaming_appdata) {
    return false;
  }

  const std::wstring pinned_dir =
      std::wstring(roaming_appdata) +
      L"\\Microsoft\\Internet Explorer\\Quick Launch\\User Pinned\\TaskBar";
  ::CoTaskMemFree(roaming_appdata);

  const std::wstring pattern = pinned_dir + L"\\*.lnk";
  WIN32_FIND_DATAW find_data{};
  HANDLE find_handle = ::FindFirstFileW(pattern.c_str(), &find_data);
  if (find_handle == INVALID_HANDLE_VALUE) {
    const DWORD err = ::GetLastError();
    return err == ERROR_FILE_NOT_FOUND || err == ERROR_PATH_NOT_FOUND;
  }

  bool all_ok = true;
  do {
    if ((find_data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
      continue;
    }
    const std::wstring shortcut_path =
        pinned_dir + L"\\" + find_data.cFileName;
    if (ShortcutMatchesExeAndNeedsAumidUpdate(shortcut_path, normalized_exe)) {
      if (!UpdateShortcutAumid(shortcut_path)) {
        all_ok = false;
      }
    }
  } while (::FindNextFileW(find_handle, &find_data) != FALSE);

  ::FindClose(find_handle);
  return all_ok;
}

namespace {

bool HasCommandLineFlag(const wchar_t* flag) {
  int argc = 0;
  LPWSTR* argv = ::CommandLineToArgvW(::GetCommandLineW(), &argc);
  if (!argv) {
    return false;
  }
  bool found = false;
  for (int i = 1; i < argc; ++i) {
    if (::wcscmp(argv[i], flag) == 0) {
      found = true;
      break;
    }
  }
  ::LocalFree(argv);
  return found;
}

}  // namespace

bool HasSyncTaskbarPinFlag() {
  return HasCommandLineFlag(kSyncTaskbarPinFlag);
}

bool HasStartMinimizedFlag() {
  return HasCommandLineFlag(kStartMinimizedFlag);
}
