#ifndef CHROME_BROWSER_CRA_DESKTOP_DRAG_FILE_H_
#define CHROME_BROWSER_CRA_DESKTOP_DRAG_FILE_H_

#include "ui/gfx/native_ui_types.h"

namespace base {
class FilePath;
}

namespace gfx {
class ImageSkia;
class Vector2d;
}

namespace cra_desktop {

// Takes `file` along with the pointer, held down in `view`, to a page, a folder or another program. Returns once it is let go.
// `picture`, held at `offset`, goes with it; an empty one: the file's icon and name.
void DragFile(gfx::NativeView view, const base::FilePath& file, const gfx::ImageSkia& picture, const gfx::Vector2d& offset);

}  // namespace cra_desktop

#endif  // CHROME_BROWSER_CRA_DESKTOP_DRAG_FILE_H_
