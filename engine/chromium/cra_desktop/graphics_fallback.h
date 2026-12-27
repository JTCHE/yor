// Chromium giving up on the GPU while it runs (#2637), as engine/chromium/cra/graphics_fallback.mm says it on the Mac.
#ifndef CRA_DESKTOP_GRAPHICS_FALLBACK_H_
#define CRA_DESKTOP_GRAPHICS_FALLBACK_H_

namespace cra_desktop {

// Tells the shell {"do":"graphicsFellBack"}, once. Never on a computer that starts without a GPU Chromium uses.
void WatchGraphicsFallback();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_GRAPHICS_FALLBACK_H_
