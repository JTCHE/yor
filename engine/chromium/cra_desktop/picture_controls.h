// Arc's Picture in Picture controls (UI/PictureInPicture/PictureInPictureControls.swift) as Chrome's own window shows them.
#ifndef CRA_DESKTOP_PICTURE_CONTROLS_H_
#define CRA_DESKTOP_PICTURE_CONTROLS_H_

namespace base {
class FilePath;
}

namespace cra_desktop {

// From now on Picture in Picture's window has them, and opens where it was left: `folder` keeps that.
void InstallPictureControls(const base::FilePath& folder);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_CONTROLS_H_
