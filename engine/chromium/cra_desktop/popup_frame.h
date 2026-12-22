// The window round an extension's popup (ExtensionPopupWindow.swift): Arc's, with a title bar that drags it away and keeps
// where it was dropped, or a popover that points at its button (Settings > Extensions > Popups).
#ifndef CRA_DESKTOP_POPUP_FRAME_H_
#define CRA_DESKTOP_POPUP_FRAME_H_

namespace cra_desktop {

// Sets g_popup_frame.
void InstallPopupFrames();

// Closes the popup on screen, if there is one that isn't inspected or asking something. Whether it did.
bool ClosePopup();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_POPUP_FRAME_H_
