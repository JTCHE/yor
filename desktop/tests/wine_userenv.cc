// Wine's GetAllUsersProfileDirectoryW is a stub that says it worked and writes nothing, which Foundation then reads. This
// userenv.dll stands in for Wine's in scripts/test-desktop-shell-windows.sh, and is in no build of Cra.
#include <windows.h>

static BOOL Give(const wchar_t* path, LPWSTR to, LPDWORD size) {
  const DWORD needs = static_cast<DWORD>(lstrlenW(path)) + 1;
  const bool fits = to && *size >= needs;
  *size = needs;
  if (fits) lstrcpyW(to, path);
  if (!fits) SetLastError(ERROR_INSUFFICIENT_BUFFER);
  return fits;
}

extern "C" {
__declspec(dllexport) BOOL WINAPI GetAllUsersProfileDirectoryW(LPWSTR to, LPDWORD size) { return Give(L"C:\\ProgramData", to, size); }
__declspec(dllexport) BOOL WINAPI GetProfilesDirectoryW(LPWSTR to, LPDWORD size) { return Give(L"C:\\users", to, size); }
__declspec(dllexport) BOOL WINAPI GetUserProfileDirectoryW(HANDLE, LPWSTR to, LPDWORD size) {
  wchar_t home[MAX_PATH] = L"";
  GetEnvironmentVariableW(L"USERPROFILE", home, MAX_PATH);
  return Give(home, to, size);
}

// What Chromium takes from it (scripts/test-desktop-browser-windows.sh).
__declspec(dllexport) BOOL WINAPI CreateEnvironmentBlock(LPVOID* block, HANDLE, BOOL) {
  LPWCH from = GetEnvironmentStringsW();
  size_t n = 0;
  while (from[n] || from[n + 1]) ++n;
  *block = HeapAlloc(GetProcessHeap(), 0, (n + 2) * sizeof(wchar_t));
  CopyMemory(*block, from, (n + 2) * sizeof(wchar_t));
  return FreeEnvironmentStringsW(from);
}
__declspec(dllexport) BOOL WINAPI DestroyEnvironmentBlock(LPVOID block) { return HeapFree(GetProcessHeap(), 0, block); }
__declspec(dllexport) BOOL WINAPI RegisterGPNotification(HANDLE, BOOL) { return TRUE; }
__declspec(dllexport) BOOL WINAPI UnregisterGPNotification(HANDLE) { return TRUE; }
__declspec(dllexport) HRESULT WINAPI DeriveAppContainerSidFromAppContainerName(PCWSTR, PSID*) { return E_NOTIMPL; }
__declspec(dllexport) HRESULT WINAPI CreateAppContainerProfile(PCWSTR, PCWSTR, PCWSTR, PSID_AND_ATTRIBUTES, DWORD, PSID*) { return E_NOTIMPL; }
__declspec(dllexport) HRESULT WINAPI DeleteAppContainerProfile(PCWSTR) { return E_NOTIMPL; }
__declspec(dllexport) HRESULT WINAPI GetAppContainerFolderPath(PCWSTR, PWSTR*) { return E_NOTIMPL; }
__declspec(dllexport) HRESULT WINAPI GetAppContainerRegistryLocation(REGSAM, PHKEY) { return E_NOTIMPL; }
__declspec(dllexport) BOOL WINAPI GetProfileType(DWORD* flags) { *flags = 0; return TRUE; }
__declspec(dllexport) BOOL WINAPI ExpandEnvironmentStringsForUserW(HANDLE, LPCWSTR from, LPWSTR to, DWORD size) { return ExpandEnvironmentStringsW(from, to, size) != 0; }
}
