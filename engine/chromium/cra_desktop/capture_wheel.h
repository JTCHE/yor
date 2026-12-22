#ifndef CHROME_BROWSER_CRA_DESKTOP_CAPTURE_WHEEL_H_
#define CHROME_BROWSER_CRA_DESKTOP_CAPTURE_WHEEL_H_

#include <string>

#include "base/functional/callback_forward.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// The wheel over a page's capture mode, as one over the page itself: `turn` is "x y dx dy", in the pixels of the page's picture.
// Whatever is under it scrolls, another site's frame as well (CaptureOverlay's Input.dispatchMouseEvent). `done`: it has had it.
void WheelOnPage(content::WebContents* contents, const std::string& turn, base::OnceClosure done);

}  // namespace cra_desktop

#endif  // CHROME_BROWSER_CRA_DESKTOP_CAPTURE_WHEEL_H_
