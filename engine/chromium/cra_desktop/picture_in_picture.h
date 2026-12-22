// The video window's part of the engine (desktop/shell/Shell+PictureInPicture.swift): the page is asked, and its video called back.

#ifndef CRA_DESKTOP_PICTURE_IN_PICTURE_H_
#define CRA_DESKTOP_PICTURE_IN_PICTURE_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// Runs a picture order on the page `id`; false when `order` is none.
bool RunPicture(content::WebContents* contents, const std::string& id, const base::DictValue& order);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_IN_PICTURE_H_
