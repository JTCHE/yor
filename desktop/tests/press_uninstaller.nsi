; press.exe /TICK=1|0 /SAID=<file>: a person at Cra's uninstaller, for installer_test.py: ticks "Also delete my Cra data" or not,
; removes, writes the last page's text in the file, and finishes. Exit codes: 0; 4 no window; 5 no box; 6 the box began ticked;
; 7 no last page.
Unicode true
!include LogicLib.nsh
!include WinMessages.nsh
!include FileFunc.nsh
Name press
OutFile press.exe
RequestExecutionLevel user
SilentInstall silent
Var Tick
Var Said

!macro Leave code
  SetErrorLevel ${code}
  Quit
!macroend

Section
  ${GetParameters} $0
  ${GetOptions} $0 "/TICK=" $Tick
  ${GetOptions} $0 "/SAID=" $Said
  ; $1: the window; $2: its page; $3: a control.
  ${For} $9 0 100
    FindWindow $1 "#32770" "Cra Uninstall "   ; NSIS ends it with a space.
    ${If} $1 <> 0
      ${Break}
    ${EndIf}
    Sleep 200
  ${Next}
  ${If} $1 = 0
    !insertmacro Leave 4
  ${EndIf}
  Sleep 1000
  FindWindow $2 "#32770" "" $1
  GetDlgItem $3 $2 1300
  ${If} $3 = 0
    !insertmacro Leave 5
  ${EndIf}
  SendMessage $3 ${BM_GETCHECK} 0 0 $4
  ${If} $4 <> 0
    !insertmacro Leave 6
  ${EndIf}
  ${If} $Tick == 1
    SendMessage $3 ${BM_CLICK} 0 0
  ${EndIf}
  GetDlgItem $3 $1 1
  SendMessage $3 ${BM_CLICK} 0 0 /TIMEOUT=60000
  ; The last page's text (MUI's Finish page: 1201 its title, 1202 its text).
  ${For} $9 0 200
    Sleep 200
    FindWindow $2 "#32770" "" $1
    GetDlgItem $3 $2 1202
    ${If} $3 <> 0
      System::Call 'user32::SendMessageW(p$3, i${WM_GETTEXT}, p1000, w.r4)'
      FileOpen $5 $Said w
      FileWriteUTF16LE $5 $4
      FileClose $5
      GetDlgItem $3 $1 1
      SendMessage $3 ${BM_CLICK} 0 0 /TIMEOUT=60000
      !insertmacro Leave 0
    ${EndIf}
  ${Next}
  !insertmacro Leave 7
SectionEnd
