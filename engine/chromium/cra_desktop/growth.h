#ifndef CRA_DESKTOP_GROWTH_H_
#define CRA_DESKTOP_GROWTH_H_

#include <memory>
#include <vector>

#include "base/memory/raw_ptr.h"
#include "base/timer/timer.h"
#include "ui/gfx/animation/animation_delegate.h"
#include "ui/gfx/animation/linear_animation.h"
#include "ui/gfx/geometry/point_f.h"

namespace views {
class Widget;
}

namespace cra_desktop {

// A Little Window grows out of the pointer as it opens (CraCore's LittleWindowGrowth): at its final size from the start, drawn
// smaller around that point. Until its interface is there it is out of sight.
class Growth : public gfx::AnimationDelegate {
 public:
  // `scales`: one for each 120th of a second, the last its whole size. Null where the window can't be drawn smaller than it is
  // (Windows draws its shadow and its backdrop itself), or where nothing is to move: it opens as the desktop has it.
  static std::unique_ptr<Growth> Of(views::Widget* widget, std::vector<float> scales);

  Growth(views::Widget* widget, std::vector<float> scales);
  Growth(const Growth&) = delete;
  Growth& operator=(const Growth&) = delete;
  ~Growth() override;

  // The interface has what it shows.
  void Start();

  // gfx::AnimationDelegate:
  void AnimationProgressed(const gfx::Animation* animation) override;
  void AnimationEnded(const gfx::Animation* animation) override;

 private:
  void Draw(float scale);

  const raw_ptr<views::Widget> widget_;
  const std::vector<float> scales_;
  gfx::PointF from_;
  bool started_ = false;
  base::OneShotTimer patience_;
  gfx::LinearAnimation animation_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_GROWTH_H_
