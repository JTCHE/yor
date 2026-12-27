// Where Arc's Picture in Picture controls are and where its window opens: CraCore's PictureInPictureLayout and
// PictureInPictureScrubber in plain C++, y going down. desktop/tests/bridge_test.cc holds it to CraCore's own numbers
// (desktop/tests/picture_samples.inc).
#ifndef CRA_DESKTOP_PICTURE_LAYOUT_H_
#define CRA_DESKTOP_PICTURE_LAYOUT_H_

#include <algorithm>
#include <cmath>
#include <optional>

namespace cra_desktop {

struct Box {
  double x = 0, y = 0, width = 0, height = 0;
  double right() const { return x + width; }
  double bottom() const { return y + height; }
  bool operator==(const Box&) const = default;
};

inline constexpr double kPictureCorner = 6, kPictureScrim = 0.33, kPictureTopButton = 26, kPictureAddressSize = 11;
inline constexpr double kPictureMinWidth = 224, kPictureMinHeight = 126, kPictureSkip = 15;
inline constexpr int kPictureFadeMs = 200;

struct PictureCentre {
  double play_size, play, skip_size, skip, gap;
  bool skips;
};

// A window taller than 16:9 sizes the centre by its height.
inline PictureCentre CentreOf(double window_width, double window_height) {
  const double width = std::min(window_width, window_height * 16 / 9);
  if (width < 280) {
    return {28, 52, 28, 46, 10, false};
  }
  return {44, 68, 28, 46, width < 400 ? 10.0 : 24.0, true};
}

inline bool LabelsBackToTab(double width) { return width >= 400; }

struct PictureTopBar {
  Box back, minimize, close;
  std::optional<Box> address;
};

inline PictureTopBar TopBarOf(double width, double back_width, double address_width) {
  const double b = kPictureTopButton, c = width < 280 ? 26 : width < 400 ? 30 : 32, y = c - b / 2;
  PictureTopBar bar{{c - b / 2, y, back_width, b}, {}, {width - c - b / 2, y, b, b}, {}};
  bar.minimize = {bar.close.x - 6 - b, y, b, b};
  const double room = 2 * (std::min(width / 2 - bar.back.right(), bar.minimize.x - width / 2) - 8);
  const double w = std::min(address_width, room);
  if (address_width > 0 && w >= 24) {
    bar.address = Box{width / 2 - w / 2, c - kPictureAddressSize, w, 2 * kPictureAddressSize};
  }
  return bar;
}

// The scrubber's capsule, and the band around it that takes the pointer.
inline Box ScrubberTrack(double width, double height) {
  const bool tiny = width < 280;
  const double inset = tiny ? 12 : 16;
  return {inset, height - (tiny ? 4 : 8) - 5, std::max(width - 2 * inset, 0.0), 5};
}

inline Box ScrubberArea(double width, double height) {
  const Box track = ScrubberTrack(width, height);
  const double middle = track.y + track.height / 2, top = middle - 7.5, bottom = std::min(middle + 7.5, height - 8);
  return bottom > top ? Box{track.x, top, track.width, bottom - top} : Box{};
}

// PictureInPictureCaptions: the subtitles' type, and how far above the window's bottom edge they are: clear of the
// scrubber while the controls show.
inline constexpr double kCaptionAlpha = 0.6, kCaptionRadius = 4, kCaptionWidth = 0.9;

inline double CaptionFont(double width) { return std::clamp(std::round(width * 0.042), 11.0, 32.0); }

inline double CaptionBottom(double width, double height, bool controls) {
  const double rest = std::max(6.0, std::round(height * 0.05));
  return controls ? std::max(rest, height - ScrubberTrack(width, height).y + 8) : rest;
}

// The seek rate with the pointer `up` above where it was pressed.
inline double ScrubberRate(double up) {
  return 1.0 / (1 << std::clamp(static_cast<int>(std::round(up / 60)), 0, 4));
}

// gobackward.15 and goforward.15: the ring starts under its arrow head, at the top, goes round away from where it points and stops short of
// its tip. Degrees, clockwise from the right as Skia's; lengths in parts of the symbol's size.
struct SkipRing {
  static constexpr double kRadius = 0.49, kHead = 0.17, kTip = 1.05 * kHead;
  double start = -90, sweep = 0;
};
inline SkipRing SkipRingFor(bool ahead) {
  return {.sweep = ahead ? -308.0 : 308.0};
}

// Where the window opens on a screen's free part: where it was left, else Arc's top right corner.
inline Box PictureFrame(double aspect, const Box& free, const std::optional<Box>& left) {
  const double least = std::max(kPictureMinWidth, kPictureMinHeight * aspect);
  const auto sized = [&](double width) {
    const double w = std::round(std::min({std::max(width, least), std::max(kPictureMinWidth, std::floor(free.width)),
                                          std::max(kPictureMinHeight, std::floor(free.height)) * aspect}));
    return Box{0, 0, w, std::round(w / aspect)};
  };
  if (left && left->width > 0 && left->height > 0 && left->x < free.right() && left->right() > free.x && left->y < free.bottom() &&
      left->bottom() > free.y) {
    Box frame = sized(left->width);
    frame.x = left->x;
    frame.y = left->y;
    return frame;
  }
  Box frame = sized(std::round(free.height * (440.0 / 1084.0) * aspect));
  frame.x = free.right() - 10 - frame.width;
  frame.y = free.y + 10;
  return frame;
}

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PICTURE_LAYOUT_H_
