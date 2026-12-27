#include "cra_desktop/picture_gesture.h"

#include <cmath>
#include <memory>
#include <optional>
#include <utility>
#include <vector>

#include "base/auto_reset.h"
#include "base/functional/bind.h"
#include "base/memory/raw_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/time/time.h"
#include "base/timer/timer.h"
#include "build/build_config.h"
#include "cra_desktop/picture_controls.h"
#include "cra_desktop/picture_hook.h"
#include "cra_desktop/picture_throw.h"
#include "cra_desktop/picture_tuck.h"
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
#include "ui/gfx/x/connection.h"
#include "ui/gfx/x/xproto.h"
#include "ui/ozone/public/ozone_platform.h"
#endif

#if BUILDFLAG(IS_WIN)
#include <windows.h>
#endif

namespace cra_desktop {
namespace {

// No pad on X11 says that its fingers lifted: they have after this long without a move.
constexpr base::TimeDelta kLifted = base::Milliseconds(60);
// The wheel's turns that are one gesture.
constexpr base::TimeDelta kTurns = base::Milliseconds(400);
constexpr base::TimeDelta kFrame = base::Milliseconds(8);
// The system moves a window dragged by its picture, and doesn't say on Linux that it was let go: the button is looked at this often.
constexpr base::TimeDelta kHeld = base::Milliseconds(40);
// A press on the strip that moves less is a click.
constexpr int kClick = 4;

bool g_tucks = false;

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

// Whether the mouse's main button is down, whoever has the pointer.
bool ButtonDown() {
#if BUILDFLAG(IS_WIN)
  return ::GetAsyncKeyState(::GetSystemMetrics(SM_SWAPBUTTON) ? VK_RBUTTON : VK_LBUTTON) < 0;
#else
  auto* connection = x11::Connection::Get();
  const auto pointer = connection->QueryPointer({connection->default_root()}).Sync();
  return pointer && static_cast<bool>(pointer->mask & x11::KeyButMask::Button1);
#endif
}

Screens AllScreens() {
  Screens screens;
  for (const display::Display& each : display::Screen::Get()->GetAllDisplays()) {
    screens.push_back({Of(each.bounds()), Of(each.work_area())});
  }
  return screens;
}

Spot Pointer() {
  const gfx::Point at = display::Screen::Get()->GetCursorScreenPoint();
  return {double(at.x()), double(at.y())};
}

class Gestures : public views::WidgetObserver {
 public:
  bool Takes(views::Widget* widget, const ui::Event& event) {
    if (widget != widget_) {
      Forget();
      widget_ = widget;
      rest_ = Of(widget->GetWindowBoundsInScreen());
      seen_.Observe(widget);
    }
    if (tuck_ && event.IsMouseEvent() && event.type() != ui::EventType::kMousewheel) {
      return PressStrip(*event.AsMouseEvent());
    }
    if (event.type() == ui::EventType::kMousePressed) {
      grabbed_ = event.AsMouseEvent()->IsOnlyLeftMouseButton();
    } else if (event.type() == ui::EventType::kMouseReleased || (grabbed_ && event.type() == ui::EventType::kMouseMoved && !ButtonDown())) {
      grabbed_ = held_.IsRunning();
    }
    // Where a drag of the system's begins.
    if (event.type() == ui::EventType::kMouseMoved && !held_.IsRunning() && !flight_) {
      rest_ = Of(widget->GetWindowBoundsInScreen());
    }
    if (tuck_ && (event.type() == ui::EventType::kMousewheel || event.IsGestureEvent())) {
      if (event.type() == ui::EventType::kGestureTap) {
        ComeBack(Of(widget_->GetWindowBoundsInScreen()));
      }
      return true;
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
  void OnWidgetBoundsChanged(views::Widget*, const gfx::Rect& now) override {
    if (tuck_ && !moves_ && !flight_ && !pressed_ && !fingers_) {
      tuck_->Held(Of(now));
      ShowPictureStrip(true, tuck_->right, tuck_->shown);
      return;
    }
    if (moves_ || tuck_ || fingers_ || flight_ || pinch_ || !g_tucks || !Moves() || held_.IsRunning() || !(grabbed_ || ButtonDown())) {
      return;
    }
    // Windows that doesn't show a window's contents while it is dragged moves it once, when it is let go; so does Wine.
    held_.Start(FROM_HERE, kHeld, base::BindRepeating(&Gestures::LookAtButton, base::Unretained(this)));
  }

  std::optional<gfx::Rect> Home() const { return tuck_ ? std::optional(Of(tuck_->home)) : std::nullopt; }

 private:
  // The system moves the window, until the button is up.
  void LookAtButton() {
    if (ButtonDown()) {
      return;
    }
    held_.Stop();
    grabbed_ = false;
    const Box now = Of(widget_->GetWindowBoundsInScreen());
    const Box from = std::exchange(rest_, now);
    if (now.width != from.width || now.height != from.height) {
      return;   // an edge was dragged
    }
    if (const auto tuck = PictureTuck::Dropping(now, from, Pointer(), AllScreens())) {
      TuckAway(*tuck, now);
    }
  }

  void TuckAway(const PictureTuck& tuck, const Box& from) {
    tuck_ = tuck;
    g_picture_tucked = true;
    ShowPictureStrip(true, tuck.right, tuck.shown);
    FlyTo(from, tuck.frame);
  }
  void ComeBack(const Box& from) {
    const Box home = tuck_->home;
    Untuck();
    FlyTo(from, home);
  }
  void Untuck() {
    tuck_.reset();
    pressed_.reset();
    g_picture_tucked = false;
    ShowPictureStrip(false);
  }
  void FlyTo(const Box& from, const Box& to) {
    frame_ = from;
    flight_.emplace(from.x, from.y, Speed{}, to.x, to.y);
    stepped_ = base::TimeTicks::Now();
    flies_.Start(FROM_HERE, kFrame, base::BindRepeating(&Gestures::Fly, base::Unretained(this)));
  }

  // A click on the strip brings the window back; a drag takes it along.
  bool PressStrip(const ui::MouseEvent& event) {
    switch (event.type()) {
      case ui::EventType::kMousePressed:
        if (event.IsOnlyLeftMouseButton()) {
          flight_.reset();
          flies_.Stop();
          pressed_ = Pointer();
          frame_ = Of(widget_->GetWindowBoundsInScreen());
          dragged_ = false;
          widget_->GetNativeWindow()->SetCapture();
        }
        return true;
      case ui::EventType::kMouseDragged:
        if (pressed_) {
          const Spot at = Pointer();
          dragged_ = dragged_ || std::hypot(at.x - pressed_->x, at.y - pressed_->y) >= kClick;
          if (dragged_) {
            Place({frame_.x + at.x - pressed_->x, frame_.y + at.y - pressed_->y, frame_.width, frame_.height});
          }
        }
        return true;
      case ui::EventType::kMouseReleased: {
        if (!pressed_) {
          return true;
        }
        pressed_.reset();
        widget_->GetNativeWindow()->ReleaseCapture();
        const Box now = Of(widget_->GetWindowBoundsInScreen());
        if (!dragged_) {
          ComeBack(now);
        } else {
          LetGo(now, Pointer());
        }
        return true;
      }
      case ui::EventType::kMouseMoved:
      case ui::EventType::kMouseEntered:
        // Let go of where this window didn't hear it.
        if (std::exchange(pressed_, std::nullopt) && dragged_) {
          LetGo(Of(widget_->GetWindowBoundsInScreen()), Pointer());
        }
        return true;
      default:
        return true;
    }
  }
  // Its strip was dragged, by the mouse or two fingers.
  void LetGo(const Box& now, Spot pointer) {
    const auto [end, tuck] = tuck_->Dropped(now, pointer, AllScreens());
    if (end == PictureTuck::End::kTucked) {
      TuckAway(tuck, now);
    } else if (end == PictureTuck::End::kBack) {
      ComeBack(now);
    } else {
      Untuck();
      rest_ = now;
    }
  }

  void Place(const Box& frame) {
    base::AutoReset<bool> moves(&moves_, true);
    widget_->SetBounds(Of(frame));
  }

  void Forget() {
    lifted_.Stop();
    pinched_.Stop();
    flies_.Stop();
    held_.Stop();
    grabbed_ = false;
    fingers_.reset();
    flight_.reset();
    pinch_.reset();
    if (tuck_) {
      tuck_.reset();
      pressed_.reset();
      g_picture_tucked = false;
    }
    seen_.Reset();
    widget_ = nullptr;
  }

  Box Free() const { return Of(display::Screen::Get()->GetDisplayNearestWindow(widget_->GetNativeWindow()).work_area()); }

  void Follow(const ui::ScrollEvent& scroll) {
    if (!fingers_) {
      flight_.reset();
      flies_.Stop();
      fingers_.emplace();
      start_ = frame_ = Of(widget_->GetWindowBoundsInScreen());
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
      Place(frame_);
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
    const Spot pointer{frame_.x + pointer_.x(), frame_.y + pointer_.y()};
    if (tuck_) {
      return LetGo(frame_, pointer);
    }
    if (const auto tuck = g_tucks ? PictureTuck::Lifting(frame_, start_, pointer, speed, AllScreens()) : std::nullopt) {
      return TuckAway(*tuck, frame_);
    }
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
      rest_ = frame_;
    }
    Place(frame_);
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
      rest_ = to;
      Place(to);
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
  std::optional<PictureTuck> tuck_;
  // The pointer as the strip was pressed, and whether it has moved the window since.
  std::optional<Spot> pressed_;
  bool dragged_ = false;
  // The picture was pressed, and the button hasn't been seen up since.
  bool grabbed_ = false;
  // This moves the window, not the system.
  bool moves_ = false;
  // Where it is, where a gesture began, and where it last was at rest.
  Box frame_, start_, rest_;
  gfx::Point pointer_;
  base::TimeTicks last_, stepped_;
  base::OneShotTimer lifted_, pinched_;
  base::RepeatingTimer flies_, held_;
  base::ScopedObservation<views::Widget, views::WidgetObserver> seen_{this};
};

Gestures& TheGestures() {
  static base::NoDestructor<Gestures> gestures;
  return *gestures;
}

}  // namespace

void InstallPictureGestures() {
  g_picture_event = [](views::Widget* widget, const ui::Event& event) { return TheGestures().Takes(widget, event); };
}

void SetPictureTucks(bool on) {
  g_tucks = on;
}

std::optional<gfx::Rect> TuckedPictureHome() {
  return TheGestures().Home();
}

}  // namespace cra_desktop
