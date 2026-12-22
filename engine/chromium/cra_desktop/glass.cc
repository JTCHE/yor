#include "cra_desktop/glass.h"

#include <algorithm>
#include <memory>
#include <utility>

#include "base/no_destructor.h"
#include "base/time/time.h"
#include "build/build_config.h"
#include "third_party/skia/include/core/SkPath.h"
#include "third_party/skia/include/core/SkRRect.h"
#include "third_party/skia/include/core/SkRegion.h"
#include "ui/compositor/layer.h"
#include "ui/gfx/geometry/rect_conversions.h"
#include "ui/gfx/geometry/skia_conversions.h"
#include "ui/views/view.h"
#include "ui/views/widget/widget.h"
#include "ui/views/window/non_client_view.h"

#if BUILDFLAG(IS_WIN)
#include <windows.h>

#include <dwmapi.h>

#include "ui/views/win/hwnd_util.h"
#endif

#if BUILDFLAG(IS_LINUX)
#include "ui/aura/window.h"
#include "ui/aura/window_tree_host.h"
#include "ui/gfx/x/atom_cache.h"
#include "ui/gfx/x/connection.h"
#include "ui/gfx/x/xproto.h"
#include "ui/linux/linux_ui_delegate.h"
#include "ui/ozone/public/cra_backdrop.h"
#include "ui/views/widget/desktop_aura/desktop_window_tree_host_linux.h"
#endif

namespace cra_desktop {
namespace {

#if BUILDFLAG(IS_LINUX)
constexpr char kKwinBlur[] = "_KDE_NET_WM_BLUR_BEHIND_REGION";

bool IsX11() {
  const ui::LinuxUiDelegate* delegate = ui::LinuxUiDelegate::GetInstance();
  return delegate && delegate->GetBackend() == ui::LinuxUiBackend::kX11;
}

// KWin lists the effect on the root window while it runs it. The X server is asked once a second at most: a window being
// resized says where it is on every frame.
bool X11Blurs() {
  static base::TimeTicks asked;
  static bool blurs = false;
  if (const base::TimeTicks now = base::TimeTicks::Now(); asked.is_null() || now - asked > base::Seconds(1)) {
    asked = now;
    auto* connection = x11::Connection::Get();
    const auto listed = connection->ListProperties(connection->default_root()).Sync();
    blurs = listed && std::ranges::contains(listed->atoms, connection->GetAtom(kKwinBlur));
  }
  return blurs;
}

std::vector<Glass*>& Glasses() {
  static base::NoDestructor<std::vector<Glass*>> glasses;
  return *glasses;
}
#endif

}  // namespace

Glass::Glass(views::Widget* widget, base::RepeatingClosure changed) : widget_(widget), changed_(std::move(changed)) {
  gpu_.Observe(content::GpuDataManager::GetInstance());
  theme_.Observe(ui::NativeTheme::GetInstanceForNativeUi());
#if BUILDFLAG(IS_LINUX)
  Glasses().push_back(this);
  ui::g_cra_blur_changed = [] {
    for (Glass* glass : std::vector<Glass*>(Glasses())) {
      glass->changed_.Run();
      glass->Apply();
    }
  };
#endif
}

Glass::~Glass() {
#if BUILDFLAG(IS_LINUX)
  std::erase(Glasses(), this);
#endif
}

std::string Glass::Behind() const {
  // Nothing is behind a full screen, and a window without a surface that can be clear is black there.
  if (widget_->IsFullscreen() || !widget_->ShouldWindowContentsBeTransparent() || ui::NativeTheme::GetInstanceForNativeUi()->prefers_reduced_transparency()) {
    return "opaque";
  }
#if BUILDFLAG(IS_WIN)
  // Chromium gives its windows such a surface, with a system backdrop under it, from Windows 11 22H2 on a graphics card. Windows 10
  // has no documented way to blur what is behind a window.
  const HWND window = views::HWNDForWidget(widget_);
  const bool clear = window && (::GetWindowLongPtr(window, GWL_EXSTYLE) & WS_EX_NOREDIRECTIONBITMAP);
  return clear && PageBlurs::Can() ? "blurred" : "opaque";
#elif BUILDFLAG(IS_LINUX)
  if (!views::Widget::IsWindowCompositingSupported()) {
    return "opaque";
  }
  const bool blurs = IsX11() ? X11Blurs() : ui::g_cra_can_blur && ui::g_cra_can_blur();
  return blurs ? "blurred" : "sharp";
#else
  return "opaque";
#endif
}

void Glass::Show(bool on, bool dark) {
  if (on_ == on && dark_ == dark) {
    return;
  }
  const bool redraw = std::exchange(on_, on) != on;
  dark_ = dark;
  Apply();
  if (redraw) {
    RedrawFrame();
  }
}

void Glass::Shape(const gfx::Rect& window, float corner, const gfx::Rect& page) {
  SkRegion region;
  const SkVector round = SkVector::Make(corner, corner), square = SkVector::Make(0, 0);
  const SkVector corners[] = {round, round, square, square};
  SkRRect shape;
  shape.setRectRadii(gfx::RectToSkRect(window), corners);
  region.setPath(SkPath::RRect(shape), SkRegion(gfx::RectToSkIRect(window)));
  // Its corners are round.
  gfx::Rect covered = page;
  covered.Inset(gfx::Insets::VH(8, 0));
  if (!covered.IsEmpty()) {
    region.op(gfx::RectToSkIRect(covered), SkRegion::kDifference_Op);
  }
  std::vector<gfx::Rect> rects;
  for (SkRegion::Iterator each(region); !each.done(); each.next()) {
    rects.push_back(gfx::SkIRectToRect(each.rect()));
  }
  if (rects != region_) {
    region_ = std::move(rects);
    Apply();
  }
}

void Glass::OnGpuInfoUpdate() {
  changed_.Run();
}

void Glass::OnNativeThemeUpdated(ui::NativeTheme* observed_theme) {
  changed_.Run();
}

void Glass::Apply() {
#if BUILDFLAG(IS_WIN)
  const HWND window = views::HWNDForWidget(widget_);
  if (!window || !(::GetWindowLongPtr(window, GWL_EXSTYLE) & WS_EX_NOREDIRECTIONBITMAP)) {
    return;
  }
  // The acrylic blurs what is right behind the window, as the Mac's; Mica is a tint of the wallpaper. Off: Chromium's own.
  const DWM_SYSTEMBACKDROP_TYPE type = on_ ? DWMSBT_TRANSIENTWINDOW : DWMSBT_MAINWINDOW;
  ::DwmSetWindowAttribute(window, DWMWA_SYSTEMBACKDROP_TYPE, &type, sizeof(type));
  if (on_) {
    const BOOL dark = dark_;
    ::DwmSetWindowAttribute(window, DWMWA_USE_IMMERSIVE_DARK_MODE, &dark, sizeof(dark));
  }
#elif BUILDFLAG(IS_LINUX)
  aura::WindowTreeHost* host = widget_->GetNativeWindow() ? widget_->GetNativeWindow()->GetHost() : nullptr;
  if (!host) {
    return;
  }
  std::vector<gfx::Rect> pixels;
  if (on_) {
    for (const gfx::Rect& each : region_) {
      pixels.push_back(gfx::ScaleToEnclosedRect(each, host->device_scale_factor()));
    }
  }
  // Under Wayland the compositor may have come back with none of it.
  if (pixels == blurred_ && (pixels.empty() || IsX11())) {
    return;
  }
  blurred_ = pixels;
  if (!IsX11()) {
    if (ui::g_cra_blur) {
      ui::g_cra_blur(host->GetAcceleratedWidget(), pixels);
    }
    return;
  }
  auto* connection = x11::Connection::Get();
  const auto window = static_cast<x11::Window>(host->GetAcceleratedWidget());
  if (pixels.empty()) {
    connection->DeleteProperty(window, connection->GetAtom(kKwinBlur));
  } else {
    std::vector<uint32_t> values;
    for (const gfx::Rect& each : pixels) {
      for (int value : {each.x(), each.y(), each.width(), each.height()}) {
        values.push_back(static_cast<uint32_t>(value));
      }
    }
    connection->SetArrayProperty(window, connection->GetAtom(kKwinBlur), x11::Atom::CARDINAL, values);
  }
  connection->Flush();
#endif
}

void Glass::RedrawFrame() {
  if (views::NonClientView* frame = widget_->non_client_view()) {
    frame->frame_view()->SchedulePaint();
  }
#if BUILDFLAG(IS_LINUX)
  if (auto* host = static_cast<views::DesktopWindowTreeHostLinux*>(widget_->GetNativeWindow()->GetHost())) {
    host->UpdateFrameHints();
  }
#endif
}

PageBlurs::PageBlurs() = default;
PageBlurs::~PageBlurs() = default;

// static
bool PageBlurs::Can() {
  return content::GpuDataManager::GetInstance()->HardwareAccelerationEnabled();
}

void PageBlurs::Show(views::View* beside, const std::vector<gfx::Rect>& places, const std::vector<float>& corners) {
  // About the blur of the Mac's own materials.
  constexpr float kSigma = 30;
  places_ = places;
  while (views_.size() > places.size()) {
    views::View* gone = views_.back();
    views_.pop_back();
    gone->parent()->RemoveChildViewT(gone);
  }
  while (views_.size() < places.size()) {
    views::View* made = beside->parent()->AddChildView(std::make_unique<views::View>());
    made->SetCanProcessEventsWithinSubtree(false);
    made->SetPaintToLayer();
    made->layer()->SetFillsBoundsOpaquely(false);
    made->layer()->SetBackgroundBlur(kSigma);
    views_.push_back(made);
  }
  for (size_t i = 0; i < views_.size(); ++i) {
    ui::Layer* layer = views_[i]->layer();
    layer->SetRoundedCornerRadius(gfx::RoundedCornersF(i < corners.size() ? corners[i] : 0));
    layer->SetIsFastRoundedCorner(true);
  }
}

void PageBlurs::Stack(views::View* beside) {
  for (views::View* each : views_) {
    const auto above = beside->parent()->GetIndexOf(beside), own = beside->parent()->GetIndexOf(each);
    // Taking it out from under `beside` moves that one down by one.
    beside->parent()->ReorderChildView(each, *above > *own ? *above - 1 : *above);
  }
}

}  // namespace cra_desktop
