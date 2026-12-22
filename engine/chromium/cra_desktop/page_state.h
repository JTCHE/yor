// A page's back and forward list, for another page to open with (the Mac's Cra.getHistory and Cra.restoreHistory).
#ifndef CRA_DESKTOP_PAGE_STATE_H_
#define CRA_DESKTOP_PAGE_STATE_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// `text`: the last committed entry and up to six on each side, as Chrome's session service keeps them, in base64; `n`: its place
// among them; `url`: where it is. Empty when nothing was committed.
base::DictValue PageState(content::WebContents* contents);

// Puts such a list into a page that hasn't navigated yet and loads its entry `n`; false when it can't be read.
bool RestorePageState(content::WebContents* contents, const std::string& text, int n);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_STATE_H_
