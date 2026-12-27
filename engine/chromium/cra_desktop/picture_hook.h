// Cra's hook into chrome/browser/ui/views/overlay/video_overlay_window_views.cc: Arc's controls over Picture in Picture's
// video, in place of Chrome's.
#ifndef CRA_DESKTOP_PICTURE_HOOK_H_
#define CRA_DESKTOP_PICTURE_HOOK_H_

#include <memory>

#include "base/functional/callback.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/size.h"
#include "ui/views/view.h"
#include "ui/views/widget/widget.h"

namespace content {
class VideoPictureInPictureWindowController;
}

namespace cra_desktop {

class PictureControls : public views::View {
 public:
  // Whether a press there is a control's; anywhere else it moves the window.
  virtual bool Takes(const gfx::Point& point) const = 0;
  virtual void Show(bool on, bool fade) = 0;
  virtual void SetPlaying(bool playing) = 0;
};

// What Chrome's window does for them.
struct PictureActions {
  raw_ptr<content::VideoPictureInPictureWindowController> controller;
  base::RepeatingClosure close, back, minimize, toggle;
  base::RepeatingCallback<void(base::TimeDelta)> skip;
  // Where the video is and how long it is.
  base::RepeatingCallback<std::pair<base::TimeDelta, base::TimeDelta>()> time;
};

inline std::unique_ptr<PictureControls> (*g_picture_controls)(PictureActions actions) = nullptr;
// Where a window for a video of this size opens, and where it was left.
inline gfx::Rect (*g_picture_frame)(const gfx::Size& video, const gfx::Rect& free) = nullptr;
inline void (*g_picture_left)(const gfx::Rect& frame) = nullptr;
// Two fingers or the wheel over it; true: taken.
inline bool (*g_picture_event)(views::Widget* window, const ui::Event& event) = nullptr;
// Tucked away past the screen's edge, its strip takes every press itself.
inline bool g_picture_tucked = false;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_HOOK_H_
