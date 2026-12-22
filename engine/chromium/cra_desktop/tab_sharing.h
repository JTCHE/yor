// A call that shares a tab, for the yellow marks and "Share this tab instead": CraBrowser.isBeingShared, canShareInstead and
// shareInstead (cra/bridge.mm).
#ifndef CRA_DESKTOP_TAB_SHARING_H_
#define CRA_DESKTOP_TAB_SHARING_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// Tells the shell {"do":"pageSharing","id":…,"on":a call shares it,"n":1 when the call can switch to it}.
void WatchSharing(content::WebContents* contents);
// Said again for a page that has its id only now.
void TellSharing(content::WebContents* contents);

// The shell's {"do":"shareInstead","title":a number}, whose answer is whether the call shares this tab from now on.
bool RunSharing(content::WebContents* contents, const std::string& id, const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_TAB_SHARING_H_
