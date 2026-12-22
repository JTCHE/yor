// Cra's hook into ui/ozone/platform/wayland/host/wayland_toplevel_window.cc: the desktop shows a window no more, or again (another
// desktop, minimized), which Chrome keeps to itself.
#ifndef CRA_DESKTOP_COVERED_HOOK_H_
#define CRA_DESKTOP_COVERED_HOOK_H_

#include "ui/gfx/native_ui_types.h"

namespace cra_desktop {

inline void (*g_window_suspended)(gfx::AcceleratedWidget window, bool suspended) = nullptr;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_COVERED_HOOK_H_
