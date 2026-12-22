// What plays in the pages, for the sidebar's player (desktop/shell/Shell+Player.swift) and Pause All Media: each page's media
// session as Chrome's own media controls see it, and what they do to it. The Mac's bridge has the same (cra/page_protocol.mm).
#ifndef CRA_DESKTOP_NOW_PLAYING_H_
#define CRA_DESKTOP_NOW_PLAYING_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// Tells of the page's session from now on:
//   {"do":"pageMedia","id":…,"state":"inactive", "active", "ducking" or "suspended","on":Chrome's controls would show it}
//   {"do":"pageControls","id":…,"text":"previoustrack nexttrack …","title":the microphone, "name":the camera}, these two
//   "on" or "off" once the page has said so
void WatchMedia(content::WebContents* contents);

// Tells it all again: the page is another tab's now.
void TellMedia(content::WebContents* contents);

// The shell's {"do":…} for the page of the tab `id`; false for another order. `title` is the number to answer with
// (page_orders.h).
//   mediaControls  told as above
//   mediaAction    the page's own handler for `text`, as media keys run it; answers "true" when it has one
//   pauseMedia     everything that plays in it, in every frame; answers {"playing":false}, or {"session":it played through
//                  its session, "paused":elements, "resisted":elements that play on}
bool RunPlayer(content::WebContents* contents, const std::string& id, const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_NOW_PLAYING_H_
