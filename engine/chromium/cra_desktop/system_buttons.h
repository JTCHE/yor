// Minimise, maximise and close as the desktop draws them, on Linux: GTK's theme, in the desktop's order and only those it has.
// The interface shows the pictures (captions.svelte.ts), with Windows' drawings where the desktop has none.
#ifndef CRA_DESKTOP_SYSTEM_BUTTONS_H_
#define CRA_DESKTOP_SYSTEM_BUTTONS_H_

#include <array>
#include <memory>
#include <string>
#include <vector>

#include "base/callback_list.h"
#include "base/functional/callback.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "ui/gfx/geometry/size.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/linux/window_button_order_observer.h"
#include "ui/native_theme/native_theme_observer.h"
#include "ui/views/window/frame_buttons.h"

namespace ui {
class NativeTheme;
class NavButtonProvider;
}  // namespace ui

namespace cra_desktop {

class SystemButtons : public ui::NativeThemeObserver, public ui::WindowButtonOrderObserver {
 public:
  static SystemButtons& Get();
  SystemButtons(const SystemButtons&) = delete;
  SystemButtons& operator=(const SystemButtons&) = delete;

  // `told` hears of them at once if they are drawn, then each time they are again: JSON, "{}" for none.
  using Told = base::RepeatingCallback<void(const std::string&)>;
  base::CallbackListSubscription Follow(Told told);
  // For a window of this scale. Only the greatest is kept.
  void Draw(float scale);

 private:
  friend class base::NoDestructor<SystemButtons>;
  // One button of a window that is maximised or not, in use or not.
  struct Drawn {
    views::FrameButton button;
    int width = 0;
    gfx::Size size;
    // At rest, hovered, pressed.
    std::array<gfx::ImageSkia, 3> images;
    std::array<std::string, 3> pictures;
  };

  SystemButtons();
  ~SystemButtons() override;

  // ui::NativeThemeObserver:
  void OnNativeThemeUpdated(ui::NativeTheme* theme) override;
  // ui::WindowButtonOrderObserver:
  void OnWindowButtonOrderingChange() override;

  // Once what is changing has: a theme says so several times.
  void Again();
  void Measure();
  // The next picture. A theme's glyph can take a while to read, so the window isn't held up for all of them.
  void DrawNext();
  // `inks`: its picture says what the theme's glyphs are drawn in.
  void Paint(Drawn& drawn, size_t state, bool inks = false);
  void Tell();

  const bool wanted_;
  float scale_ = 0;
  bool waits_ = false;
  std::unique_ptr<ui::NavButtonProvider> provider_;
  // Restored and in use, restored and not, maximised and in use, maximised and not.
  std::array<std::vector<Drawn>, 4> looks_;
  std::string ink_;
  std::string told_;
  base::RepeatingCallbackList<void(const std::string&)> followers_;
  base::WeakPtrFactory<SystemButtons> drawing_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SYSTEM_BUTTONS_H_
