// Where a page of Cra's is, for what Chrome hangs on its window: the dialogs of a pane go over that pane, and the pages of
// another profile, whose own window is out of sight, answer for the one they are seen in.
#ifndef CRA_DESKTOP_PAGE_PLACE_H_
#define CRA_DESKTOP_PAGE_PLACE_H_

namespace cra_desktop {

// Sets the hooks (webext_edits.py): g_dialog_host, g_window_in_sight and the Mac's cra::g_page_window_active and
// cra::g_page_activation.
void InstallPagePlaces();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_PLACE_H_
