#include "cra_desktop/growth.h"

#include <algorithm>
#include <utility>

#include "base/functional/bind.h"
#include "base/time/time.h"
#include "build/build_config.h"
#include "ui/aura/window.h"
#include "ui/compositor/layer.h"
#include "ui/display/screen.h"
#include "ui/gfx/geometry/transform.h"
#include "ui/views/widget/widget.h"

#if BUILDFLAG(IS_LINUX)
#include "ui/ozone/public/ozone_platform.h"
#endif

namespace cra_desktop {
namespace {

constexpr int kFrames = 120;

}  // namespace

// static
std::unique_ptr<Growth> Growth::Of(views::Widget* widget, std::vector<float> scales) {
#if BUILDFLAG(IS_LINUX)
  if (!scales.empty() && gfx::Animation::ShouldRenderRichAnimation() && widget->ShouldWindowContentsBeTransparent() &&
      views::Widget::IsWindowCompositingSupported() && widget->GetNativeWindow()->layer()) {
    return std::make_unique<Growth>(widget, std::move(scales));
  }
#endif
  return nullptr;
}

Growth::Growth(views::Widget* widget, std::vector<float> scales)
    : widget_(widget), scales_(std::move(scales)), animation_(base::Seconds(1) * scales_.size() / kFrames, kFrames, this) {
  widget_->GetNativeWindow()->layer()->SetOpacity(0);
  // Whatever keeps the interface, the window comes.
  patience_.Start(FROM_HERE, base::Seconds(1), base::BindOnce(&Growth::Start, base::Unretained(this)));
}

Growth::~Growth() = default;

void Growth::Start() {
  if (std::exchange(started_, true)) {
    return;
  }
  patience_.Stop();
  const gfx::Rect window = widget_->GetWindowBoundsInScreen();
  gfx::Point from(window.width() / 2, window.height() / 2);
#if BUILDFLAG(IS_LINUX)
  // Wayland says neither where a window is nor where the pointer is outside it: then it grows out of its middle.
  if (ui::OzonePlatform::GetInstance()->GetPlatformProperties().supports_global_screen_coordinates) {
    const gfx::Point pointer = display::Screen::Get()->GetCursorScreenPoint();
    from = gfx::Point(std::clamp(pointer.x() - window.x(), 0, window.width()), std::clamp(pointer.y() - window.y(), 0, window.height()));
  }
#endif
  from_ = gfx::PointF(from);
  Draw(scales_.front());
  widget_->GetNativeWindow()->layer()->SetOpacity(1);
  animation_.Start();
}

void Growth::AnimationProgressed(const gfx::Animation* animation) {
  const size_t at = static_cast<size_t>(animation->GetCurrentValue() * scales_.size());
  Draw(scales_[std::min(at, scales_.size() - 1)]);
}

void Growth::AnimationEnded(const gfx::Animation* animation) {
  Draw(1);
}

void Growth::Draw(float scale) {
  gfx::Transform transform;
  if (scale != 1) {
    transform.Translate(from_.x(), from_.y());
    transform.Scale(scale, scale);
    transform.Translate(-from_.x(), -from_.y());
  }
  widget_->GetNativeWindow()->SetTransform(transform);
}

}  // namespace cra_desktop
