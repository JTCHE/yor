#ifndef CRA_DESKTOP_GLASS_H_
#define CRA_DESKTOP_GLASS_H_

#include <optional>
#include <string>
#include <vector>

#include "base/functional/callback.h"
#include "base/memory/raw_ptr.h"
#include "base/scoped_observation.h"
#include "content/public/browser/gpu_data_manager.h"
#include "content/public/browser/gpu_data_manager_observer.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/rounded_corners_f.h"
#include "ui/native_theme/native_theme.h"
#include "ui/native_theme/native_theme_observer.h"

namespace views {
class View;
class Widget;
}  // namespace views

namespace cra_desktop {

// A window that lets the desktop show through its interface, blurred where the system can: the acrylic of Windows 11, KWin's
// blur under Wayland and X11. The interface draws the colours over it (CraCore's DesktopGlass), and asks for it only while it does.
class Glass : public content::GpuDataManagerObserver, public ui::NativeThemeObserver {
 public:
  // Runs `changed` when Behind() may be another.
  Glass(views::Widget* widget, base::RepeatingClosure changed);
  Glass(const Glass&) = delete;
  Glass& operator=(const Glass&) = delete;
  ~Glass() override;

  // What there is behind the window, as CraCore's DesktopBehind: "blurred", "sharp" (it shows as it is), or "opaque".
  std::string Behind() const;

  // The interface draws see-through now, over a `dark` glass or a pale one.
  void Show(bool on, bool dark);
  bool on() const { return on_; }

  // Where the window shows something of it: `window`, in the widget, with corners of `corner` at its top, but `page`.
  void Shape(const gfx::Rect& window, float corner, const gfx::Rect& page);

  // content::GpuDataManagerObserver:
  void OnGpuInfoUpdate() override;

  // ui::NativeThemeObserver:
  void OnNativeThemeUpdated(ui::NativeTheme* observed_theme) override;

 private:
  void Apply();
  // The frame is drawn again, clear or not, and the compositor is told what of the window is opaque.
  void RedrawFrame();

  const raw_ptr<views::Widget> widget_;
  const base::RepeatingClosure changed_;
  bool on_ = false;
  bool dark_ = false;
  std::vector<gfx::Rect> region_;
  std::vector<gfx::Rect> blurred_;
  base::ScopedObservation<content::GpuDataManager, content::GpuDataManagerObserver> gpu_{this};
  base::ScopedObservation<ui::NativeTheme, ui::NativeThemeObserver> theme_{this};
};

// The parts of the interface that are glass over the page: the sidebar held out, the theme's card. Views with nothing but the
// page's blur, that take no clicks, between the pages and the interface.
class PageBlurs {
 public:
  PageBlurs();
  PageBlurs(const PageBlurs&) = delete;
  PageBlurs& operator=(const PageBlurs&) = delete;
  ~PageBlurs();

  // In `beside`'s parent, at `places` of it, each with corners of its own.
  void Show(views::View* beside, const std::vector<gfx::Rect>& places, const std::vector<float>& corners);
  // Under `beside`, over all else.
  void Stack(views::View* beside);
  const std::vector<raw_ptr<views::View>>& views() const { return views_; }
  const std::vector<gfx::Rect>& places() const { return places_; }

  // Whether this computer can: without a graphics card's help it would cost each frame of the page too much.
  static bool Can();

 private:
  std::vector<raw_ptr<views::View>> views_;
  std::vector<gfx::Rect> places_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_GLASS_H_
