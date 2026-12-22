#include "cra_desktop/picture_gesture.h"

#include <cmath>
#include <memory>
#include <optional>
#include <utility>

#include "base/functional/bind.h"
#include "base/memory/raw_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/time/time.h"
#include "base/timer/timer.h"
#include "build/build_config.h"
#include "cra_desktop/picture_hook.h"
#include "cra_desktop/picture_throw.h"
#include "ui/aura/window.h"
#include "ui/aura/window_tree_host.h"
#include "ui/display/display.h"
#include "ui/display/screen.h"
#include "ui/events/event.h"
#include "ui/gfx/geometry/point.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/views/widget/widget.h"
#include "ui/views/widget/widget_observer.h"

#if BUILDFLAG(IS_LINUX)
#include "ui/ozone/public/ozone_platform.h"
#endif

namespace cra_desktop {
namespace {

// No pad on X11 says that its fingers lifted: they have after this long without a move.
constexpr base::TimeDelta kLifted = base::Milliseconds(60);
// The wheel's turns that are one gesture.
constexpr base::TimeDelta kTurns = base::Milliseconds(400);
constexpr base::TimeDelta kFrame = base::Milliseconds(8);

Box Of(const gfx::Rect& r) {
  return {double(r.x()), double(r.y()), double(r.width()), double(r.height())};
}
gfx::Rect Of(const Box& b) {
  return gfx::Rect(static_cast<int>(std::lround(b.x)), static_cast<int>(std::lround(b.y)), static_cast<int>(std::lround(b.width)), static_cast<int>(std::lround(b.height)));
}
double Seconds(base::TimeTicks at) {
  return (at - base::TimeTicks()).InSecondsF();
}

// Whether a window can go where it is told.
bool Moves() {
#if BUILDFLAG(IS_LINUX)
  return ui::OzonePlatform::GetInstance()->GetPlatformProperties().supports_global_screen_coordinates;
#else
  return true;
#endif
}

class Gestures : public views::WidgetObserver {
 public:
  bool Takes(views::Widget* widget, const ui::Event& event) {
    if (widget != widget_) {
      Forget();
      widget_ = widget;
      seen_.Observe(widget);
    }
    switch (event.type()) {
      case ui::EventType::kMousewheel: {
        const ui::MouseWheelEvent& wheel = *event.AsMouseWheelEvent();
        if (!wheel.IsControlDown() || wheel.y_offset() == 0) {
          return false;
        }
        Pinch(wheel.location(), std::exp(wheel.y_offset() * 0.001) - 1);
        pinched_.Start(FROM_HERE, kTurns, base::BindOnce(&Gestures::EndPinch, base::Unretained(this)));
        return true;
      }
      case ui::EventType::kGesturePinchBegin:
        EndPinch();
        fingers_.reset();
        lifted_.Stop();
        return true;
      case ui::EventType::kGesturePinchUpdate:
        Pinch(event.AsGestureEvent()->location(), event.AsGestureEvent()->details().scale() - 1);
        return true;
      case ui::EventType::kGesturePinchEnd:
        EndPinch();
        return true;
      case ui::EventType::kScroll: {
        const ui::ScrollEvent& scroll = *event.AsScrollEvent();
        if (!Moves() || pinch_ || scroll.momentum_phase() != ui::EventMomentumPhase::NONE) {
          return true;
        }
        Follow(scroll);
        return true;
      }
      case ui::EventType::kScrollFlingStart:
        if (fingers_) {
          Lift();
        }
        return true;
      // Fingers down again catch it as it flies.
      case ui::EventType::kScrollFlingCancel:
        flight_.reset();
        flies_.Stop();
        return true;
      default:
        return false;
    }
  }

  // views::WidgetObserver:
  void OnWidgetDestroying(views::Widget*) override { Forget(); }

 private:
  void Forget() {
    lifted_.Stop();
    pinched_.Stop();
    flies_.Stop();
    fingers_.reset();
    flight_.reset();
    pinch_.reset();
    seen_.Reset();
    widget_ = nullptr;
  }

  Box Free() const { return Of(display::Screen::Get()->GetDisplayNearestWindow(widget_->GetNativeWindow()).work_area()); }

  void Follow(const ui::ScrollEvent& scroll) {
    if (!fingers_) {
      flight_.reset();
      flies_.Stop();
      fingers_.emplace();
      frame_ = Of(widget_->GetWindowBoundsInScreen());
      pointer_ = scroll.location();
    }
    const Box free = Free();
    // The pointer rides along, and can't leave the screen: past it, the fingers' next moves would go to what is there.
    const Box was = frame_;
    frame_.x = std::clamp(frame_.x + scroll.x_offset(), free.x - pointer_.x(), free.right() - 1 - pointer_.x());
    frame_.y = std::clamp(frame_.y + scroll.y_offset(), free.y - pointer_.y(), free.bottom() - 1 - pointer_.y());
    fingers_->Move(scroll.x_offset(), scroll.y_offset(), Seconds(scroll.time_stamp()));
    last_ = scroll.time_stamp();
    if (!(frame_ == was)) {
      widget_->SetBounds(Of(frame_));
      if (aura::WindowTreeHost* host = widget_->GetNativeWindow()->GetHost()) {
        host->MoveCursorToLocationInDIP(pointer_);
      }
    }
    lifted_.Start(FROM_HERE, kLifted, base::BindOnce(&Gestures::Lift, base::Unretained(this)));
  }

  void Lift() {
    lifted_.Stop();
    const std::optional<Speed> speed = fingers_->Release(Seconds(last_));
    fingers_.reset();
    const Box to = speed ? ThrownTo(frame_, *speed, Free()) : RestAt(frame_, Free());
    flight_.emplace(frame_.x, frame_.y, speed.value_or(Speed{}), to.x, to.y);
    stepped_ = base::TimeTicks::Now();
    flies_.Start(FROM_HERE, kFrame, base::BindRepeating(&Gestures::Fly, base::Unretained(this)));
  }

  void Fly() {
    const base::TimeTicks now = base::TimeTicks::Now();
    flight_->Step((now - std::exchange(stepped_, now)).InSecondsF());
    frame_.x = flight_->x();
    frame_.y = flight_->y();
    if (flight_->Settled()) {
      flies_.Stop();
      flight_.reset();
    }
    widget_->SetBounds(Of(frame_));
  }

  void Pinch(const gfx::Point& at, double by) {
    if (!pinch_) {
      flight_.reset();
      flies_.Stop();
      const gfx::Rect frame = widget_->GetWindowBoundsInScreen();
      if (frame.IsEmpty()) {
        return;
      }
      pinch_.emplace(Of(frame), static_cast<double>(at.x()) / frame.width(), static_cast<double>(at.y()) / frame.height());
    }
    const gfx::Size least = widget_->GetMinimumSize(), most = widget_->GetMaximumSize();
    const Box free = Free();
    const Box to = pinch_->Magnify(by, least.width(), least.height(), most.IsEmpty() ? free.width : most.width(), most.IsEmpty() ? free.height : most.height(), free);
    if (Moves()) {
      widget_->SetBounds(Of(to));
    } else {
      widget_->SetSize(Of(to).size());
    }
  }
  void EndPinch() {
    pinched_.Stop();
    pinch_.reset();
  }

  raw_ptr<views::Widget> widget_ = nullptr;
  std::optional<PictureFingers> fingers_;
  std::optional<PictureFlight> flight_;
  std::optional<PicturePinch> pinch_;
  Box frame_;
  gfx::Point pointer_;
  base::TimeTicks last_, stepped_;
  base::OneShotTimer lifted_, pinched_;
  base::RepeatingTimer flies_;
  base::ScopedObservation<views::Widget, views::WidgetObserver> seen_{this};
};

}  // namespace

void InstallPictureGestures() {
  g_picture_event = [](views::Widget* widget, const ui::Event& event) {
    static base::NoDestructor<Gestures> gestures;
    return gestures->Takes(widget, event);
  };
}

}  // namespace cra_desktop
