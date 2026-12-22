// The desktop's blur behind a window under Wayland (engine/chromium/ozone in the Cra repository), for cra_desktop/glass.cc:
// Chromium speaks neither protocol. Null, or false, where the compositor has none.
#ifndef UI_OZONE_PUBLIC_CRA_BACKDROP_H_
#define UI_OZONE_PUBLIC_CRA_BACKDROP_H_

#include <vector>

#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/native_ui_types.h"

namespace ui {

// Whether the compositor blurs what is behind a window now: KWin's effect can be turned off while it runs.
inline bool (*g_cra_can_blur)() = nullptr;
// Blurs what is behind `region`, in the window's pixels; empty: nothing.
inline void (*g_cra_blur)(gfx::AcceleratedWidget widget, const std::vector<gfx::Rect>& region) = nullptr;
// Run when the first of these gives another answer.
inline void (*g_cra_blur_changed)() = nullptr;

}  // namespace ui

#endif  // UI_OZONE_PUBLIC_CRA_BACKDROP_H_
