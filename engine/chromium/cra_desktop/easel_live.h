// Captures an easel shows live (the Mac's EaselLivePage): a page nobody sees, laid out at the size it was captured at, and the
// captured part of it drawn again each second.
#ifndef CRA_DESKTOP_EASEL_LIVE_H_
#define CRA_DESKTOP_EASEL_LIVE_H_

#include <string>

#include "base/functional/callback.h"
#include "base/memory/ref_counted_memory.h"
#include "base/values.h"

namespace aura {
class Window;
}

namespace cra_desktop {

// The shell's {"do":…} about one; false for another order.
//   easelLive       a page for the item `id`; `text` {"url","viewport":{x,y: how far it is scrolled, width, height},"area"},
//                   `profile` its folder. {"do":"easelLive","id",…} goes back with the `title` "shot" for each new picture, and
//                   "failed" when none ever came (the page is gone then).
//   easelLiveClick  `text` "x y" in the captured part: a link comes back as "opens" with its `url`, anything else is clicked.
//   easelLiveEnd
bool RunEaselLive(const base::DictValue& run);

// Its last picture, for the interface's easel/<id>.jpg.
scoped_refptr<base::RefCountedMemory> EaselLivePicture(const std::string& id);

// A window of Cra's a person can see, or none. A page draws only in a window's tree, though hidden there.
void SetEaselLiveWindow(base::RepeatingCallback<aura::Window*()> window);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_EASEL_LIVE_H_
