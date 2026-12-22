// Two fingers on Picture in Picture's window: CraCore's PictureInPictureThrow, PictureInPictureFlight and PictureInPicturePinch in
// plain C++, y going down. desktop/tests/bridge_test.cc holds it to CraCore's own numbers (desktop/tests/picture_samples.inc).
#ifndef CRA_DESKTOP_PICTURE_THROW_H_
#define CRA_DESKTOP_PICTURE_THROW_H_

#include <algorithm>
#include <cmath>
#include <deque>
#include <optional>

#include "picture_layout.h"

namespace cra_desktop {

inline constexpr double kPictureEdge = 10;

struct Speed {
  double x = 0, y = 0;
};

// The fingers' moves, and what they had when they lifted.
class PictureFingers {
 public:
  void Move(double dx, double dy, double time) {
    moves_.push_back({time, dx, dy});
    while (moves_.front().time < time - 0.16) {
      moves_.pop_front();
    }
  }
  // None: they slowed down or rested, and the window stays where it is.
  std::optional<Speed> Release(double time) const {
    double dx = 0, dy = 0, first = -1, last = -1;
    for (const Moved& m : moves_) {
      if (m.time < time - 0.055 || m.time > time) {
        continue;
      }
      first = first < 0 ? m.time : first;
      last = m.dx != 0 || m.dy != 0 ? m.time : last;
      dx += m.dx;
      dy += m.dy;
    }
    if (last < 0 || time - last > 0.04) {
      return std::nullopt;
    }
    const double distance = std::hypot(dx, dy), duration = std::max(time - first + 1.0 / 120, 1.0 / 60);
    if (distance < 22 || distance / duration < 850) {
      return std::nullopt;
    }
    return Speed{dx / duration, dy / duration};
  }

 private:
  struct Moved {
    double time, dx, dy;
  };
  std::deque<Moved> moves_;
};

// The corner a window thrown at `speed` lands in.
inline Box ThrownTo(const Box& frame, const Speed& speed, const Box& free) {
  const double x = std::abs(speed.x), y = std::abs(speed.y);
  const bool left = x > 0 && x >= 0.55 * y ? speed.x < 0 : frame.x + frame.width / 2 < free.x + free.width / 2;
  const bool below = y > 0 && y >= 0.55 * x ? speed.y > 0 : frame.y + frame.height / 2 > free.y + free.height / 2;
  return {std::round(left ? free.x + kPictureEdge : free.right() - kPictureEdge - frame.width),
          std::round(below ? free.bottom() - kPictureEdge - frame.height : free.y + kPictureEdge), frame.width, frame.height};
}

// Where it comes to rest when it is let go of with no flick.
inline Box RestAt(const Box& frame, const Box& free) {
  return {std::round(std::max(free.x + kPictureEdge, std::min(frame.x, free.right() - kPictureEdge - frame.width))),
          std::round(std::max(free.y + kPictureEdge, std::min(frame.y, free.bottom() - kPictureEdge - frame.height))), frame.width, frame.height};
}

// A critically damped spring that starts at the fingers' speed.
class PictureFlight {
 public:
  PictureFlight(double x, double y, Speed speed, double to_x, double to_y) : x_(x), y_(y), speed_(speed), to_x_(to_x), to_y_(to_y) {}
  double x() const { return x_; }
  double y() const { return y_; }
  bool Settled() const { return std::abs(x_ - to_x_) < 0.5 && std::abs(y_ - to_y_) < 0.5 && std::hypot(speed_.x, speed_.y) < 10; }
  void Step(double dt) {
    constexpr double kTurn = 2 * 3.14159265358979323846 / 0.4, kStiffness = kTurn * kTurn, kDamping = 2 * kTurn;
    for (double left = std::clamp(dt, 0.0, 0.1); left > 0;) {
      const double h = std::min(left, 1.0 / 240);
      left -= h;
      const double ax = -kStiffness * (x_ - to_x_) - kDamping * speed_.x, ay = -kStiffness * (y_ - to_y_) - kDamping * speed_.y;
      speed_ = {speed_.x + ax * h, speed_.y + ay * h};
      x_ += speed_.x * h;
      y_ += speed_.y * h;
    }
    if (Settled()) {
      x_ = to_x_;
      y_ = to_y_;
      speed_ = {};
    }
  }

 private:
  double x_, y_;
  Speed speed_;
  double to_x_, to_y_;
};

// Fingers apart make it larger, around the point under the pointer; one in a corner stays in it.
class PicturePinch {
 public:
  // The pointer at `ax`, `ay` of the window, each from 0 to 1.
  PicturePinch(const Box& frame, double ax, double ay) : start_(frame), ax_(std::clamp(ax, 0.0, 1.0)), ay_(std::clamp(ay, 0.0, 1.0)) {}

  // By 0.1: a tenth larger. The window's least and most sizes, and the screen's free part.
  Box Magnify(double by, double min_width, double min_height, double max_width, double max_height, const Box& free) {
    const double aspect = start_.width / start_.height;
    const auto gap = [](double d) { return std::clamp(d, 0.0, kPictureEdge); };
    const double left = gap(start_.x - free.x), right = gap(free.right() - start_.right()), top = gap(start_.y - free.y),
                 bottom = gap(free.bottom() - start_.bottom());
    const double lo = std::max(min_width, min_height * aspect);
    const double hi = std::max(lo, std::min({max_width, max_height * aspect, free.width - left - right, (free.height - top - bottom) * aspect}));
    scale_ = std::clamp(scale_ * std::pow(std::max(1 + by, 0.01), 1.4), lo / start_.width, hi / start_.width);
    const double width = std::clamp(start_.width * scale_, lo, hi), h = width / aspect;
    const double x0 = free.x + left, x1 = free.right() - right, y0 = free.y + top, y1 = free.bottom() - bottom;
    const double w = std::min(std::round(width), std::max(1.0, std::floor(x1 - x0)));
    const double height = std::min(std::round(w / aspect), std::max(1.0, std::floor(y1 - y0)));
    const auto docked = [](double d) { return std::abs(d - kPictureEdge) <= 1 || std::abs(d) <= 1; };
    const bool at_left = docked(start_.x - free.x), at_right = docked(free.right() - start_.right()), at_top = docked(start_.y - free.y),
               at_bottom = docked(free.bottom() - start_.bottom());
    if (at_left != at_right && at_top != at_bottom) {
      return {std::round(at_right ? x1 - w : x0), std::round(at_top ? y0 : y1 - height), w, height};
    }
    const double x = Eased(start_.x + (start_.width - width) * ax_, x0, x1 - width, std::abs(start_.width - width));
    const double y = Eased(start_.y + (start_.height - h) * ay_, y0, y1 - h, std::abs(start_.height - h));
    return {std::max(x0, std::min(std::round(x), x1 - w)), std::max(y0, std::min(std::round(y), y1 - height)), w, height};
  }

 private:
  // The edge slows it down over the last points.
  static double Eased(double value, double lower, double upper, double travel) {
    if (upper <= lower) {
      return lower;
    }
    const double zone = std::min({36.0, travel, (upper - lower) / 2});
    const auto distance = [&](double d) {
      if (zone <= 0) {
        return std::max(0.0, d);
      }
      const double t = (d + zone) / (2 * zone);
      return d <= -zone ? 0 : d >= zone ? d : zone * t * t;
    };
    return value <= (lower + upper) / 2 ? lower + distance(value - lower) : upper - distance(upper - value);
  }

  const Box start_;
  const double ax_, ay_;
  double scale_ = 1;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_THROW_H_
