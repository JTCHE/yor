// Notify Me: a watched page read with no window, in the watch's profile, and the system's notification of what changed (the Mac's
// PageWatchPage.swift and PageWatchNotifier.swift).
#ifndef CRA_DESKTOP_WATCHED_PAGES_H_
#define CRA_DESKTOP_WATCHED_PAGES_H_

#include "base/values.h"

namespace content {
class NavigationThrottleRegistry;
}  // namespace content

namespace cra_desktop {

// The shell's orders, "profile" a Chromium folder, Default's without:
//   readPage    "text": {"url","script"} in JSON, "title": its number. Answered with the script's text, or {"stopped":where it was
//               sent} when that is no page it may read, or nothing when it didn't load in 45 seconds.
//   notify      "text": {"id","title","body"} in JSON: a click on it says {"do":"notified","title":id}
// False for another order.
bool RunWatchedPages(const base::DictValue& run);

// Asks the shell of each document such a page goes to, a redirect's and a frame's too: {"do":"mayRead","url"}.
void AddWatchedThrottle(content::NavigationThrottleRegistry& registry);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_WATCHED_PAGES_H_
