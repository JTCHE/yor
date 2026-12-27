#include "cra_desktop/picture_controls.h"

#include <algorithm>
#include <array>
#include <optional>
#include <string>
#include <utility>

#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/strings/stringprintf.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/thread_pool.h"
#include "base/timer/timer.h"
#include "base/values.h"
#include "chrome/browser/picture_in_picture/picture_in_picture_window_manager.h"
#include "content/public/browser/video_picture_in_picture_window_controller.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/picture_gesture.h"
#include "cra_desktop/picture_hook.h"
#include "cra_desktop/picture_layout.h"
#include "cra_desktop/shell_library.h"
#include "third_party/skia/include/core/SkPath.h"
#include "third_party/skia/include/core/SkPathBuilder.h"
#include "ui/accessibility/ax_enums.mojom.h"
#include "ui/base/metadata/metadata_impl_macros.h"
#include "ui/compositor/layer.h"
#include "ui/compositor/scoped_layer_animation_settings.h"
#include "ui/gfx/canvas.h"
#include "ui/gfx/font_list.h"
#include "ui/gfx/geometry/rect_conversions.h"
#include "ui/gfx/geometry/skia_conversions.h"
#include "ui/gfx/text_elider.h"
#include "ui/gfx/text_utils.h"
#include "ui/views/accessibility/view_accessibility.h"
#include "ui/views/controls/button/button.h"

namespace cra_desktop {
namespace {

gfx::FontList Words(int size, gfx::Font::Weight weight) {
  return gfx::FontList({"Inter", "Segoe UI", "Noto Sans", "sans-serif"}, gfx::Font::NORMAL, size, weight);
}

gfx::Rect Whole(const Box& box) {
  return gfx::ToNearestRect(gfx::RectF(std::round(box.x), std::round(box.y), std::round(box.width), std::round(box.height)));
}

cc::PaintFlags White(float alpha = 1) {
  cc::PaintFlags flags;
  flags.setAntiAlias(true);
  flags.setColor(SkColor4f{1, 1, 1, alpha});
  return flags;
}

cc::PaintFlags Line(float width) {
  cc::PaintFlags flags = White();
  flags.setStyle(cc::PaintFlags::kStroke_Style);
  flags.setStrokeWidth(width);
  flags.setStrokeCap(cc::PaintFlags::kRound_Cap);
  flags.setStrokeJoin(cc::PaintFlags::kRound_Join);
  return flags;
}

// The video plays on in its tab, which has a card in the sidebar from here.
void Minimize(const base::RepeatingClosure& leave) {
  content::WebContents* contents = PictureInPictureWindowManager::GetInstance()->GetWebContents();
  const std::string id = contents ? CraView::TabAnywhere(contents) : "";
  leave.Run();
  if (!id.empty()) {
    ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "pictureMinimized").Set("id", id)).value_or(""));
  }
}

enum class Glyph { kClose, kMinimize, kBack, kPlay, kPause, kSkipBack, kSkipAhead };

// A round, borderless control: a white glyph, a translucent disc under the pointer, lighter while pressed. With words, a pill.
class PictureButton : public views::Button {
  METADATA_HEADER(PictureButton, views::Button)

 public:
  PictureButton(Glyph glyph, double size, const std::u16string& name, base::RepeatingClosure press)
      : views::Button(std::move(press)), glyph_(glyph), size_(size) {
    SetName(name);
    SetInstallFocusRingOnFocus(true);
  }

  void Become(Glyph glyph, const std::u16string& name) {
    glyph_ = glyph;
    SetName(name);
    SchedulePaint();
  }
  void SetGlyphSize(double size) { size_ = size; }
  void SetWords(std::u16string words) {
    words_ = std::move(words);
    SchedulePaint();
  }
  // Its disc, or the glyph and its words.
  int WidthWanted() const {
    return words_.empty() ? static_cast<int>(kPictureTopButton) : 10 + kBackWidth + 5 + gfx::GetStringWidth(words_, Words(12, gfx::Font::Weight::MEDIUM)) + 10;
  }

  void PaintButtonContents(gfx::Canvas* canvas) override {
    const gfx::RectF all(GetLocalBounds());
    if (const float alpha = GetState() == STATE_PRESSED ? 0.32f : GetState() == STATE_HOVERED ? 0.2f : 0; alpha > 0) {
      canvas->DrawRoundRect(all, words_.empty() ? all.height() / 2 : 6, White(alpha));
    }
    gfx::PointF c = all.CenterPoint();
    if (!words_.empty()) {
      c.set_x(10 + kBackWidth / 2.0f);
      canvas->DrawStringRect(words_, Words(12, gfx::Font::Weight::MEDIUM), SK_ColorWHITE,
                             gfx::Rect(10 + kBackWidth + 5, 0, width() - 10 - kBackWidth - 5, height()));
    }
    Draw(canvas, c);
  }

 private:
  static constexpr int kBackWidth = 18;

  void SetName(const std::u16string& name) {
    GetViewAccessibility().SetName(name);
    SetTooltipText(name);
  }

  void Draw(gfx::Canvas* canvas, gfx::PointF c) {
    const auto at = [&](double x, double y) { return gfx::PointF(c.x() + x, c.y() + y); };
    switch (glyph_) {
      case Glyph::kClose:
        canvas->DrawLine(at(-4.4, -4.4), at(4.4, 4.4), Line(1.9));
        canvas->DrawLine(at(4.4, -4.4), at(-4.4, 4.4), Line(1.9));
        break;
      case Glyph::kMinimize:
        canvas->DrawLine(at(-4.7, 0), at(4.7, 0), Line(1.9));
        break;
      // A picture going back into its frame.
      case Glyph::kBack: {
        SkPathBuilder frame;
        frame.moveTo(c.x() + 7.7, c.y() - 0.5).lineTo(c.x() + 7.7, c.y() - 3.6);
        frame.quadTo(c.x() + 7.7, c.y() - 5.7, c.x() + 5.6, c.y() - 5.7).lineTo(c.x() - 5.6, c.y() - 5.7);
        frame.quadTo(c.x() - 7.7, c.y() - 5.7, c.x() - 7.7, c.y() - 3.6).lineTo(c.x() - 7.7, c.y() + 3.6);
        frame.quadTo(c.x() - 7.7, c.y() + 5.7, c.x() - 5.6, c.y() + 5.7).lineTo(c.x() - 0.6, c.y() + 5.7);
        canvas->DrawPath(frame.detach(), Line(1.5));
        canvas->DrawRoundRect(gfx::RectF(c.x() + 1.6, c.y() + 1.6, 7, 5), 1.2, White());
        canvas->DrawLine(at(1.4, 0.4), at(-3.6, -2.6), Line(1.4));
        canvas->DrawLine(at(-3.8, 0), at(-3.8, -2.8), Line(1.4));
        canvas->DrawLine(at(-3.8, -2.8), at(-0.8, -2.8), Line(1.4));
        break;
      }
      // 22 x 26 of ink at 28, 35 x 39 at 44.
      case Glyph::kPlay: {
        const double w = size_ * 0.79, h = size_ * 0.9, r = size_ * 0.04;
        SkPathBuilder path;
        path.moveTo(c.x() - w / 2 + r, c.y() - h / 2 + r).lineTo(c.x() + w / 2 - r, c.y()).lineTo(c.x() - w / 2 + r, c.y() + h / 2 - r).close();
        const SkPath shape = path.detach();
        canvas->DrawPath(shape, White());
        canvas->DrawPath(shape, Line(2 * r));
        break;
      }
      case Glyph::kPause: {
        const double w = size_ * 0.24, h = size_ * 0.82, gap = size_ * 0.2;
        for (const double x : {-gap / 2 - w, gap / 2}) {
          canvas->DrawRoundRect(gfx::RectF(c.x() + x, c.y() - h / 2, w, h), size_ * 0.05, White());
        }
        break;
      }
      // An open ring with its arrow head at the top, 15 within: 30 x 32.5 of ink at 28.
      case Glyph::kSkipBack:
      case Glyph::kSkipAhead: {
        const double way = glyph_ == Glyph::kSkipBack ? -1 : 1, r = size_ * SkipRing::kRadius, y = size_ * 0.06;
        const double stroke = size_ * 0.085, head = size_ * SkipRing::kHead;
        const SkipRing open = SkipRingFor(way > 0);
        SkPathBuilder ring;
        ring.addArc(SkRect::MakeLTRB(c.x() - r, c.y() + y - r, c.x() + r, c.y() + y + r), open.start, open.sweep);
        canvas->DrawPath(ring.detach(), Line(stroke));
        SkPathBuilder arrow;
        arrow.moveTo(c.x() - way * head * 0.35, c.y() + y - r - head).lineTo(c.x() + way * size_ * SkipRing::kTip, c.y() + y - r).lineTo(c.x() - way * head * 0.35, c.y() + y - r + head).close();
        canvas->DrawPath(arrow.detach(), White());
        const int box = static_cast<int>(size_);
        canvas->DrawStringRectWithFlags(u"15", Words(static_cast<int>(std::round(size_ * 0.4)), gfx::Font::Weight::BOLD), SK_ColorWHITE,
                                        gfx::Rect(static_cast<int>(std::round(c.x())) - box / 2, static_cast<int>(std::round(c.y() + y)) - box / 2, box, box),
                                        gfx::Canvas::TEXT_ALIGN_CENTER);
        break;
      }
    }
  }

  Glyph glyph_;
  double size_;
  std::u16string words_;
};

BEGIN_METADATA(PictureButton)
END_METADATA

// Arc's scrubber: a white capsule filling over white 30 %. A press goes to that spot and a drag seeks, slower the higher the
// pointer is. A playing video holds while it is held.
class PictureScrubber : public views::View {
  METADATA_HEADER(PictureScrubber, views::View)

 public:
  explicit PictureScrubber(const PictureActions& actions) : actions_(actions) {
    GetViewAccessibility().SetRole(ax::mojom::Role::kSlider);
    GetViewAccessibility().SetName(Text("Time"));
  }

  bool dragging() const { return drag_; }
  void SetPlaying(bool playing) { playing_ = playing; }
  void SetTrack(const gfx::RectF& track) { track_ = track; }
  // The page's word on where the video is. A drag knows better until it ends.
  void Update() {
    const auto [at, length] = actions_.time.Run();
    length_ = length.is_max() || !length.is_positive() ? 0 : length.InSecondsF();
    if (!drag_ && at_ != at.InSecondsF()) {
      at_ = at.InSecondsF();
    }
    SetVisible(length_ > 0);
    SchedulePaint();
  }

  void OnPaint(gfx::Canvas* canvas) override {
    canvas->DrawRoundRect(track_, track_.height() / 2, White(0.3));
    gfx::RectF fill = track_;
    fill.set_width(length_ > 0 ? track_.width() * std::clamp(at_ / length_, 0.0, 1.0) : 0);
    canvas->ClipRect(fill);
    canvas->DrawRoundRect(track_, track_.height() / 2, White());
  }

  bool OnMousePressed(const ui::MouseEvent& event) override {
    if (!event.IsOnlyLeftMouseButton() || length_ <= 0 || track_.width() <= 0) {
      return false;
    }
    drag_ = true;
    held_ = playing_;
    if (held_) {
      actions_.controller->Pause();
    }
    from_y_ = event.y();
    last_x_ = event.x();
    Seek(std::clamp((event.x() - track_.x()) / static_cast<double>(track_.width()), 0.0, 1.0) * length_);
    return true;
  }
  bool OnMouseDragged(const ui::MouseEvent& event) override {
    const double way = event.x() - last_x_;
    last_x_ = event.x();
    Seek(std::clamp(at_ + way / track_.width() * length_ * ScrubberRate(from_y_ - event.y()), 0.0, length_));
    return true;
  }
  void OnMouseReleased(const ui::MouseEvent& event) override { Release(); }
  void OnMouseCaptureLost() override { Release(); }

 private:
  void Seek(double seconds) {
    at_ = seconds;
    SchedulePaint();
    actions_.controller->SeekTo(base::Seconds(seconds));
  }
  void Release() {
    if (std::exchange(drag_, false) && held_) {
      actions_.controller->Play();
    }
  }

  const PictureActions actions_;
  gfx::RectF track_;
  double at_ = 0, length_ = 0;
  bool drag_ = false, held_ = false, playing_ = false;
  int from_y_ = 0, last_x_ = 0;
};

BEGIN_METADATA(PictureScrubber)
END_METADATA

// The subtitles of the video's page: white on a dark box, bottom centre (PictureInPictureCaptionsView). It takes no click.
class PictureCaption : public views::View {
  METADATA_HEADER(PictureCaption, views::View)

 public:
  PictureCaption() {
    SetPaintToLayer();
    layer()->SetFillsBoundsOpaquely(false);
    layer()->SetName("CraPictureCaption");
    SetCanProcessEventsWithinSubtree(false);
    Now() = this;
  }
  ~PictureCaption() override {
    if (Now() == this) {
      Now() = nullptr;
    }
  }

  static raw_ptr<PictureCaption>& Now() {
    static base::NoDestructor<raw_ptr<PictureCaption>> now;
    return *now;
  }

  void Say(const std::u16string& lines) {
    if (lines != lines_) {
      lines_ = lines;
      SchedulePaint();
    }
  }
  void MakeRoom(bool controls) {
    if (controls != controls_) {
      controls_ = controls;
      SchedulePaint();
    }
  }

  void OnPaint(gfx::Canvas* canvas) override {
    if (lines_.empty()) {
      return;
    }
    const gfx::FontList font = Words(static_cast<int>(CaptionFont(width())), gfx::Font::Weight::MEDIUM);
    constexpr int kHow = gfx::Canvas::MULTI_LINE | gfx::Canvas::TEXT_ALIGN_CENTER | gfx::Canvas::NO_SUBPIXEL_RENDERING;
    int w = static_cast<int>(width() * kCaptionWidth), h = 0;
    gfx::Canvas::SizeStringInt(lines_, font, &w, &h, 0, kHow);
    const gfx::Rect box(static_cast<int>(std::round((width() - w) / 2.0 - 6)),
                        height() - static_cast<int>(CaptionBottom(width(), height(), controls_)) - (h + 4), w + 12, h + 4);
    cc::PaintFlags dark;
    dark.setAntiAlias(true);
    dark.setColor(SkColor4f{0, 0, 0, static_cast<float>(kCaptionAlpha)});
    canvas->DrawRoundRect(gfx::RectF(box), kCaptionRadius, dark);
    // A point more each way: the lines are cut again as they are drawn, and mustn't be cut shorter.
    canvas->DrawStringRectWithFlags(lines_, font, SK_ColorWHITE, gfx::Rect(box.x() + 5, box.y() + 2, w + 2, h + 1), kHow);
  }

 private:
  std::u16string lines_;
  bool controls_ = false;
};

BEGIN_METADATA(PictureCaption)
END_METADATA

class ArcControls : public PictureControls {
  METADATA_HEADER(ArcControls, views::View)

 public:
  explicit ArcControls(PictureActions actions) : actions_(std::move(actions)) {
    SetPaintToLayer();
    layer()->SetFillsBoundsOpaquely(false);
    layer()->SetOpacity(0);
    layer()->SetName("CraPictureControls");
    back_ = AddChildView(std::make_unique<PictureButton>(Glyph::kBack, 13, Text("Back to Tab"), actions_.back));
    minimize_ = AddChildView(std::make_unique<PictureButton>(Glyph::kMinimize, 12, Text("Minimize"), base::BindRepeating(&Minimize, actions_.minimize)));
    close_ = AddChildView(std::make_unique<PictureButton>(Glyph::kClose, 12, Text("Close"), actions_.close));
    play_ = AddChildView(std::make_unique<PictureButton>(Glyph::kPlay, 28, Text("Play"), actions_.toggle));
    skip_back_ = AddChildView(std::make_unique<PictureButton>(Glyph::kSkipBack, 28, Text("Skip back 15 seconds"), base::BindRepeating(actions_.skip, base::Seconds(-kPictureSkip))));
    skip_ahead_ = AddChildView(std::make_unique<PictureButton>(Glyph::kSkipAhead, 28, Text("Skip ahead 15 seconds"), base::BindRepeating(actions_.skip, base::Seconds(kPictureSkip))));
    scrubber_ = AddChildView(std::make_unique<PictureScrubber>(actions_));
    scrubber_->SetVisible(false);
  }

  bool shown() const { return shown_; }

  // A button takes its click while faded out too (#134); the scrubber only while it shows.
  bool Takes(const gfx::Point& point) const override {
    for (const PictureButton* button : Buttons()) {
      if (button->GetVisible() && button->bounds().Contains(point)) {
        return true;
      }
    }
    return shown_ && scrubber_->GetVisible() && scrubber_->bounds().Contains(point);
  }

  void Show(bool on, bool fade) override {
    // They stay while the pointer rests on a button.
    if (!on && (scrubber_->dragging() || (IsMouseHovered() && std::ranges::any_of(Buttons(), [](const PictureButton* b) { return b->GetVisible() && b->IsMouseHovered(); })))) {
      return;
    }
    if (on == shown_) {
      return;
    }
    shown_ = on;
    if (on) {
      InvalidateLayout();
      scrubber_->Update();
      clock_.Start(FROM_HERE, base::Milliseconds(250), scrubber_.get(), &PictureScrubber::Update);
    } else {
      clock_.Stop();
    }
    ui::ScopedLayerAnimationSettings settings(layer()->GetAnimator());
    settings.SetTransitionDuration(base::Milliseconds(fade ? kPictureFadeMs : 0));
    settings.SetTweenType(gfx::Tween::EASE_IN_OUT);
    settings.SetPreemptionStrategy(ui::LayerAnimator::IMMEDIATELY_ANIMATE_TO_NEW_TARGET);
    layer()->SetOpacity(on ? 1 : 0);
  }

  void SetPlaying(bool playing) override {
    play_->Become(playing ? Glyph::kPause : Glyph::kPlay, playing ? Text("Pause") : Text("Play"));
    scrubber_->SetPlaying(playing);
  }

  void Layout(PassKey) override {
    const std::u16string address = Address();
    back_->SetWords(LabelsBackToTab(width()) ? Text("Back to Tab") : std::u16string());
    const int wanted = address.empty() ? 0 : gfx::GetStringWidth(address, AddressFont()) + 8;
    const PictureTopBar bar = TopBarOf(width(), back_->WidthWanted(), wanted);
    back_->SetBoundsRect(Whole(bar.back));
    minimize_->SetBoundsRect(Whole(bar.minimize));
    close_->SetBoundsRect(Whole(bar.close));
    address_ = bar.address ? Whole(*bar.address) : gfx::Rect();
    const PictureCentre centre = CentreOf(width(), height());
    const double x = width() / 2.0, y = height() / 2.0;
    play_->SetGlyphSize(centre.play_size);
    play_->SetBoundsRect(Whole({x - centre.play / 2, y - centre.play / 2, centre.play, centre.play}));
    for (PictureButton* skip : {skip_back_.get(), skip_ahead_.get()}) {
      skip->SetGlyphSize(centre.skip_size);
      skip->SetVisible(centre.skips);
      const double left = skip == skip_back_ ? x - centre.play / 2 - centre.gap - centre.skip : x + centre.play / 2 + centre.gap;
      skip->SetBoundsRect(Whole({left, y - centre.skip / 2, centre.skip, centre.skip}));
    }
    const Box area = ScrubberArea(width(), height()), track = ScrubberTrack(width(), height());
    scrubber_->SetBoundsRect(Whole(area));
    scrubber_->SetTrack(gfx::RectF(track.x - scrubber_->x(), track.y - scrubber_->y(), track.width, track.height));
    SchedulePaint();
  }

  void OnPaint(gfx::Canvas* canvas) override {
    canvas->FillRect(GetLocalBounds(), SkColorSetA(SK_ColorBLACK, static_cast<int>(std::round(255 * kPictureScrim))));
    if (!address_.IsEmpty()) {
      canvas->DrawStringRectWithFlags(gfx::ElideText(Address(), AddressFont(), address_.width(), gfx::ELIDE_MIDDLE), AddressFont(), SK_ColorWHITE, address_,
                                      gfx::Canvas::TEXT_ALIGN_CENTER);
    }
  }

 private:
  static gfx::FontList AddressFont() { return Words(static_cast<int>(kPictureAddressSize), gfx::Font::Weight::MEDIUM); }
  std::array<const PictureButton*, 6> Buttons() const { return {back_, minimize_, close_, play_, skip_back_, skip_ahead_}; }

  // PictureInPictureLayout.address(of:)
  std::u16string Address() const {
    const GURL& url = actions_.controller->GetWebContents()->GetLastCommittedURL();
    return url.SchemeIsFile() ? Text("File on your device") : base::UTF8ToUTF16(url.host());
  }

  const PictureActions actions_;
  raw_ptr<PictureButton> back_, minimize_, close_, play_, skip_back_, skip_ahead_;
  raw_ptr<PictureScrubber> scrubber_;
  gfx::Rect address_;
  bool shown_ = false;
  base::RepeatingTimer clock_;
};

BEGIN_METADATA(ArcControls)
END_METADATA

// The strip that stays in sight of a window tucked away at the screen's edge (PictureInPictureStripView): the video under the
// controls' dark layer, with an arrow pointing back into the screen.
class PictureStrip : public views::View {
  METADATA_HEADER(PictureStrip, views::View)

 public:
  PictureStrip() {
    SetPaintToLayer();
    layer()->SetFillsBoundsOpaquely(false);
    layer()->SetName("CraPictureStrip");
    SetCanProcessEventsWithinSubtree(false);
    SetVisible(false);
  }

  void Show(bool on, bool right, double wide) {
    right_ = right;
    wide_ = static_cast<float>(wide);
    SetVisible(on);
    SchedulePaint();
  }

  void OnPaint(gfx::Canvas* canvas) override {
    const float wide = wide_, left = right_ ? 0 : width() - wide;
    canvas->FillRect(gfx::Rect(static_cast<int>(left), 0, static_cast<int>(wide), height()), SkColorSetA(SK_ColorBLACK, static_cast<int>(std::round(255 * kPictureScrim))));
    // chevron.compact.left, 18 points: 5.5 wide and 19 tall.
    const float x = left + wide / 2, y = height() / 2.f, tip = right_ ? -2.75f : 2.75f;
    canvas->DrawPath(SkPathBuilder().moveTo(x - tip, y - 9.5f).lineTo(x + tip, y).lineTo(x - tip, y + 9.5f).detach(), Line(2.4f));
  }

 private:
  bool right_ = false;
  float wide_ = 0;
};

BEGIN_METADATA(PictureStrip)
END_METADATA

// The controls, which fade, and over them the subtitles, which don't.
class PictureOver : public PictureControls {
  METADATA_HEADER(PictureOver, views::View)

 public:
  explicit PictureOver(PictureActions actions) {
    SetPaintToLayer();
    layer()->SetFillsBoundsOpaquely(false);
    controls_ = AddChildView(std::make_unique<ArcControls>(std::move(actions)));
    caption_ = AddChildView(std::make_unique<PictureCaption>());
    strip_ = AddChildView(std::make_unique<PictureStrip>());
    Now() = this;
  }
  ~PictureOver() override {
    if (Now() == this) {
      Now() = nullptr;
    }
  }

  static raw_ptr<PictureOver>& Now() {
    static base::NoDestructor<raw_ptr<PictureOver>> now;
    return *now;
  }

  void ShowStrip(bool on, bool right, double wide) {
    if (on) {
      Show(false, false);
    }
    strip_->Show(on, right, wide);
  }

  bool Takes(const gfx::Point& point) const override { return controls_->Takes(point); }
  void Show(bool on, bool fade) override {
    controls_->Show(on && !strip_->GetVisible(), fade);
    caption_->MakeRoom(controls_->shown());
  }
  void SetPlaying(bool playing) override { controls_->SetPlaying(playing); }
  void Layout(PassKey) override {
    controls_->SetBoundsRect(GetLocalBounds());
    caption_->SetBoundsRect(GetLocalBounds());
    strip_->SetBoundsRect(GetLocalBounds());
  }

 private:
  raw_ptr<ArcControls> controls_;
  raw_ptr<PictureCaption> caption_;
  raw_ptr<PictureStrip> strip_;
};

BEGIN_METADATA(PictureOver)
END_METADATA

// Where the window was left, "x y width height" in a file of its own (PictureInPictureChrome.remember).
struct Place {
  base::FilePath file;
  std::optional<Box> left;
  gfx::Rect opened;
};
Place& Left() {
  static base::NoDestructor<Place> place;
  return *place;
}

gfx::Rect FrameFor(const gfx::Size& video, const gfx::Rect& free) {
  const Box frame = PictureFrame(static_cast<double>(video.width()) / video.height(), {double(free.x()), double(free.y()), double(free.width()), double(free.height())}, Left().left);
  gfx::Rect out = Whole(frame);
  // Partly off the screen it comes in, as a drop there does.
  if (!free.Contains(out)) {
    gfx::Rect room = free;
    room.Inset(10);
    out.AdjustToFit(room.Contains(gfx::Rect(room.origin(), out.size())) ? room : free);
  }
  Left().opened = out;
  return out;
}

// Only a frame the person gave it. One tucked away comes back on the screen: the next video opens there.
void Remember(const gfx::Rect& last) {
  const gfx::Rect frame = TuckedPictureHome().value_or(last);
  const Box now{double(frame.x()), double(frame.y()), double(frame.width()), double(frame.height())};
  if (frame.IsEmpty() || Left().left == now || Left().opened.ApproximatelyEqual(frame, 2)) {
    return;
  }
  Left().left = now;
  base::ThreadPool::PostTask(FROM_HERE, {base::MayBlock(), base::TaskShutdownBehavior::BLOCK_SHUTDOWN},
                             base::BindOnce([](const base::FilePath& file, const std::string& text) { base::WriteFile(file, text); }, Left().file,
                                            base::StringPrintf("%d %d %d %d", frame.x(), frame.y(), frame.width(), frame.height())));
}

}  // namespace

void ShowPictureCaption(const std::u16string& lines) {
  if (PictureCaption::Now()) {
    PictureCaption::Now()->Say(lines);
  }
}

void ShowPictureStrip(bool on, bool right, double wide) {
  if (PictureOver::Now()) {
    PictureOver::Now()->ShowStrip(on, right, wide);
  }
}

void InstallPictureControls(const base::FilePath& folder) {
  Left().file = folder.AppendASCII("pip-placement");
  if (std::string text; base::ReadFileToStringWithMaxSize(Left().file, &text, 64)) {
    if (const std::optional<std::array<int, 4>> at = ReadPlace(text)) {
      Left().left = Box{double((*at)[0]), double((*at)[1]), double((*at)[2]), double((*at)[3])};
    }
  }
  g_picture_controls = [](PictureActions actions) -> std::unique_ptr<PictureControls> { return std::make_unique<PictureOver>(std::move(actions)); };
  g_picture_frame = &FrameFor;
  g_picture_left = &Remember;
  InstallPictureGestures();
}

}  // namespace cra_desktop
