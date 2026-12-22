// Two fingers on Picture in Picture's window: it follows them and is thrown into a corner, and a pinch, or Ctrl with the wheel, makes it
// larger or smaller. Under Wayland no program moves its own window, so there it only changes size.
#ifndef CRA_DESKTOP_PICTURE_GESTURE_H_
#define CRA_DESKTOP_PICTURE_GESTURE_H_

namespace cra_desktop {

void InstallPictureGestures();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_GESTURE_H_
