// The panes of a split besides the focused one. That one is the active tab, in Chrome's own MultiContentsView; each other
// page has a view of its own here. CraView says which pages there are, CraLayout puts them in their places.
#ifndef CRA_DESKTOP_PANES_H_
#define CRA_DESKTOP_PANES_H_

#include <map>
#include <memory>
#include <optional>
#include <string>
#include <vector>

#include "base/functional/callback.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/raw_ref.h"
#include "base/timer/timer.h"
#include "base/values.h"
#include "ui/events/event_observer.h"
#include "ui/gfx/animation/animation_delegate.h"
#include "ui/gfx/animation/linear_animation.h"
#include "ui/gfx/geometry/cubic_bezier.h"
#include "ui/gfx/geometry/rect_f.h"
#include "ui/gfx/geometry/rounded_corners_f.h"

class ContentsWebView;
namespace content {
class WebContents;
}
namespace views {
class View;
}  // namespace views

namespace cra_desktop {

class Panes : public gfx::AnimationDelegate, public ui::EventObserver {
 public:
  // Arc's round of a page's card.
  static constexpr float kCorner = 6;

  struct Pane {
    std::string id;
    gfx::RectF frame;  // in the panes' area, its bar included
    bool bar = false;  // one that takes room: not one that floats over the page
    bool empty = false;
  };

  // `changed`: lay out again. `released`: what Busy() held back can be done.
  Panes(views::View& window,
        base::RepeatingClosure changed,
        base::RepeatingClosure released);
  ~Panes() override;

  // The shell's `panes` and `slide`; nothing for a page alone.
  void Read(const base::DictValue& state);
  const std::vector<Pane>& shown() const { return shown_; }
  const Pane* Find(const std::string& id) const;

  // Where the page of `id` goes in `area`, under its bar; all of it for a page alone. Nothing for a pane with no page.
  std::optional<gfx::Rect> PageAt(const std::string& id, const gfx::Rect& area) const;
  gfx::RoundedCornersF CornersOf(const std::string& id) const;
  // The round of the cards, as the interface draws them (Settings > Page edges).
  void set_corner(float corner) { corner_ = corner; }
  // The pane with Arc's ring round it, bar and all.
  std::optional<gfx::Rect> RingAt(const gfx::Rect& area) const;

  // Puts `pages` in the views, and takes the others out of them.
  void Host(const std::vector<content::WebContents*>& pages);
  void Drop(content::WebContents* page);
  bool Hosts(content::WebContents* page) const { return views_.contains(page); }
  const std::map<content::WebContents*, raw_ptr<ContentsWebView>>& views() const { return views_; }
  views::View* ring() { return ring_; }

  // Whether a page can't change views now: the pointer is held down in one, or its menu is open. Calls `released` after.
  bool Busy();

  // gfx::AnimationDelegate:
  void AnimationProgressed(const gfx::Animation* animation) override;
  void AnimationEnded(const gfx::Animation* animation) override;
  // ui::EventObserver:
  void OnEvent(const ui::Event& event) override;

 private:
  gfx::RectF FrameOf(const Pane& pane) const;

  const raw_ref<views::View> window_;
  const base::RepeatingClosure changed_;
  const base::RepeatingClosure released_;
  std::vector<Pane> shown_;
  std::map<std::string, gfx::RectF> from_;  // where a slide began
  gfx::LinearAnimation slide_;
  gfx::CubicBezier curve_{0, 0, 1, 1};
  int slides_ = 0;
  std::string ringed_;
  std::string ring_colour_;
  float corner_ = kCorner;
  float ring_corner_ = kCorner;
  std::map<content::WebContents*, raw_ptr<ContentsWebView>> views_;
  raw_ptr<views::View> ring_ = nullptr;
  bool waiting_ = false;
  base::OneShotTimer again_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PANES_H_
