// Tabs put to sleep to save memory (desktop/shell/Shell+Sleep.swift): what a page would lose, its renderer let go, and how
// short of memory the computer is. The Mac's bridge has the same (cra/page_protocol.mm).
#ifndef CRA_DESKTOP_TAB_SLEEP_H_
#define CRA_DESKTOP_TAB_SLEEP_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// {"do":"memory","title":"normal", "warning" or "critical"} at each change.
void WatchMemory();

// The shell's {"do":…} for the page of the tab `id`; false for another order. `title` is the number to answer with
// (page_orders.h).
//   sleepAsk    `text`, a script in Cra's own world: answers {"typed":what it gave,"beforeUnload":"" or "beforeunload",
//               "reasons":Chromium's own not to freeze it,"devTools":bool}, with none of the first two when they failed
//   sleepPage   its renderer goes and its history stays; answers whether it did
//   wakePage    loads it again
//   freezeVote  Chromium may freeze it (`n` 1), or no more
bool RunSleep(content::WebContents* contents, const std::string& id, const base::DictValue& run);

// The same for the engine itself.
//   reclaimMemory  the browser process gives back what closed pages left it with
//   keepActive     each loaded profile's sites Chrome keeps active, told as {"do":"keepsActive","profile":folder,"text":JSON};
//                  with a `profile`, `text` becomes that one's
bool RunMemory(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_TAB_SLEEP_H_
