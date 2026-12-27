// Two fingers on Picture in Picture's window: it follows them and is thrown into a corner, and a pinch, or Ctrl with the wheel, makes it
// larger or smaller. Under Wayland no program moves its own window, so there it only changes size.
#ifndef CRA_DESKTOP_PICTURE_GESTURE_H_
#define CRA_DESKTOP_PICTURE_GESTURE_H_

#include <optional>

#include "ui/gfx/geometry/rect.h"

namespace cra_desktop {

void InstallPictureGestures();

// Whether the window dragged past the left or right edge of the screen stays there but for a strip (picture_tuck.h): the shell says it.
// Never under Wayland, where no program places its window.
void SetPictureTucks(bool on);
// Where the window comes back to while it is tucked away.
std::optional<gfx::Rect> TuckedPictureHome();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_GESTURE_H_
