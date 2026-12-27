// Picture in Picture's window tucked away past the left or right edge of the screen but for a strip of it (#2680): CraCore's
// PictureInPictureTuck in plain C++, y going down. desktop/tests/bridge_test.cc holds it to CraCore's own numbers
// (desktop/tests/picture_samples.inc). A window keeps its size here from one screen to another.
#ifndef CRA_DESKTOP_PICTURE_TUCK_H_
#define CRA_DESKTOP_PICTURE_TUCK_H_

#include <algorithm>
#include <cmath>
#include <optional>
#include <utility>
#include <vector>

#include "picture_layout.h"
#include "picture_throw.h"

namespace cra_desktop {

struct PictureScreen {
  Box frame, visible;
};
using Screens = std::vector<PictureScreen>;
struct Spot {
  double x = 0, y = 0;
};

inline double Overlap(const Box& a, const Box& b) {
  const double width = std::min(a.right(), b.right()) - std::max(a.x, b.x), height = std::min(a.bottom(), b.bottom()) - std::max(a.y, b.y);
  return width > 0 && height > 0 ? width * height : 0;
}

// The screen most of `frame` is on; of two with as much, the one nearer its centre.
inline const PictureScreen* ScreenHolding(const Box& frame, const Screens& screens) {
  const double cx = frame.x + frame.width / 2, cy = frame.y + frame.height / 2;
  const auto away = [&](const Box& s) { return std::hypot(std::max({s.x - cx, 0.0, cx - s.right()}), std::max({s.y - cy, 0.0, cy - s.bottom()})); };
  const auto found = std::ranges::max_element(screens, [&](const PictureScreen& a, const PictureScreen& b) {
    const double on_a = Overlap(a.frame, frame), on_b = Overlap(b.frame, frame);
    return on_a != on_b ? on_a < on_b : away(a.frame) > away(b.frame);
  });
  return found == screens.end() ? nullptr : &*found;
}

inline Box FitInto(const Box& r, const Box& v) {
  return {std::min(std::max(r.x, v.x), std::max(v.right() - r.width, v.x)), std::min(std::max(r.y, v.y), std::max(v.bottom() - r.height, v.y)), r.width, r.height};
}

struct PictureTuck {
  // How much of the window stays in sight, the share of its width past the edge that tucks it away, and how near the edge the
  // pointer pushes it there, wherever it holds it.
  static constexpr double kStrip = 24, kReach = 1.0 / 3, kPush = 2;

  bool right = false;
  // The window's frame while it is tucked away, and where it comes back to.
  Box frame, home;
  // How much of it is in sight.
  double shown = kStrip;

  // Where the window came to rest: a window manager of X11's may keep more of it on the screen (Openbox a tenth, GNOME 75 pixels).
  void Held(const Box& now) {
    const double edge = right ? frame.x + shown : frame.right() - shown;
    shown = std::clamp(right ? edge - now.x : now.right() - edge, kStrip, std::max(now.width, kStrip));
    frame = now;
  }

  // Let go at `frame` by a drag that began with it at `start`; none when it wasn't dragged far enough past an edge with no other
  // screen beyond it.
  static std::optional<PictureTuck> Dropping(const Box& frame, const Box& start, std::optional<Spot> pointer, const Screens& screens) {
    const PictureScreen* d = ScreenHolding(frame, screens);
    if (!d || frame.width <= 0 || frame.height <= 0) {
      return std::nullopt;
    }
    const double left = d->frame.x - frame.x, over = frame.right() - d->frame.right(), past = std::max(left, over);
    const bool right = over >= left;
    const bool pushed = pointer && (right ? pointer->x >= d->frame.right() - kPush : pointer->x <= d->frame.x + kPush);
    if (past <= 0 || (!pushed && past < frame.width * kReach)) {
      return std::nullopt;
    }
    return At(right, frame.y, start, frame, *d, screens);
  }

  // Let go by two fingers, at `speed` or held still. A flick goes to a corner instead, unless it went past the edge it was heading
  // for. Their pointer stops at a bar at that side, against which the window counts as pushed against the edge.
  static std::optional<PictureTuck> Lifting(Box frame, const Box& start, Spot pointer, std::optional<Speed> speed, const Screens& screens) {
    if (speed && std::abs(speed->y) > std::abs(speed->x)) {
      return std::nullopt;
    }
    for (const PictureScreen& d : screens) {
      const Box& v = d.visible;
      if (pointer.x >= v.x && pointer.x < v.right() && pointer.y >= v.y && pointer.y < v.bottom()) {
        const double bar = pointer.x >= v.right() - kPush ? d.frame.right() - v.right() : pointer.x <= v.x + kPush ? d.frame.x - v.x : 0;
        frame.x += bar;
        pointer.x += bar;
        break;
      }
    }
    const std::optional<PictureTuck> tuck = Dropping(frame, start, pointer, screens);
    return tuck && speed && (speed->x > 0) != tuck->right ? std::nullopt : tuck;
  }

  enum class End { kTucked, kBack, kFree };
  // The strip was dragged and the window let go at `at`: pulled in by a strip's width it comes back, wholly on the screen it stays
  // there, and otherwise it is tucked away still, or on the other side.
  std::pair<End, PictureTuck> Dropped(const Box& at, std::optional<Spot> pointer, const Screens& screens) const {
    if (const auto other = Dropping(at, home, pointer, screens); other && other->right != right) {
      return {End::kTucked, *other};
    }
    double on_screen = 0;
    for (const PictureScreen& d : screens) {
      on_screen += Overlap(d.frame, at);
    }
    if (on_screen >= at.width * at.height - 0.5) {
      return {End::kFree, *this};
    }
    const double pulled = right ? frame.x - at.x : at.x - frame.x;
    const PictureScreen* d = ScreenHolding(home, screens);
    if (pulled < kStrip && d) {
      if (const auto again = At(right, at.y, home, at, *d, screens)) {
        return {End::kTucked, *again};
      }
    }
    return {End::kBack, *this};
  }

 private:
  static std::optional<PictureTuck> At(bool right, double y, const Box& home, const Box& size, const PictureScreen& d, const Screens& screens) {
    // From the free part, so a bar on that side doesn't cover the strip.
    const Box& v = d.visible;
    const Box room{v.x, v.y + kPictureEdge, v.width, v.height - 2 * kPictureEdge};
    Box tucked{right ? v.right() - kStrip : v.x + kStrip - size.width, y, size.width, size.height};
    tucked.y = FitInto(tucked, room).y;
    if (std::ranges::any_of(screens, [&](const PictureScreen& s) { return !(s.frame == d.frame) && Overlap(s.frame, tucked) > 0; })) {
      return std::nullopt;
    }
    return PictureTuck{right, tucked, Back(home, right, tucked, d, screens)};
  }

  // `home` at the window's size, inside the screen. The drag came from another one: beside the strip instead.
  static Box Back(const Box& home, bool right, const Box& tucked, const PictureScreen& d, const Screens& screens) {
    const Box& v = d.visible;
    const Box sized{home.x, home.y, tucked.width, tucked.height};
    if (home == sized && home.x >= d.frame.x && home.y >= d.frame.y && home.right() <= d.frame.right() && home.bottom() <= d.frame.bottom()) {
      return home;
    }
    if (const PictureScreen* its = ScreenHolding(home, screens); its && its->frame == d.frame) {
      return FitInto(sized, v);
    }
    return FitInto({right ? v.right() - kPictureEdge - tucked.width : v.x + kPictureEdge, tucked.y, tucked.width, tucked.height}, v);
  }
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_TUCK_H_
