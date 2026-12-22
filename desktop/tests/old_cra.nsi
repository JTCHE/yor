; links.exe <Cra's folder>: the shortcuts one who had Cra has beside the installer's own, for takeover_checks.py: a site installed as an app, a
; pinned Cra and another program's.
Unicode true
Name links
OutFile /work/links.exe
RequestExecutionLevel user
SilentInstall silent
!include FileFunc.nsh
Section
  ${GetParameters} $1
  SetOutPath "$SMPROGRAMS\Chromium Apps"
  CreateShortcut "$SMPROGRAMS\Chromium Apps\Chat.lnk" "$1\chrome_proxy.exe" "--profile-directory=Default --app-id=abc" "$LOCALAPPDATA\Cra\Chromium\Default\Web Applications\chat.ico"
  SetOutPath "$APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"
  CreateShortcut "$APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Cra.lnk" "$1\chrome.exe"
  CreateShortcut "$DESKTOP\Other.lnk" "$WINDIR\notepad.exe"
SectionEnd
