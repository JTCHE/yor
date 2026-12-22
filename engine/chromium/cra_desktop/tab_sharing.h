// A call that shares a tab (TabSharing.swift): which one it is, for Arc's ring round its row, and which ones it could share instead.
#ifndef CRA_DESKTOP_TAB_SHARING_H_
#define CRA_DESKTOP_TAB_SHARING_H_

namespace content {
class WebContents;
}

namespace cra_desktop {

// Tells the shell {"do":"pageShared","id":…,"on":it is shared,"forward":it can be instead} as either changes. Again for a page
// that moved to another window.
void WatchTabSharing(content::WebContents* contents);
// Once the page is a tab of the shell's.
void TellTabSharing(content::WebContents* contents);

// Chrome's "Share this tab instead". False: no call can.
bool ShareTabInstead(content::WebContents* contents);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_TAB_SHARING_H_
