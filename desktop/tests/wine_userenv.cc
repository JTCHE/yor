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
}
