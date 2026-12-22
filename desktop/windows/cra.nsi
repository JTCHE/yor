; Cra's installer for Windows, for the person who runs it alone: no administrator rights, everything under their own
; folders and HKCU. scripts/package-windows.sh makes it. Run again to update. Command line: /S (no questions), /DESKTOP=1
; or 0 (the desktop's shortcut), /D=folder (last, unquoted). Exit codes: 0; 1 cancelled; 2 failed; 3 Cra was open.
; Cra's own updates (desktop/shell/Updates.swift) add /WAIT=process, to begin once it has ended, and /OPEN=1, to open Cra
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

Name "${CRA_NAME}"
OutFile "${OUT}"
RequestExecutionLevel user
ManifestDPIAware true
ManifestSupportedOS all
InstallDir "$LOCALAPPDATA\Programs\${CRA_NAME}"
!define UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\${CRA_NAME}"
!define RUN "Software\Microsoft\Windows\CurrentVersion\Run"
; An update goes where Cra is.
InstallDirRegKey HKCU "${UNINSTALL}" "InstallLocation"
; Only a folder with it is ever replaced or removed.
!define MARK ".cra-package"
; Seconds a folder in use is waited for before asking.
!ifndef PATIENCE
  !define PATIENCE 45
!endif
SetCompressor /SOLID lzma
BrandingText " "
ShowInstDetails nevershow
ShowUninstDetails nevershow
VIProductVersion "${VERSION}.0"
VIAddVersionKey ProductName "${CRA_NAME}"
VIAddVersionKey FileDescription "${CRA_NAME} Installer"
VIAddVersionKey CompanyName "${CRA_COMPANY}"
VIAddVersionKey LegalCopyright "${CRA_COMPANY}"
VIAddVersionKey FileVersion "${VERSION}"
VIAddVersionKey ProductVersion "${VERSION}"

!define MUI_ICON "${WORK}/cra.ico"
!define MUI_UNICON "${WORK}/cra.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${WORK}/side.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${WORK}/side.bmp"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_NODESC
!define MUI_PAGE_HEADER_TEXT "Install Cra"
!define MUI_PAGE_HEADER_SUBTEXT "Version ${VERSION}, for you alone on this computer."
!define MUI_COMPONENTSPAGE_TEXT_TOP "Cra goes into your own folder, so Windows won't ask for an administrator. If Cra is already installed, it is updated and your data is kept."
!define MUI_COMPONENTSPAGE_TEXT_COMPLIST "Install:"
!define MUI_FINISHPAGE_TITLE "Cra is installed"
!define MUI_FINISHPAGE_TEXT "Cra is in the Start menu. To open links in it, choose it in Settings > Apps > Default apps."
!define MUI_FINISHPAGE_RUN "$INSTDIR\chrome.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Open Cra"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
; The uninstaller's box "Also delete my Cra data", and what its last page says of the data.
Var DataBox
Var DeletesData
Var DataSaid
!define MUI_UNCONFIRMPAGE_TEXT_TOP "Cra will be removed from this computer. Your data stays in $LOCALAPPDATA\Cra, and is there again if you install Cra later, unless you tick the box below."
!define MUI_PAGE_CUSTOMFUNCTION_SHOW un.ShowDataBox
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE un.ReadDataBox
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "Cra is removed"
!define MUI_FINISHPAGE_TEXT "$DataSaid"
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE English

Var Suffix
Var OnDesktop
Var Opens
; Half seconds Cra's last processes are still waited for; empty: they aren't.
Var Lingers

; Ends, with Cra open if that was asked.
!macro Leave code
  SetErrorLevel ${code}
  Call OpenIfAsked
  Quit
!macroend
Function OpenIfAsked
  ${If} $Opens == 1
  ${AndIf} ${FileExists} "$INSTDIR\chrome.exe"
    SetOutPath "$INSTDIR"
    Exec '"$INSTDIR\chrome.exe"'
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

; Asks until Cra is closed. It is never closed for the person: a page may hold something not sent yet.
!macro AskToClose un
Function ${un}AskToClose
  ${Do}
    StrCpy $0 0
    !insertmacro InUse "$INSTDIR\chrome.exe"
    !insertmacro InUse "$INSTDIR\chrome.dll"
    !insertmacro InUse "$INSTDIR\cra\CraShell.dll"
    ${If} $0 == 0
      ${Break}
    ${EndIf}
    ${If} $Lingers > 0
      IntOp $Lingers $Lingers - 1
      Sleep 500
      ${Continue}
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONINFORMATION "Cra is open. Close it to continue: your tabs will be there when you open it again.$\r$\n$\r$\nThen choose Retry." /SD IDCANCEL IDRETRY again
    !if "${un}" == ""
      !insertmacro Leave 3
    !else
      SetErrorLevel 3
      Quit
    !endif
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

; A shortcut that Windows counts as Cra's own window's: the same AppUserModelID, so a pinned Cra and its windows are one
; button on the task bar.
Function Shortcut
  Exch $9
  SetOutPath "$INSTDIR"   ; where the shortcut starts it
  CreateShortcut "$9" "$INSTDIR\chrome.exe" "" "$INSTDIR\chrome.exe" 0 SW_SHOWNORMAL "" "${CRA_ABOUT}"
  SetOutPath "$TEMP"
  !insertmacro ComHlpr_CreateInProcInstance ${CLSID_ShellLink} ${IID_IPersistFile} r0 ""
  ${If} $0 P<> 0
    ${IPersistFile::Load} $0 '("$9", ${STGM_READWRITE}).r1'
    ${IUnknown::QueryInterface} $0 '("${IID_IPropertyStore}", .r1)'
    ${If} $1 P<> 0
      System::Call 'oleaut32::SysAllocString(w "${CRA_APP_ID}$Suffix")p.r4'
      System::Call '*${SYSSTRUCT_PROPERTYKEY}(${PKEY_AppUserModel_ID})p.r2'
      System::Call '*(&i2 ${VT_LPWSTR}, &i6 0, p r4, p 0)p.r3'
      ${IPropertyStore::SetValue} $1 '($2, $3)'
      ${IPropertyStore::Commit} $1 ""
      System::Call 'oleaut32::SysFreeString(pr4)'
      System::Free $2
      System::Free $3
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
    MessageBox MB_OK|MB_ICONSTOP "Cra needs 64-bit Windows 10 or later." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  ReadRegDWORD $OnDesktop HKCU "${UNINSTALL}" "DesktopShortcut"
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
      MessageBox MB_OK|MB_ICONSTOP "$INSTDIR has something other than Cra in it. Move it first." /SD IDOK
      SetErrorLevel 2
      Quit
    ${EndIf}
  ${EndIf}
FunctionEnd

Section "Cra" Main
  SectionIn RO
  Call AskToClose
  ; The new version is whole before the old one goes: an update cut short leaves a Cra that works.
  RMDir /r "$INSTDIR.cra-new"
  RMDir /r "$INSTDIR.cra-old"
  SetOutPath "$INSTDIR.cra-new"
  ClearErrors
  File /r "${CRA}/*"
  File "/oname=${MARK}" "${WORK}/mark"
  File "/oname=cra\version" "${WORK}/version"
  File "/oname=LICENSE.txt" "${REPO}/LICENSE"
  SetOutPath "$INSTDIR.cra-new\licenses"
  File /r "${REPO}/resources/licenses/*"
  WriteUninstaller "$INSTDIR.cra-new\uninstall.exe"
  SetOutPath "$TEMP"
  ${If} ${Errors}
    RMDir /r "$INSTDIR.cra-new"
    DetailPrint "Cra could not be written to $INSTDIR."
    MessageBox MB_OK|MB_ICONSTOP "Cra could not be written to $INSTDIR. Is the disk full? Nothing was changed." /SD IDOK
    !insertmacro Leave 2
  ${EndIf}
  ; Opened again meanwhile?
  Call AskToClose
  ; Windows' antivirus reads the new files for a while, and a folder with an open file in it can't be renamed.
  StrCpy $R0 0
  ${Do}
    ClearErrors
    ${If} ${FileExists} "$INSTDIR\${MARK}"
      Rename "$INSTDIR" "$INSTDIR.cra-old"
    ${Else}
      RMDir "$INSTDIR"   ; an empty one
      ClearErrors
    ${EndIf}
    ${IfNot} ${Errors}
      Rename "$INSTDIR.cra-new" "$INSTDIR"
      ${IfNot} ${Errors}
        ${Break}
      ${EndIf}
      Rename "$INSTDIR.cra-old" "$INSTDIR"
    ${EndIf}
    IntOp $R0 $R0 + 1
    ${If} $R0 < ${PATIENCE}
      Sleep 1000
      ${Continue}
    ${EndIf}
    ; Still held. With no Cra there yet, a copy does as well: files being read can be copied.
    ${IfNot} ${FileExists} "$INSTDIR\${MARK}"
      ClearErrors
      CopyFiles /SILENT "$INSTDIR.cra-new\*.*" "$INSTDIR"
      ${IfNot} ${Errors}
      ${AndIf} ${FileExists} "$INSTDIR\chrome.dll"
      ${AndIf} ${FileExists} "$INSTDIR\${MARK}"
        RMDir /r "$INSTDIR.cra-new"
        ${Break}
      ${EndIf}
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONINFORMATION "Another program is using Cra's folder, $INSTDIR. Close it, then choose Retry." /SD IDCANCEL IDRETRY again
    RMDir /r "$INSTDIR.cra-new"
    !insertmacro Leave 2
    again:
  ${Loop}
  RMDir /r "$INSTDIR.cra-old"

  Call FindSuffix
  !insertmacro CraRegister
  Push "$SMPROGRAMS\${CRA_NAME}.lnk"
  Call Shortcut
  WriteRegStr HKCU "${UNINSTALL}" "DisplayName" "${CRA_NAME}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTALL}" "DisplayIcon" "$INSTDIR\chrome.exe,0"
  WriteRegStr HKCU "${UNINSTALL}" "Publisher" "${CRA_COMPANY}"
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
    Delete "$DESKTOP\${CRA_NAME}.lnk"
  ${EndIf}
  WriteRegDWORD HKCU "${UNINSTALL}" "DesktopShortcut" 0
SectionEnd

Section /o "Shortcut on the desktop" DesktopShortcut
  Push "$DESKTOP\${CRA_NAME}.lnk"
  Call Shortcut
  WriteRegDWORD HKCU "${UNINSTALL}" "DesktopShortcut" 1
SectionEnd

Section
  System::Call 'shell32::SHChangeNotify(i0x08000000, i0, p0, p0)'   ; the kinds of files changed
  Call OpenIfAsked
SectionEnd

; In $0's place on the stack: 1 when that command, a key under HKCU, opens the Cra being removed.
Function un.Ours
  Exch $0
  Push $1
  Push $2
  ReadRegStr $1 HKCU $0 ""
  StrCpy $0 0
  StrLen $2 "$INSTDIR\chrome.exe"
  ${If} $1 != ""
    StrCpy $1 $1 "" 1
    StrCpy $1 $1 $2
    ${If} $1 == "$INSTDIR\chrome.exe"
      StrCpy $0 1
    ${EndIf}
  ${EndIf}
  Pop $2
  Pop $1
  Exch $0
FunctionEnd

; "Open Cra at login", and what Chromium may have put there: every value of Run that starts this Cra.
Function un.NoLogin
  StrCpy $0 0
  ${Do}
    ClearErrors
    EnumRegValue $1 HKCU "${RUN}" $0
    ${If} ${Errors}
      ${Break}
    ${EndIf}
    ReadRegStr $2 HKCU "${RUN}" $1
    StrLen $3 '"$INSTDIR\chrome.exe"'
    StrCpy $2 $2 $3
    ${If} $1 != ""
    ${AndIf} $2 == '"$INSTDIR\chrome.exe"'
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
  StrCpy $0 "Also delete my Cra data (spaces, tabs, history, passwords, settings).$\r$\nThis can't be undone."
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

; The person's data, $LOCALAPPDATA\Cra and nothing else, once they ticked the box.
Function un.DeleteData
  StrCpy $DataSaid "Your data is still in $LOCALAPPDATA\Cra. Delete that folder if you don't want to keep it."
  ${If} ${Silent}
  ${OrIf} $DeletesData != 1
  ${OrIf} $LOCALAPPDATA == ""
  ${OrIfNot} ${FileExists} "$LOCALAPPDATA\Cra\*.*"
    Return
  ${EndIf}
  System::Call 'kernel32::GetFileAttributesW(w"$LOCALAPPDATA\Cra")i.r0'
  IntOp $0 $0 & 0x400
  ${If} $0 <> 0
    StrCpy $DataSaid "Your data was not deleted: $LOCALAPPDATA\Cra is a link to another folder. Delete that one yourself if you don't want to keep it."
    Return
  ${EndIf}
  ; Another Cra, from another folder, may use it. Under another name first: Windows refuses that while a file in it is open,
  ; so all of it goes or none.
  StrCpy $1 0
  ${Do}
    GetTempFileName $2 "$LOCALAPPDATA"
    Delete $2
    ClearErrors
    Rename "$LOCALAPPDATA\Cra" "$2"
    ${IfNot} ${Errors}
      ${Break}
    ${EndIf}
    IntOp $1 $1 + 1
    ${If} $1 >= 10
      StrCpy $DataSaid "Your data was not deleted: a program is using $LOCALAPPDATA\Cra. Close it, then delete that folder yourself."
      Return
    ${EndIf}
    Sleep 500
  ${Loop}
  ; Past 260 characters too.
  StrCpy $0 "\\?\$2"
  Call un.DeleteTree
  ${If} ${FileExists} "$2\*.*"
    StrCpy $DataSaid "Some of your data could not be deleted. What is left is in $2."
  ${Else}
    StrCpy $DataSaid "Your data is deleted too."
  ${EndIf}
FunctionEnd

Section Uninstall
  ${IfNot} ${FileExists} "$INSTDIR\${MARK}"
    MessageBox MB_OK|MB_ICONSTOP "$INSTDIR isn't Cra's folder." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
  Call un.AskToClose
  SetOutPath "$TEMP"
  Call un.FindSuffix
  !insertmacro CraUnregister ""
  !insertmacro CraUnregister "$Suffix"
  !insertmacro CraUnregisterDefaults
  Call un.NoLogin
  ReadRegStr $0 HKCU "${UNINSTALL}" "InstallLocation"
  ${If} $0 == $INSTDIR
    Delete "$SMPROGRAMS\${CRA_NAME}.lnk"
    ReadRegDWORD $1 HKCU "${UNINSTALL}" "DesktopShortcut"
    ${If} $1 == 1
      Delete "$DESKTOP\${CRA_NAME}.lnk"
    ${EndIf}
    DeleteRegKey HKCU "${UNINSTALL}"
  ${EndIf}
  RMDir /r "$INSTDIR"
  RMDir /r "$INSTDIR.cra-old"
  Call un.DeleteData
  System::Call 'shell32::SHChangeNotify(i0x08000000, i0, p0, p0)'
SectionEnd
