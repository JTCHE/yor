// Arc's Picture in Picture controls (UI/PictureInPicture/PictureInPictureControls.swift) as Chrome's own window shows them.
#ifndef CRA_DESKTOP_PICTURE_CONTROLS_H_
#define CRA_DESKTOP_PICTURE_CONTROLS_H_

#include <string>

namespace base {
class FilePath;
}

namespace cra_desktop {

// The subtitles over the window there is; "" for none. A new window has none.
void ShowPictureCaption(const std::u16string& lines);

// The window is tucked away past the screen's edge, the right one with `right`: the strip of it in sight, `wide`, in place of the controls.
void ShowPictureStrip(bool on, bool right = false, double wide = 0);

// From now on Picture in Picture's window has them, and opens where it was left: `folder` keeps that.
void InstallPictureControls(const base::FilePath& folder);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_CONTROLS_H_
