#include "cra_desktop/popup_frame.h"

#include <algorithm>
#include <memory>
#include <string>
#include <utility>
#include <vector>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/memory/raw_ptr.h"
#include "base/no_destructor.h"
#include "base/task/sequenced_task_runner.h"
#include "base/time/time.h"
#include "base/values.h"
#include "build/build_config.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/views/extensions/extension_popup.h"
#include "cc/paint/paint_flags.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/popup_hook.h"
#include "cra_desktop/shell_library.h"
#include "ui/accessibility/ax_enums.mojom.h"
#include "ui/aura/window.h"
#include "ui/base/hit_test.h"
#include "ui/base/metadata/metadata_header_macros.h"
#include "ui/base/metadata/metadata_impl_macros.h"
#include "ui/color/color_id.h"
#include "ui/color/color_provider.h"
#include "ui/display/display.h"
#include "ui/display/screen.h"
#include "ui/events/event.h"
#include "ui/events/event_handler.h"
#include "ui/gfx/canvas.h"
#include "ui/gfx/color_utils.h"
#include "ui/views/accessibility/view_accessibility.h"
#include "ui/views/bubble/bubble_border.h"
#include "ui/views/bubble/bubble_frame_view.h"
#include "ui/views/controls/button/button.h"
#include "ui/views/view.h"
#include "ui/views/view_class_properties.h"
#include "ui/views/widget/widget.h"
#include "ui/views/widget/widget_observer.h"

#if BUILDFLAG(IS_LINUX)
#include "ui/ozone/public/ozone_platform.h"
#endif

namespace cra_desktop {
namespace {

// ExtensionPopupFrame.swift.
constexpr int kBorder = 1;
constexpr int kTitleBar = 34;
constexpr int kLight = 14;
constexpr int kFirstLight = 18;
constexpr int kNextLight = 23;
// ExtensionPopover.swift.
constexpr int kCorner = 12;
// How far a popup keeps from the screen's edges, in both.
constexpr int kScreenMargin = 4;
// A press the person means as a click moves less than this.
constexpr int kDragSlop = 4;

bool IsDark(const views::View& view) {
  return view.GetColorProvider() && color_utils::IsDark(view.GetColorProvider()->GetColor(ui::kColorDialogBackground));
}
// NSColor.windowBackgroundColor.
SkColor Ground(bool dark) {
  return dark ? SkColorSetRGB(0x32, 0x32, 0x32) : SkColorSetRGB(0xEC, 0xEC, 0xEC);
}

// The red light, with its cross under the pointer (TrafficLight).
class CloseLight : public views::Button {
  METADATA_HEADER(CloseLight, views::Button)

 public:
  explicit CloseLight(PressedCallback press) : Button(std::move(press)) {
    GetViewAccessibility().SetName(Text("Close"));
    SetFocusBehavior(FocusBehavior::ACCESSIBLE_ONLY);
  }

  // views::Button:
  void PaintButtonContents(gfx::Canvas* canvas) override {
    cc::PaintFlags flags;
    flags.setAntiAlias(true);
    flags.setColor(SkColorSetRGB(0xFF, 0x5F, 0x57));
    const gfx::PointF middle = gfx::RectF(GetLocalBounds()).CenterPoint();
    canvas->DrawCircle(middle, kLight / 2.f, flags);
    if (GetState() != STATE_HOVERED && GetState() != STATE_PRESSED) {
      return;
    }
    flags.setStyle(cc::PaintFlags::kStroke_Style);
    flags.setStrokeWidth(1.4f);
    flags.setStrokeCap(cc::PaintFlags::kRound_Cap);
    flags.setColor(SkColorSetARGB(0x99, 0x4D, 0, 0));
    canvas->DrawLine(middle + gfx::Vector2dF(-2.5f, -2.5f), middle + gfx::Vector2dF(2.5f, 2.5f), flags);
    canvas->DrawLine(middle + gfx::Vector2dF(2.5f, -2.5f), middle + gfx::Vector2dF(-2.5f, 2.5f), flags);
  }
  void StateChanged(ButtonState old_state) override { SchedulePaint(); }
};

BEGIN_METADATA(CloseLight)
END_METADATA

// Arc's title bar: a live close light, two that are off, and the rest drags the window.
class TitleBar : public views::View {
  METADATA_HEADER(TitleBar, views::View)

 public:
  using Dragged = base::RepeatingCallback<void(const gfx::Vector2d& by, bool ends)>;
  TitleBar(base::RepeatingClosure close, base::RepeatingClosure begins, Dragged dragged)
      : begins_(std::move(begins)), dragged_(std::move(dragged)) {
    auto* light = AddChildView(std::make_unique<CloseLight>(std::move(close)));
    light->SetBounds(kFirstLight - kLight / 2 - 1, (kTitleBar - kLight) / 2 - 1, kLight + 2, kLight + 2);
  }

  // views::View:
  void OnPaint(gfx::Canvas* canvas) override {
    const bool dark = IsDark(*this);
    canvas->FillRect(GetLocalBounds(), Ground(dark));
    cc::PaintFlags flags;
    flags.setAntiAlias(true);
    flags.setColor(dark ? SkColorSetRGB(0x55, 0x55, 0x55) : SkColorSetRGB(0xCF, 0xCF, 0xCF));
    for (int i = 1; i < 3; ++i) {
      canvas->DrawCircle(gfx::PointF(kFirstLight + kNextLight * i, kTitleBar / 2.f), kLight / 2.f, flags);
    }
  }
  void OnThemeChanged() override {
    views::View::OnThemeChanged();
    SchedulePaint();
  }
  bool OnMousePressed(const ui::MouseEvent& event) override {
    if (!event.IsOnlyLeftMouseButton()) {
      return false;
    }
    from_ = display::Screen::Get()->GetCursorScreenPoint();
    begins_.Run();
    return true;
  }
  bool OnMouseDragged(const ui::MouseEvent& event) override {
    dragged_.Run(display::Screen::Get()->GetCursorScreenPoint() - from_, /*ends=*/false);
    return true;
  }
  void OnMouseReleased(const ui::MouseEvent& event) override {
    dragged_.Run(display::Screen::Get()->GetCursorScreenPoint() - from_, /*ends=*/true);
  }

 private:
  const base::RepeatingClosure begins_;
  const Dragged dragged_;
  gfx::Point from_;
};

BEGIN_METADATA(TitleBar)
END_METADATA

class Frame;
Frame* g_shown = nullptr;

// A press in the browser's window while a popup is up only closes it, as in Arc (ExtensionPopupFocus.pressOnlyCloses): it
// opens no tab and follows no link, and the popup's own button doesn't open it again. The window coming to the front may
// have closed the popup just before the press gets here.
class PressGuard : public ui::EventHandler, public views::WidgetObserver {
 public:
  static PressGuard& Get() {
    static base::NoDestructor<PressGuard> guard;
    return *guard;
  }

  void Watch(views::Widget* widget) {
    if (std::ranges::contains(widgets_, widget)) {
      return;
    }
    widgets_.push_back(widget);
    widget->AddObserver(this);
    widget->GetNativeWindow()->AddPreTargetHandler(this, ui::EventTarget::Priority::kSystem);
  }
  void Closed() { closed_ = base::TimeTicks::Now(); }

  // ui::EventHandler:
  void OnMouseEvent(ui::MouseEvent* event) override {
    if (event->type() == ui::EventType::kMousePressed) {
      const bool just_closed = base::TimeTicks::Now() - closed_ < base::Milliseconds(250);
      swallows_ = (ClosePopup() || just_closed) && !(event->flags() & ui::EF_IS_NON_CLIENT);
      closed_ = base::TimeTicks();
    }
    if (swallows_ && (event->type() == ui::EventType::kMousePressed || event->type() == ui::EventType::kMouseDragged ||
                      event->type() == ui::EventType::kMouseReleased)) {
      swallows_ = event->type() != ui::EventType::kMouseReleased;
      event->StopPropagation();
    }
  }
  std::string_view GetLogContext() const override { return "CraPopupPressGuard"; }

  // views::WidgetObserver:
  void OnWidgetDestroying(views::Widget* widget) override {
    widget->GetNativeWindow()->RemovePreTargetHandler(this);
    widget->RemoveObserver(this);
    std::erase(widgets_, widget);
  }

 private:
  std::vector<raw_ptr<views::Widget>> widgets_;
  base::TimeTicks closed_;
  bool swallows_ = false;
};

class Frame : public PopupFrame {
 public:
  Frame(CraView* view, views::BubbleDialogDelegateView* popup)
      : window_(view->window()), look_(view->extension_look()), popup_(popup), offset_(look_.offset) {
    // Arc's is a window of its own, which may be larger than the browser's and be dragged off it. A popover stays at its button,
    // in the browser's window: its arrow shows on a desktop that can't draw through a window too.
    popup->set_use_desktop_widget_override(!look_.popover);
    if (look_.popover) {
      popup->SetArrow(views::BubbleBorder::TOP_CENTER);
    } else {
      bar_ = popup->AddChildView(std::make_unique<TitleBar>(
          base::BindRepeating([](views::BubbleDialogDelegateView* popup) { popup->GetWidget()->Close(); }, base::Unretained(popup)),
          base::BindRepeating(&Frame::Begin, base::Unretained(this)), base::BindRepeating(&Frame::Drag, base::Unretained(this))));
      bar_->SetProperty(views::kViewIgnoredByLayoutKey, true);
    }
    PressGuard::Get().Watch(view->GetWidget());
    g_shown = this;
    TellShown(true);
  }
  ~Frame() override {
    if (g_shown == this) {
      g_shown = nullptr;
      TellShown(false);
    }
  }

  views::BubbleDialogDelegateView* popup() { return popup_; }

  // PopupFrame:
  gfx::Insets insets() const override { return look_.popover ? gfx::Insets() : gfx::Insets::TLBR(kTitleBar, kBorder, kBorder, kBorder); }
  gfx::RoundedCornersF page_corners() const override {
    return look_.popover ? gfx::RoundedCornersF(kCorner) : gfx::RoundedCornersF(0, 0, kCorner - kBorder, kCorner - kBorder);
  }
  void Added() override {
    if (look_.popover) {
      // One too wide to be centred moves along its arrow, which Chromium does on Windows alone.
      popup_->set_adjust_if_offscreen(true);
      popup_->GetBubbleFrameView()->SetDisplayVisibleArrow(true);
    } else {
      popup_->SetBackgroundColor(Ground(IsDark(*popup_)));
    }
  }
  void Layout() override {
    if (bar_) {
      bar_->SetBounds(0, 0, popup_->width(), kTitleBar);
    }
  }
  void LostFocus() override { PressGuard::Get().Closed(); }
  gfx::Rect Place(const gfx::Rect& opens) override {
    opens_ = opens;
    if (look_.popover) {
      return opens;
    }
#if BUILDFLAG(IS_LINUX)
    // On Wayland, where the screen's edge isn't known (Inside), the window's is the one a popup is sure to be seen within.
    if (!ui::OzonePlatform::GetInstance()->GetPlatformProperties().supports_global_screen_coordinates && popup_->anchor_widget()) {
      const int left = popup_->anchor_widget()->GetWindowBoundsInScreen().x() + kScreenMargin;
      const int seen = opens_.x() + popup_->GetBubbleFrameView()->GetInsets().left();
      opens_.Offset(std::max(0, left - seen), 0);
    }
#endif
    return Inside(opens_ + offset_);
  }

 private:
  // Close Tab closes it, not the tab behind (ExtensionPopupWindow.closes(forCloseCommandIn:)).
  void TellShown(bool on) const {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce([](const std::string& window, bool on) {
          ShellLibrary::Get().Send(window, base::WriteJson(base::DictValue().Set("do", "popupShown").Set("on", on)).value_or("{}"));
        }, window_, on));
  }

  // The whole of it on the screen the popup opens on. A Wayland window doesn't know where it is: the desktop sees to it.
  gfx::Rect Inside(gfx::Rect at) const {
#if BUILDFLAG(IS_LINUX)
    if (!ui::OzonePlatform::GetInstance()->GetPlatformProperties().supports_global_screen_coordinates) {
      return at;
    }
#endif
    gfx::Rect room = display::Screen::Get()->GetDisplayMatching(opens_).work_area();
    room.Inset(gfx::Insets::TLBR(0, kScreenMargin, kScreenMargin, kScreenMargin));
    const gfx::Insets shadow = popup_->GetBubbleFrameView()->GetInsets();
    gfx::Rect seen = at;
    seen.Inset(shadow);
    gfx::Rect kept = seen;
    kept.AdjustToFit(room);
    // One larger than the screen keeps its size and its title bar.
    at.Offset(kept.origin() - seen.origin());
    return at;
  }

  void Begin() { began_ = offset_ = popup_->GetWidget()->GetWindowBoundsInScreen().origin() - opens_.origin(); }
  void Drag(const gfx::Vector2d& by, bool ends) {
    offset_ = began_ + by;
    popup_->GetWidget()->SetBounds(Place(opens_));
    if (ends) {
      offset_ = popup_->GetWidget()->GetWindowBoundsInScreen().origin() - opens_.origin();
      if (std::abs(by.x()) + std::abs(by.y()) > kDragSlop) {
        ShellLibrary::Get().Send(window_, base::WriteJson(base::DictValue().Set("do", "popupMoved").Set("x", offset_.x()).Set("y", offset_.y())).value_or("{}"));
      }
    }
  }

  const std::string window_;
  const CraView::ExtensionLook look_;
  const raw_ptr<views::BubbleDialogDelegateView> popup_;
  raw_ptr<TitleBar> bar_ = nullptr;
  gfx::Rect opens_;
  gfx::Vector2d offset_, began_;
};

}  // namespace

void InstallPopupFrames() {
  g_popup_frame = [](BrowserWindowInterface* browser, const std::string& extension, views::BubbleDialogDelegateView* popup) -> std::unique_ptr<PopupFrame> {
    CraView* view = CraView::ShowingFor(browser);
    return view && view->GetWidget() ? std::make_unique<Frame>(view, popup) : nullptr;
  };
}

bool ClosePopup() {
  auto* popup = g_shown ? static_cast<ExtensionPopup*>(g_shown->popup()) : nullptr;
  if (!popup || !popup->GetWidget() || (!popup->GetWidget()->IsClosed() && !popup->GetWidget()->IsVisible())) {
    return false;
  }
  // The window coming to the front may have closed it already.
  popup->CloseForPress();
  return popup->GetWidget()->IsClosed();
}

}  // namespace cra_desktop
