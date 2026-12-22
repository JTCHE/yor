// Pages no one sees, read for the person with their own session: a calendar's day, a mailbox [HiddenPage].
#ifndef CRA_DESKTOP_HIDDEN_PAGES_H_
#define CRA_DESKTOP_HIDDEN_PAGES_H_

#include "base/values.h"

namespace cra_desktop {

// The shell's {"do":"hiddenPage","title":…}: "open" the address "text" as the page "id" in "profile", a Chromium folder,
// Default's without, "n" 1 to tell its requests; "send" it "text", a call of Chrome's debugging protocol; "close" it. The page
// tells {"do":"hiddenPage","id":…,"title":…}: "committed" and its address, "loaded", "said" and an answer or a request,
// "gone". "idle" asks for how long the person has touched nothing: "idle", "n" seconds. False for another order.
bool RunHiddenPage(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_HIDDEN_PAGES_H_
