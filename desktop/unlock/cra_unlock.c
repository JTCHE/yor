#include "cra_unlock.h"

// As Chromium asks before it shows a saved password (chrome/browser/password_manager/password_manager_util_win.cc): Windows' window
// takes the password, PIN or card, LsaLogonUser says whether it is right, and only the account Yor runs as opens anything.
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define SECURITY_WIN32
#include <windows.h>
#include <ntsecapi.h>
#include <objbase.h>
#include <security.h>
#include <string.h>
#include <wincred.h>

#pragma comment(lib, "credui.lib")
#pragma comment(lib, "secur32.lib")
#pragma comment(lib, "advapi32.lib")
#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "user32.lib")

typedef union {
  TOKEN_USER user;
  BYTE bytes[sizeof(TOKEN_USER) + SECURITY_MAX_SID_SIZE];
} Person;

static int person_of(HANDLE token, Person *person) {
  DWORD length = 0;
  return GetTokenInformation(token, TokenUser, person, sizeof *person, &length) != 0;
}

// Whether the account has no password: a sign-in without one is then refused for that very reason. Asked once a run, since wrong
// passwords count and can lock an account. One of a domain or of Microsoft Entra always has one.
static int has_no_password(void) {
  static int known = -1;
  if (known >= 0) return known;
  known = 0;
  WCHAR name[CREDUI_MAX_USERNAME_LENGTH + 1], computer[MAX_COMPUTERNAME_LENGTH + 1];
  ULONG length = ARRAYSIZE(name);
  DWORD computer_length = ARRAYSIZE(computer);
  if (!GetUserNameExW(NameSamCompatible, name, &length) || !GetComputerNameW(computer, &computer_length)) return known;
  WCHAR *user = wcschr(name, L'\\');
  if (!user) return known;
  *user++ = 0;
  if (_wcsicmp(name, computer) != 0) return known;
  HANDLE token = NULL;
  SetLastError(ERROR_SUCCESS);
  if (LogonUserW(user, L".", L"", LOGON32_LOGON_INTERACTIVE, LOGON32_PROVIDER_DEFAULT, &token)) {
    CloseHandle(token);
    known = 1;
  } else {
    known = GetLastError() == ERROR_ACCOUNT_RESTRICTION;
  }
  return known;
}

// ERROR_SUCCESS only when the credentials are right and `me`'s.
static DWORD check(HANDLE lsa, const Person *me, ULONG package, void *credentials, ULONG length) {
  char app[] = "Yor";
  LSA_STRING origin = {sizeof app - 1, sizeof app, app};
  TOKEN_SOURCE source = {"Yor", {0, 0}};
  void *profile = NULL;
  ULONG profile_length = 0;
  LUID session;
  HANDLE token = NULL;
  QUOTA_LIMITS limits;
  NTSTATUS more = 0;
  if (!AllocateLocallyUniqueId(&source.SourceIdentifier)) return ERROR_LOGON_FAILURE;
  NTSTATUS status = LsaLogonUser(lsa, &origin, Interactive, package, credentials, length, NULL, &source, &profile, &profile_length,
                                 &session, &token, &limits, &more);
  if (profile) LsaFreeReturnBuffer(profile);
  if (status != 0) {
    DWORD error = LsaNtStatusToWinError(status);
    return error == ERROR_SUCCESS ? ERROR_LOGON_FAILURE : error;
  }
  Person other;
  int same = token && person_of(token, &other) && EqualSid(me->user.User.Sid, other.user.User.Sid);
  if (token) CloseHandle(token);
  return same ? ERROR_SUCCESS : ERROR_LOGON_FAILURE;
}

int cra_unlock_ask(const uint16_t *title, const uint16_t *message) {
  if (has_no_password()) return CRA_UNLOCK_OPENED;
  HANDLE mine = NULL, lsa = NULL;
  Person me;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &mine)) return CRA_UNLOCK_CANNOT_ASK;
  int known = person_of(mine, &me);
  CloseHandle(mine);
  if (!known || LsaConnectUntrusted(&lsa) != 0) return CRA_UNLOCK_CANNOT_ASK;

  // Over Yor's own window, when it is the one in front.
  HWND front = GetForegroundWindow();
  DWORD process = 0;
  if (front) GetWindowThreadProcessId(front, &process);
  CREDUI_INFOW look = {sizeof look, process == GetCurrentProcessId() ? front : NULL, (PCWSTR)message, (PCWSTR)title, NULL};

  int answer = CRA_UNLOCK_REFUSED;
  DWORD error = ERROR_SUCCESS;
  for (int tries = 0; tries < 3; ++tries) {
    ULONG package = 0, length = 0;
    void *credentials = NULL;
    DWORD asked = CredUIPromptForWindowsCredentialsW(&look, error, &package, NULL, 0, &credentials, &length, NULL, CREDUIWIN_ENUMERATE_CURRENT_USER);
    if (asked != ERROR_SUCCESS) {
      answer = asked == ERROR_CANCELLED ? CRA_UNLOCK_REFUSED : CRA_UNLOCK_CANNOT_ASK;
      break;
    }
    if (!credentials) {
      answer = CRA_UNLOCK_CANNOT_ASK;
      break;
    }
    error = check(lsa, &me, package, credentials, length);
    SecureZeroMemory(credentials, length);
    CoTaskMemFree(credentials);
    if (error == ERROR_SUCCESS) {
      answer = CRA_UNLOCK_OPENED;
      break;
    }
  }
  LsaDeregisterLogonProcess(lsa);
  return answer;
}
#else
int cra_unlock_ask(const uint16_t *title, const uint16_t *message) {
  (void)title, (void)message;
  return CRA_UNLOCK_CANNOT_ASK;
}
#endif
