; Yor was called Cra until 0.1.0-alpha.4: this is how it takes an installed Cra's place (docs/yor-name.md). The program goes into a folder
; of its own beside the old one, then the person's data and everything that opened Cra is told where Yor is, and last Cra's own
; uninstaller takes away what is left of the program. Cut short at any point, running it again does the rest: Cra's folder, with its
; mark, and its entry in Settings > Apps are the last to go. The data is renamed, never copied or deleted.
!include WordFunc.nsh
!insertmacro WordReplace
!define OLD_MARK ".cra-package"
!define OLD_UNINSTALL "Software\Microsoft\Windows\CurrentVersion\Uninstall\Cra"
!define APPROVED "Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"

; The installed Cra's folder, or empty.
Var Old
; 1 once the person's data is in Yor's folder.
Var Moved

; $Old, and $INSTDIR moved out of its way. An update that Cra itself began names Cra's folder (/D=).
Function FindCra
  StrCpy $Old ""
  ReadRegStr $0 HKCU "${OLD_UNINSTALL}" "InstallLocation"
  ${If} ${FileExists} "$INSTDIR\${OLD_MARK}"
    StrCpy $Old $INSTDIR
  ${ElseIf} $0 != ""
  ${AndIf} ${FileExists} "$0\${OLD_MARK}"
    StrCpy $Old $0
  ${EndIf}
  ReadRegStr $1 HKCU "${UNINSTALL}" "InstallLocation"
  ${If} $Old == ""
    Return
  ${EndIf}
  ${If} $INSTDIR != $Old
  ${AndIf} $INSTDIR != "$LOCALAPPDATA\Programs\${YOR_NAME}"
    Return   ; a folder somebody chose, or the Yor that is there
  ${EndIf}
  ${If} $1 != ""
    StrCpy $INSTDIR $1
    Return
  ${EndIf}
  ${GetParent} $Old $0
  StrCpy $INSTDIR "$0\${YOR_NAME}"
  ${If} ${FileExists} "$INSTDIR\*.*"
  ${AndIfNot} ${FileExists} "$INSTDIR\${MARK}"
    ${DirState} "$INSTDIR" $0
    ${If} $0 == 1
      StrCpy $INSTDIR "$LOCALAPPDATA\Programs\${YOR_NAME}"
    ${EndIf}
  ${EndIf}
FunctionEnd

; Closes the browser that runs from these folders as Windows does when it shuts down: each window is asked, then told, and the browser
; keeps its tabs for the next start. Only once the person said so.
!macro CloseIt un
Function ${un}CloseIt
  StrCpy $1 0
  ${Do}
    System::Call 'user32::FindWindowExW(p0, pr1, w"Chrome_WidgetWin_1", p0)p.r1'
    ${If} $1 P= 0
      ${Break}
    ${EndIf}
    System::Call 'user32::GetWindowThreadProcessId(pr1, *i.r2)'
    System::Call 'kernel32::OpenProcess(i0x1000, i0, ir2)p.r3'   ; PROCESS_QUERY_LIMITED_INFORMATION
    ${If} $3 P<> 0
      StrCpy $4 ""
      System::Call 'kernel32::QueryFullProcessImageNameW(pr3, i0, w.r4, *i${NSIS_MAX_STRLEN})'
      System::Call 'kernel32::CloseHandle(pr3)'
      ${If} $4 == "$INSTDIR\${YOR_EXE}"
      !if "${un}" == ""
      ${OrIf} $4 == "$Old\chrome.exe"
      !endif
        ; WM_QUERYENDSESSION, then WM_ENDSESSION, both with ENDSESSION_CLOSEAPP.
        System::Call 'user32::SendMessageTimeoutW(pr1, i0x11, p0, p1, i2, i5000, *p.r5)p.r6'
        ${If} $6 P<> 0
        ${AndIf} $5 P<> 0
          System::Call 'user32::SendMessageTimeoutW(pr1, i0x16, p1, p1, i2, i15000, *p.r5)'
        ${EndIf}
      ${EndIf}
    ${EndIf}
  ${Loop}
FunctionEnd
!macroend

; On the stack: a command or a path of Cra's, then the same of Yor's.
Function Renamed
  Exch $0
  ${WordReplace} $0 "$Old\chrome.exe" "$INSTDIR\${YOR_EXE}" "+" $0
  ${WordReplace} $0 "$Old\chrome_proxy.exe" "$INSTDIR\yor_proxy.exe" "+" $0
  ${WordReplace} $0 "$Old\chrome_pwa_launcher.exe" "$INSTDIR\yor_pwa_launcher.exe" "+" $0
  ${WordReplace} $0 "$Old\" "$INSTDIR\" "+" $0
  ${If} $Moved == 1
    ${WordReplace} $0 "$LOCALAPPDATA\Cra\" "$LOCALAPPDATA\Yor\" "+" $0
  ${EndIf}
  Exch $0
FunctionEnd

; The person's data, unless Yor has some already: then Cra's stays as it is. Windows refuses while a file of it is open, and then
; all of it stays; yor.exe tries again at each start and uses Cra's until then (yor_data_folder.h).
Function TakeData
  StrCpy $Moved 0
  ${IfNot} ${FileExists} "$LOCALAPPDATA\Cra\*.*"
    ${If} ${FileExists} "$LOCALAPPDATA\Yor\moved-from-cra.txt"
      StrCpy $Moved 1   ; by an installer that didn't finish, or by yor.exe
    ${EndIf}
    Return
  ${EndIf}
  RMDir "$LOCALAPPDATA\Yor"   ; an empty one
  ${If} ${FileExists} "$LOCALAPPDATA\Yor\*.*"
    Return
  ${EndIf}
  StrCpy $R0 0
  ${Do}
    ClearErrors
    Rename "$LOCALAPPDATA\Cra" "$LOCALAPPDATA\Yor"
    ${IfNot} ${Errors}
      StrCpy $Moved 1
      ${Break}
    ${EndIf}
    IntOp $R0 $R0 + 1
    ${If} $R0 >= 10
      Return
    ${EndIf}
    Sleep 500
  ${Loop}
  ClearErrors
  FileOpen $0 "$LOCALAPPDATA\Yor\moved-from-cra.txt" w
  ${IfNot} ${Errors}
    FileWrite $0 "This folder was $LOCALAPPDATA\Cra until Cra became Yor. Nothing in it was changed.$\r$\nTo have it back: close Yor, then rename it.$\r$\n"
    FileClose $0
  ${EndIf}
  ; What Chromium keeps in the registry beside it: the settings that programs must not change behind the person's back are checked
  ; against it, and would be put back to the usual ones.
  EnumRegKey $0 HKCU "Software\Yor\PreferenceMACs" 0
  ${If} $0 == ""
    System::Call 'advapi32::RegCreateKeyW(p0x80000001, w"Software\Yor", *p.r1)i.r0'
    ${If} $0 = 0
      System::Call 'shlwapi::SHCopyKeyW(p0x80000001, w"Software\Cra", pr1, i0)'
      System::Call 'advapi32::RegCloseKey(pr1)'
    ${EndIf}
  ${EndIf}
FunctionEnd

; The shortcut $9, if it opens Cra or a site installed as an app in it: the same one, for Yor. A pinned one keeps its file's name, by
; which the task bar knows it.
Function RetargetOne
  !insertmacro ComHlpr_CreateInProcInstance ${CLSID_ShellLink} ${IID_IShellLink} r0 ""
  ${If} $0 P= 0
    Return
  ${EndIf}
  ${IUnknown::QueryInterface} $0 '("${IID_IPersistFile}", .r1)'
  ${If} $1 P<> 0
    ${IPersistFile::Load} $1 '("$9", ${STGM_READWRITE}).r2'
    StrCpy $3 ""
    ${IShellLink::GetPath} $0 '(.r3, ${NSIS_MAX_STRLEN}, 0, 4).r2'   ; SLGP_RAWPATH
    StrLen $4 "$Old\"
    StrCpy $5 $3 $4
    ${If} $5 == "$Old\"
      Push $3
      Call Renamed
      Pop $3
      ${IShellLink::SetPath} $0 '(r3).r2'
      ${IShellLink::SetWorkingDirectory} $0 '("$INSTDIR").r2'
      StrCpy $3 ""
      ${IShellLink::GetIconLocation} $0 '(.r3, ${NSIS_MAX_STRLEN}, .r4).r2'
      ${If} $3 != ""
        Push $3
        Call Renamed
        Pop $3
        ${IShellLink::SetIconLocation} $0 '(r3, r4).r2'
      ${EndIf}
      ; Its AppUserModelID, which its windows have too: "Cra.…" is "Yor.…".
      ${IUnknown::QueryInterface} $0 '("${IID_IPropertyStore}", .r6)'
      ${If} $6 P<> 0
        System::Call '*${SYSSTRUCT_PROPERTYKEY}(${PKEY_AppUserModel_ID})p.r7'
        System::Call '*(&i2 0, &i6 0, p 0, p 0)p.r8'
        ${IPropertyStore::GetValue} $6 '(r7, r8).r2'
        System::Call '*$8(&i2.r2, &i6, p.r3, p)'
        ${If} $2 = ${VT_LPWSTR}
        ${AndIf} $3 P<> 0
          System::Call '*$3(&w${NSIS_MAX_STRLEN}.r4)'
          StrCpy $5 $4 3
          ${If} $5 == "Cra"
            StrCpy $4 $4 "" 3
            System::Call 'oleaut32::SysAllocString(w "${YOR_APP_ID}$4")p.r4'
            System::Call '*(&i2 ${VT_LPWSTR}, &i6 0, p r4, p 0)p.r5'
            ${IPropertyStore::SetValue} $6 '(r7, r5)'
            ${IPropertyStore::Commit} $6 ""
            System::Call 'oleaut32::SysFreeString(pr4)'
            System::Free $5
          ${EndIf}
        ${EndIf}
        System::Call 'ole32::PropVariantClear(pr8)'
        System::Free $7
        System::Free $8
        ${IUnknown::Release} $6 ""
      ${EndIf}
      ${IPersistFile::Save} $1 '("$9", 1).r2'
    ${EndIf}
    ${IUnknown::Release} $1 ""
  ${EndIf}
  ${IUnknown::Release} $0 ""
FunctionEnd

; Every shortcut in the folder on the stack, and in its folders.
Function Retarget
  Exch $R1
  Push $R2
  Push $R3
  FindFirst $R2 $R3 "$R1\*"
  ${DoWhile} $R3 != ""
    ${If} $R3 != "."
    ${AndIf} $R3 != ".."
      ${If} ${FileExists} "$R1\$R3\*.*"
        ; Not through a link to another folder.
        System::Call 'kernel32::GetFileAttributesW(w"$R1\$R3")i.r0'
        IntOp $0 $0 & 0x400
        ${If} $0 = 0
          Push "$R1\$R3"
          Call Retarget
        ${EndIf}
      ${Else}
        StrCpy $0 $R3 "" -4
        ${If} $0 == ".lnk"
          StrCpy $9 "$R1\$R3"
          Call RetargetOne
        ${EndIf}
      ${EndIf}
    ${EndIf}
    FindNext $R2 $R3
  ${Loop}
  FindClose $R2
  Pop $R3
  Pop $R2
  Pop $R1
FunctionEnd

; The value `name` of the key $R1, if it names Cra's program or its data.
!macro RetargetValue key name
  ReadRegStr $0 HKCU "${key}" "${name}"
  ${If} $0 != ""
    Push $0
    Call Renamed
    Pop $1
    ${If} $1 != $0
      WriteRegStr HKCU "${key}" "${name}" $1
    ${EndIf}
  ${EndIf}
!macroend
Function RetargetRegistry
  ; Sites installed as apps, in Settings > Apps.
  StrCpy $R2 0
  ${Do}
    EnumRegKey $R1 HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall" $R2
    ${If} $R1 == ""
      ${Break}
    ${EndIf}
    ${If} $R1 != "Cra"
    ${AndIf} $R1 != "${YOR_NAME}"
      !insertmacro RetargetValue "Software\Microsoft\Windows\CurrentVersion\Uninstall\$R1" "UninstallString"
      !insertmacro RetargetValue "Software\Microsoft\Windows\CurrentVersion\Uninstall\$R1" "QuietUninstallString"
      !insertmacro RetargetValue "Software\Microsoft\Windows\CurrentVersion\Uninstall\$R1" "ModifyPath"
      !insertmacro RetargetValue "Software\Microsoft\Windows\CurrentVersion\Uninstall\$R1" "DisplayIcon"
    ${EndIf}
    IntOp $R2 $R2 + 1
  ${Loop}
  ; The files and links those sites open: "Cra." and a number.
  StrCpy $R2 0
  ${Do}
    EnumRegKey $R1 HKCU "Software\Classes" $R2
    ${If} $R1 == ""
      ${Break}
    ${EndIf}
    StrCpy $0 $R1 4
    ${If} $0 == "Cra."
      !insertmacro RetargetValue "Software\Classes\$R1\shell\open\command" ""
      !insertmacro RetargetValue "Software\Classes\$R1\DefaultIcon" ""
      !insertmacro RetargetValue "Software\Classes\$R1\Application" "ApplicationIcon"
    ${EndIf}
    IntOp $R2 $R2 + 1
  ${Loop}
  ; "Open Cra at login", and whether Task Manager has it off.
  ReadRegStr $0 HKCU "${RUN}" "Cra"
  ReadRegStr $2 HKCU "${RUN}" "${YOR_NAME}"
  Push $0
  Call Renamed
  Pop $1
  ${If} $1 != $0
  ${AndIf} $2 == ""
    WriteRegStr HKCU "${RUN}" "${YOR_NAME}" $1
    System::Alloc 64
    Pop $3
    System::Call 'advapi32::RegGetValueW(p0x80000001, w"${APPROVED}", w"Cra", i0xFFFF, p0, pr3, *i64r4)i.r5'
    ${If} $5 = 0
      System::Call 'advapi32::RegSetKeyValueW(p0x80000001, w"${APPROVED}", w"${YOR_NAME}", i3, pr3, ir4)'   ; REG_BINARY
    ${EndIf}
    System::Free $3
  ${EndIf}
FunctionEnd

; Yor's program is in place and Cra closed: Cra's place is Yor's.
Function TakeOver
  Call TakeData
  ${If} $Old == ""
    Return
  ${EndIf}
  ; The class the person's choice of a default browser names, before Cra's uninstaller looks whether it is still its own.
  !insertmacro YorTakesCras
  Push "$SMPROGRAMS"
  Call Retarget
  Push "$DESKTOP"
  Call Retarget
  Push "$APPDATA\Microsoft\Internet Explorer\Quick Launch"
  Call Retarget
  Call RetargetRegistry
  ; Where the programs of sites that open files find the browser: a whole path, without an end.
  ${If} $Moved == 1
  ${AndIf} ${FileExists} "$LOCALAPPDATA\Yor\Chromium\Last Browser"
    FileOpen $0 "$LOCALAPPDATA\Yor\Chromium\Last Browser" w
    FileWriteUTF16LE $0 "$INSTDIR\${YOR_EXE}"
    FileClose $0
  ${EndIf}
  ; Its shortcuts are Yor's own from here (Shortcut).
  Delete "$SMPROGRAMS\Cra.lnk"
  ${If} ${FileExists} "$DESKTOP\Cra.lnk"
    Delete "$DESKTOP\Cra.lnk"
    !insertmacro SelectSection 1
  ${EndIf}
  ${If} ${FileExists} "$Old\uninstall.exe"
    ExecWait '"$Old\uninstall.exe" /S _?=$Old'
  ${EndIf}
  RMDir /r "$Old"
  RMDir /r "$Old.cra-old"
  RMDir /r "$Old.cra-new"
  ; Again if its uninstaller could not run.
  ReadRegStr $0 HKCU "${OLD_UNINSTALL}" "InstallLocation"
  ${If} $0 == $Old
    DeleteRegKey HKCU "${OLD_UNINSTALL}"
  ${EndIf}
FunctionEnd
