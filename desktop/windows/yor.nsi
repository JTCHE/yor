; Yor's installer for Windows, for the person who runs it alone: no administrator rights, everything under their own
; folders and HKCU. scripts/package-windows.sh makes it. Run again to update. Command line: /S (no questions), /DESKTOP=1
; or 0 (the desktop's shortcut), /D=folder (last, unquoted). Exit codes: 0; 1 cancelled; 2 failed; 3 Yor was open. An installed
; Cra, as Yor was called, gives it its place (takeover.nsh).
; Yor's own updates (desktop/shell/Updates.swift) add /WAIT=process, to begin once it has ended, and /OPEN=1, to open Yor
; after, the old one if it failed.
Unicode true
Target amd64-unicode
!addincludedir "${WORK}"
!include LogicLib.nsh
!include WinVer.nsh
!include x64.nsh
!include FileFunc.nsh
!include Sections.nsh
!include MUI2.nsh
!include Win\COM.nsh
!include Win\Propkey.nsh
!include registration.nsh

Name "${YOR_NAME}"
OutFile "${OUT}"
RequestExecutionLevel user
ManifestDPIAware true
ManifestSupportedOS all
InstallDir "$LOCALAPPDATA\Programs\${YOR_NAME}"
!define UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\${YOR_NAME}"
!define RUN "Software\Microsoft\Windows\CurrentVersion\Run"
; An update goes where Yor is.
InstallDirRegKey HKCU "${UNINSTALL}" "InstallLocation"
; Only a folder with it is ever replaced or removed.
!define MARK ".yor-package"
; Seconds a folder in use is waited for before asking.
!ifndef PATIENCE
  !define PATIENCE 45
!endif
SetCompressor /SOLID lzma
BrandingText " "
ShowInstDetails nevershow
ShowUninstDetails nevershow
VIProductVersion "${VERSION}.0"
VIAddVersionKey ProductName "${YOR_NAME}"
VIAddVersionKey FileDescription "${YOR_NAME} Installer"
VIAddVersionKey CompanyName "${YOR_COMPANY}"
VIAddVersionKey LegalCopyright "${YOR_COMPANY}"
VIAddVersionKey FileVersion "${VERSION}"
VIAddVersionKey ProductVersion "${VERSION}"

!define MUI_ICON "${WORK}/yor.ico"
!define MUI_UNICON "${WORK}/yor.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${WORK}/side.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${WORK}/side.bmp"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_NODESC
!define MUI_PAGE_HEADER_TEXT "$(HeaderTitle)"
!define MUI_PAGE_HEADER_SUBTEXT "$(HeaderText)"
!define MUI_COMPONENTSPAGE_TEXT_TOP "$(PartsTop)"
!define MUI_COMPONENTSPAGE_TEXT_COMPLIST "$(PartsList)"
!define MUI_FINISHPAGE_TITLE "$(DoneTitle)"
!define MUI_FINISHPAGE_TEXT "$(DoneText)"
!define MUI_FINISHPAGE_RUN "$INSTDIR\${YOR_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "$(OpenYor)"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
; The uninstaller's box "Also delete my Yor data", and what its last page says of the data.
Var DataBox
Var DeletesData
Var DataSaid
!define MUI_UNCONFIRMPAGE_TEXT_TOP "$(RemoveTop)"
!define MUI_PAGE_CUSTOMFUNCTION_SHOW un.ShowDataBox
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE un.ReadDataBox
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "$(RemovedTitle)"
!define MUI_FINISHPAGE_TEXT "$DataSaid"
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE English
!insertmacro MUI_LANGUAGE French
!include /CHARSET=UTF8 "${REPO}/desktop/windows/texts.nsh"

Var Suffix
Var OnDesktop
Var Opens
; Half seconds Yor's last processes are still waited for; empty: they aren't.
Var Lingers

!include "${REPO}/desktop/windows/takeover.nsh"

; Ends, with Yor open if that was asked.
!macro Leave code
  SetErrorLevel ${code}
  Call OpenIfAsked
  Quit
!macroend
Function OpenIfAsked
  ${If} $Opens == 1
    ${If} ${FileExists} "$INSTDIR\${YOR_EXE}"
      SetOutPath "$INSTDIR"
      Exec '"$INSTDIR\${YOR_EXE}"'
    ${ElseIf} $Old != ""
    ${AndIf} ${FileExists} "$Old\chrome.exe"
      SetOutPath "$Old"
      Exec '"$Old\chrome.exe"'
    ${EndIf}
    SetOutPath "$TEMP"
  ${EndIf}
FunctionEnd

; Whether `file` can't be written to because it runs: 1 or 0 in $0. A file that isn't there doesn't.
!macro InUse file
  ${If} $0 == 0
  ${AndIf} ${FileExists} "${file}"
    ClearErrors
    FileOpen $1 "${file}" a
    ${If} ${Errors}
      StrCpy $0 1
    ${Else}
      FileClose $1
    ${EndIf}
  ${EndIf}
!macroend

!insertmacro CloseIt ""
!insertmacro CloseIt "un."

; Asks until Yor, or the Cra it takes the place of, is closed. It closes neither without the person's word: a page may hold something
; not sent yet.
!macro AskToClose un
Function ${un}AskToClose
  ${Do}
    StrCpy $0 0
    !insertmacro InUse "$INSTDIR\${YOR_EXE}"
    !insertmacro InUse "$INSTDIR\chrome.dll"
    !insertmacro InUse "$INSTDIR\yor\YorShell.dll"
    !if "${un}" == ""
      ${If} $Old != ""
        !insertmacro InUse "$Old\chrome.exe"
        !insertmacro InUse "$Old\chrome.dll"
        !insertmacro InUse "$Old\cra\CraShell.dll"
      ${EndIf}
    !endif
    ${If} $0 == 0
      ${Break}
    ${EndIf}
    ${If} $Lingers > 0
      IntOp $Lingers $Lingers - 1
      Sleep 500
      ${Continue}
    ${EndIf}
    MessageBox MB_YESNOCANCEL|MB_ICONINFORMATION "$(CloseYor)" /SD IDCANCEL IDYES closes IDNO again
    !if "${un}" == ""
      !insertmacro Leave 3
    !else
      SetErrorLevel 3
      Quit
    !endif
    closes:
    Call ${un}CloseIt
    StrCpy $Lingers 40
    again:
  ${Loop}
FunctionEnd
!macroend
!insertmacro AskToClose ""
!insertmacro AskToClose "un."

; $Suffix: a dot and the MD5 of the person's SID in base 32, as Chromium ends the names that are one person's
; (UserSpecificRegistrySuffix, shell_util.cc). Empty if Windows doesn't answer.
!macro FindSuffix un
Function ${un}FindSuffix
  StrCpy $Suffix ""
  System::Call 'kernel32::GetCurrentProcess()p.r0'
  System::Call 'advapi32::OpenProcessToken(pr0, i8, *p.r1)i.r2'
  ${If} $2 = 0
    Return
  ${EndIf}
  System::Alloc 256
  Pop $3
  StrCpy $5 ""
  System::Call 'advapi32::GetTokenInformation(pr1, i1, pr3, i256, *i.r2)i.r4'   ; TokenUser
  ${If} $4 <> 0
    System::Call '*$3(p.r4)'
    System::Call 'advapi32::ConvertSidToStringSidW(pr4, *p.r6)i.r4'
    ${If} $4 <> 0
      System::Call '*$6(&w256.r5)'
      System::Call 'kernel32::LocalFree(pr6)'
    ${EndIf}
  ${EndIf}
  System::Call 'kernel32::CloseHandle(pr1)'
  ${If} $5 != ""
    StrLen $4 $5
    System::Call 'advapi32::CryptAcquireContextW(*p.r0, p0, p0, i1, i0xF0000000)i.r2'
    System::Call 'advapi32::CryptCreateHash(pr0, i0x8003, p0, i0, *p.r1)i.r2'     ; CALG_MD5
    System::Call 'advapi32::CryptHashData(pr1, mr5, ir4, i0)i.r2'
    System::Call 'advapi32::CryptGetHashParam(pr1, i2, pr3, *i16, i0)i.r2'        ; HP_HASHVAL
    System::Call 'advapi32::CryptDestroyHash(pr1)'
    System::Call 'advapi32::CryptReleaseContext(pr0, i0)'
    ${If} $2 <> 0
      StrCpy $Suffix "."
      StrCpy $4 0   ; bits not written yet
      StrCpy $5 0   ; how many
      ${For} $6 0 15
        IntPtrOp $7 $3 + $6
        System::Call '*$7(&i1.r8)'
        IntOp $8 $8 & 255
        IntOp $4 $4 << 8
        IntOp $4 $4 | $8
        IntOp $5 $5 + 8
        ${DoWhile} $5 >= 5
          IntOp $5 $5 - 5
          IntOp $8 $4 >> $5
          IntOp $8 $8 & 31
          StrCpy $9 "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567" 1 $8
          StrCpy $Suffix "$Suffix$9"
        ${Loop}
        IntOp $4 $4 & 31
      ${Next}
      IntOp $4 $4 << 2   ; 128 bits are 25 letters and 3 bits
      IntOp $4 $4 & 31
      StrCpy $9 "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567" 1 $4
      StrCpy $Suffix "$Suffix$9"
    ${EndIf}
  ${EndIf}
  System::Free $3
FunctionEnd
!macroend
!insertmacro FindSuffix ""
!insertmacro FindSuffix "un."

; A shortcut that Windows counts as Yor's own window's: the same AppUserModelID, so a pinned Yor and its windows are one
; button on the task bar.
Function Shortcut
  Exch $9
  SetOutPath "$INSTDIR"   ; where the shortcut starts it
  CreateShortcut "$9" "$INSTDIR\${YOR_EXE}" "" "$INSTDIR\${YOR_EXE}" 0 SW_SHOWNORMAL "" "${YOR_ABOUT}"
  SetOutPath "$TEMP"
  !insertmacro ComHlpr_CreateInProcInstance ${CLSID_ShellLink} ${IID_IPersistFile} r0 ""
  ${If} $0 P<> 0
    ${IPersistFile::Load} $0 '("$9", ${STGM_READWRITE}).r1'
    ${IUnknown::QueryInterface} $0 '("${IID_IPropertyStore}", .r1)'
    ${If} $1 P<> 0
      System::Call 'oleaut32::SysAllocString(w "${YOR_APP_ID}$Suffix")p.r4'
      System::Call '*${SYSSTRUCT_PROPERTYKEY}(${PKEY_AppUserModel_ID})p.r2'
      System::Call '*(&i2 ${VT_LPWSTR}, &i6 0, p r4, p 0)p.r3'
      ${IPropertyStore::SetValue} $1 '($2, $3)'
      System::Call 'oleaut32::SysFreeString(pr4)'
      System::Free $2
      System::Free $3
      ; And whom Windows starts for a notification clicked once Cra is closed (ToastActivatorCLSID, of type VT_CLSID).
      System::Call '*(&g16 "${CRA_TOAST}")p.r4'
      System::Call '*${SYSSTRUCT_PROPERTYKEY}("{9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3}",26)p.r2'
      System::Call '*(&i2 72, &i6 0, p r4, p 0)p.r3'
      ${IPropertyStore::SetValue} $1 '($2, $3)'
      ${IPropertyStore::Commit} $1 ""
      System::Free $2
      System::Free $3
      System::Free $4
      ${IUnknown::Release} $1 ""
      ${IPersistFile::Save} $0 '("$9", 1)'
    ${EndIf}
    ${IUnknown::Release} $0 ""
  ${EndIf}
  Pop $9
FunctionEnd

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_OK|MB_ICONSTOP "$(NeedsWindows)" /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  Call FindCra
  ReadRegDWORD $OnDesktop HKCU "${UNINSTALL}" "DesktopShortcut"
  ${If} $Old != ""
  ${AndIf} $OnDesktop != 1
    ReadRegDWORD $OnDesktop HKCU "${OLD_UNINSTALL}" "DesktopShortcut"
  ${EndIf}
  ${GetParameters} $0
  ClearErrors
  ${GetOptions} $0 "/DESKTOP=" $1
  ${IfNot} ${Errors}
    StrCpy $OnDesktop $1
  ${EndIf}
  ClearErrors
  ${GetOptions} $0 "/OPEN=" $Opens
  ClearErrors
  ${GetOptions} $0 "/WAIT=" $1
  ${IfNot} ${Errors}
    StrCpy $Lingers 40
    System::Call 'kernel32::OpenProcess(i0x00100000, i0, i$1)p.r2'   ; SYNCHRONIZE
    ${If} $2 P<> 0
      System::Call 'kernel32::WaitForSingleObject(pr2, i120000)'
      System::Call 'kernel32::CloseHandle(pr2)'
    ${EndIf}
  ${EndIf}
  ${If} $OnDesktop == 1
    !insertmacro SelectSection 1
  ${EndIf}
  ; Something of the person's is there under this name.
  ${If} ${FileExists} "$INSTDIR\*.*"
  ${AndIfNot} ${FileExists} "$INSTDIR\${MARK}"
    ${DirState} "$INSTDIR" $0
    ${If} $0 == 1
      MessageBox MB_OK|MB_ICONSTOP "$(NotYors)" /SD IDOK
      SetErrorLevel 2
      Quit
    ${EndIf}
  ${EndIf}
FunctionEnd

Section "Yor" Main
  SectionIn RO
  Call AskToClose
  ; The new version is whole before the old one goes: an update cut short leaves a Yor that works.
  RMDir /r "$INSTDIR.yor-new"
  RMDir /r "$INSTDIR.yor-old"
  SetOutPath "$INSTDIR.yor-new"
  ClearErrors
  File /r "${YOR}/*"
  File "/oname=${MARK}" "${WORK}/mark"
  File "/oname=yor\version" "${WORK}/version"
  File "/oname=LICENSE.txt" "${REPO}/LICENSE"
  SetOutPath "$INSTDIR.yor-new\licenses"
  File /r "${REPO}/resources/licenses/*"
  WriteUninstaller "$INSTDIR.yor-new\uninstall.exe"
  SetOutPath "$TEMP"
  ${If} ${Errors}
    RMDir /r "$INSTDIR.yor-new"
    MessageBox MB_OK|MB_ICONSTOP "$(NotWritten)" /SD IDOK
    !insertmacro Leave 2
  ${EndIf}
  ; Opened again meanwhile?
  Call AskToClose
  ; The programs agents started hold files here, and start again by themselves.
  nsExec::Exec 'taskkill /F /IM yor-mcp.exe'
  Pop $R0
  ClearErrors
  ; Windows' antivirus reads the new files for a while, and a folder with an open file in it can't be renamed.
  StrCpy $R0 0
  ${Do}
    ClearErrors
    ${If} ${FileExists} "$INSTDIR\${MARK}"
      Rename "$INSTDIR" "$INSTDIR.yor-old"
    ${Else}
      RMDir "$INSTDIR"   ; an empty one
      ClearErrors
    ${EndIf}
    ${IfNot} ${Errors}
      Rename "$INSTDIR.yor-new" "$INSTDIR"
      ${IfNot} ${Errors}
        ${Break}
      ${EndIf}
      Rename "$INSTDIR.yor-old" "$INSTDIR"
    ${EndIf}
    IntOp $R0 $R0 + 1
    ${If} $R0 < ${PATIENCE}
      Sleep 1000
      ${Continue}
    ${EndIf}
    ; Still held. With no Yor there yet, a copy does as well: files being read can be copied.
    ${IfNot} ${FileExists} "$INSTDIR\${MARK}"
      ClearErrors
      CopyFiles /SILENT "$INSTDIR.yor-new\*.*" "$INSTDIR"
      ${IfNot} ${Errors}
      ${AndIf} ${FileExists} "$INSTDIR\chrome.dll"
      ${AndIf} ${FileExists} "$INSTDIR\${MARK}"
        RMDir /r "$INSTDIR.yor-new"
        ${Break}
      ${EndIf}
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONINFORMATION "$(FolderInUse)" /SD IDCANCEL IDRETRY again
    RMDir /r "$INSTDIR.yor-new"
    !insertmacro Leave 2
    again:
  ${Loop}
  RMDir /r "$INSTDIR.yor-old"

  Call FindSuffix
  Call TakeOver
  !insertmacro YorRegister
  Push "$SMPROGRAMS\${YOR_NAME}.lnk"
  Call Shortcut
  WriteRegStr HKCU "${UNINSTALL}" "DisplayName" "${YOR_NAME}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayIcon" "$INSTDIR\${YOR_EXE},0"
  WriteRegStr HKCU "${UNINSTALL}" "Publisher" "${YOR_COMPANY}"
  WriteRegStr HKCU "${UNINSTALL}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTALL}" "UninstallString" '"$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "${UNINSTALL}" "QuietUninstallString" '"$INSTDIR\uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNINSTALL}" "EstimatedSize" ${SIZE}
  WriteRegDWORD HKCU "${UNINSTALL}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTALL}" "NoRepair" 1
  ; One it made before and isn't wanted now goes. The next section makes it.
  ReadRegDWORD $0 HKCU "${UNINSTALL}" "DesktopShortcut"
  ${If} $0 == 1
  ${AndIfNot} ${SectionIsSelected} 1
    Delete "$DESKTOP\${YOR_NAME}.lnk"
  ${EndIf}
  WriteRegDWORD HKCU "${UNINSTALL}" "DesktopShortcut" 0
SectionEnd

Section /o "$(OnDesktop)" DesktopShortcut
  Push "$DESKTOP\${YOR_NAME}.lnk"
  Call Shortcut
  WriteRegDWORD HKCU "${UNINSTALL}" "DesktopShortcut" 1
SectionEnd

Section
  System::Call 'shell32::SHChangeNotify(i0x08000000, i0, p0, p0)'   ; the kinds of files changed
  Call OpenIfAsked
SectionEnd

; In $0's place on the stack: 1 when that command, a key under HKCU, opens the Yor being removed.
Function un.Ours
  Exch $0
  Push $1
  Push $2
  ReadRegStr $1 HKCU $0 ""
  StrCpy $0 0
  StrLen $2 "$INSTDIR\${YOR_EXE}"
  ${If} $1 != ""
    StrCpy $1 $1 "" 1
    StrCpy $1 $1 $2
    ${If} $1 == "$INSTDIR\${YOR_EXE}"
      StrCpy $0 1
    ${EndIf}
  ${EndIf}
  Pop $2
  Pop $1
  Exch $0
FunctionEnd

; "Open Yor at login", and what Chromium may have put there: every value of Run that starts this Yor.
Function un.NoLogin
  StrCpy $0 0
  ${Do}
    ClearErrors
    EnumRegValue $1 HKCU "${RUN}" $0
    ${If} ${Errors}
      ${Break}
    ${EndIf}
    ReadRegStr $2 HKCU "${RUN}" $1
    StrLen $3 '"$INSTDIR\${YOR_EXE}"'
    StrCpy $2 $2 $3
    ${If} $1 != ""
    ${AndIf} $2 == '"$INSTDIR\${YOR_EXE}"'
      DeleteRegValue HKCU "${RUN}" $1
      DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run" $1
    ${Else}
      IntOp $0 $0 + 1
    ${EndIf}
  ${Loop}
FunctionEnd

; The box under the page's text, unticked. Its page is never there when silent, so nothing else can ask for it.
Function un.ShowDataBox
  System::Call '*(i 0, i 72, i 300, i 98)p.r1'   ; in the page's own units
  System::Call 'user32::MapDialogRect(p$mui.UnConfirmPage, pr1)'
  System::Call '*$1(i.r2, i.r3, i.r4, i.r5)'
  System::Free $1
  IntOp $4 $4 - $2
  IntOp $5 $5 - $3
  StrCpy $0 "$(DataBox)"
  ; A child, shown, reached with Tab, that ticks itself, on several lines, its box by the first.
  System::Call 'user32::CreateWindowExW(i0, w"BUTTON", wr0, i0x50012403, ir2, ir3, ir4, ir5, p$mui.UnConfirmPage, i1300, p0, p0)p.r6'
  StrCpy $DataBox $6
  SendMessage $mui.UnConfirmPage.Text ${WM_GETFONT} 0 0 $0
  SendMessage $DataBox ${WM_SETFONT} $0 1
FunctionEnd
Function un.ReadDataBox
  SendMessage $DataBox ${BM_GETCHECK} 0 0 $DeletesData
FunctionEnd

; Deletes the folder $0 and all in it. A link goes, what it leads to stays. Errors are left for the caller to see.
Function un.DeleteTree
  Push $1
  Push $2
  Push $3
  Push $4
  FindFirst $1 $2 "$0\*"
  ${DoWhile} $2 != ""
    ${If} $2 != "."
    ${AndIf} $2 != ".."
      System::Call 'kernel32::GetFileAttributesW(w"$0\$2")i.r3'
      IntOp $4 $3 & 0x1   ; FILE_ATTRIBUTE_READONLY
      ${If} $4 <> 0
        System::Call 'kernel32::SetFileAttributesW(w"$0\$2", i0x80)'
      ${EndIf}
      IntOp $4 $3 & 0x10   ; FILE_ATTRIBUTE_DIRECTORY
      IntOp $3 $3 & 0x400   ; FILE_ATTRIBUTE_REPARSE_POINT
      ${If} $4 = 0
        System::Call 'kernel32::DeleteFileW(w"$0\$2")'
      ${ElseIf} $3 <> 0
        System::Call 'kernel32::RemoveDirectoryW(w"$0\$2")'
      ${Else}
        Push $0
        StrCpy $0 "$0\$2"
        Call un.DeleteTree
        Pop $0
      ${EndIf}
    ${EndIf}
    FindNext $1 $2
  ${Loop}
  FindClose $1
  System::Call 'kernel32::RemoveDirectoryW(wr0)'
  Pop $4
  Pop $3
  Pop $2
  Pop $1
FunctionEnd

; The person's data, $LOCALAPPDATA\Yor and nothing else, once they ticked the box.
Function un.DeleteData
  StrCpy $DataSaid "$(DataStays)"
  ${If} ${Silent}
  ${OrIf} $DeletesData != 1
  ${OrIf} $LOCALAPPDATA == ""
  ${OrIfNot} ${FileExists} "$LOCALAPPDATA\Yor\*.*"
    Return
  ${EndIf}
  System::Call 'kernel32::GetFileAttributesW(w"$LOCALAPPDATA\Yor")i.r0'
  IntOp $0 $0 & 0x400
  ${If} $0 <> 0
    StrCpy $DataSaid "$(DataIsLink)"
    Return
  ${EndIf}
  ; Another Yor, from another folder, may use it. Under another name first: Windows refuses that while a file in it is open,
  ; so all of it goes or none.
  StrCpy $1 0
  ${Do}
    GetTempFileName $2 "$LOCALAPPDATA"
    Delete $2
    ClearErrors
    Rename "$LOCALAPPDATA\Yor" "$2"
    ${IfNot} ${Errors}
      ${Break}
    ${EndIf}
    IntOp $1 $1 + 1
    ${If} $1 >= 10
      StrCpy $DataSaid "$(DataInUse)"
      Return
    ${EndIf}
    Sleep 500
  ${Loop}
  ; Past 260 characters too.
  StrCpy $0 "\\?\$2"
  Call un.DeleteTree
  ${If} ${FileExists} "$2\*.*"
    StrCpy $DataSaid "$(DataLeft)"
  ${Else}
    StrCpy $DataSaid "$(DataGone)"
  ${EndIf}
FunctionEnd

Section Uninstall
  nsExec::Exec 'taskkill /F /IM yor-mcp.exe'
  Pop $0
  ClearErrors
  ${IfNot} ${FileExists} "$INSTDIR\${MARK}"
    MessageBox MB_OK|MB_ICONSTOP "$(NotYorsFolder)" /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  Call un.AskToClose
  SetOutPath "$TEMP"
  Call un.FindSuffix
  !insertmacro YorUnregister ""
  !insertmacro YorUnregister "$Suffix"
  !insertmacro YorUnregisterDefaults
  Call un.NoLogin
  ReadRegStr $0 HKCU "${UNINSTALL}" "InstallLocation"
  ${If} $0 == $INSTDIR
    Delete "$SMPROGRAMS\${YOR_NAME}.lnk"
    ReadRegDWORD $1 HKCU "${UNINSTALL}" "DesktopShortcut"
    ${If} $1 == 1
      Delete "$DESKTOP\${YOR_NAME}.lnk"
    ${EndIf}
    DeleteRegKey HKCU "${UNINSTALL}"
  ${EndIf}
  RMDir /r "$INSTDIR"
  RMDir /r "$INSTDIR.yor-old"
  Call un.DeleteData
  System::Call 'shell32::SHChangeNotify(i0x08000000, i0, p0, p0)'
SectionEnd
