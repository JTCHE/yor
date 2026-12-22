#ifndef UI_OZONE_PLATFORM_WAYLAND_HOST_CRA_WAYLAND_BACKDROP_H_
#define UI_OZONE_PLATFORM_WAYLAND_HOST_CRA_WAYLAND_BACKDROP_H_

#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "base/memory/raw_ptr.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/native_ui_types.h"
#include "ui/ozone/platform/wayland/common/wayland_object.h"
#include "ui/ozone/platform/wayland/host/wayland_window_observer.h"

DECLARE_WAYLAND_OBJECT_TRAITS(ext_background_effect_manager_v1)
DECLARE_WAYLAND_OBJECT_TRAITS(ext_background_effect_surface_v1)
DECLARE_WAYLAND_OBJECT_TRAITS(org_kde_kwin_blur)
DECLARE_WAYLAND_OBJECT_TRAITS(org_kde_kwin_blur_manager)

namespace ui {

class WaylandConnection;
class WaylandWindow;

// Blurs what is behind Cra's windows: ext-background-effect-v1 where the compositor has it, else KWin's own protocol.
class CraWaylandBackdrop : public wl::GlobalObjectRegistrar<CraWaylandBackdrop>, public WaylandWindowObserver {
 public:
  static constexpr char kExtName[] = "ext_background_effect_manager_v1";
  static constexpr char kKwinName[] = "org_kde_kwin_blur_manager";

  static void Instantiate(WaylandConnection* connection, wl_registry* registry, uint32_t name, const std::string& interface, uint32_t version);

  explicit CraWaylandBackdrop(WaylandConnection* connection);
  CraWaylandBackdrop(const CraWaylandBackdrop&) = delete;
  CraWaylandBackdrop& operator=(const CraWaylandBackdrop&) = delete;
  ~CraWaylandBackdrop() override;

  // The compositor took a global back.
  void OnGlobalRemoved(uint32_t name);

  // WaylandWindowObserver:
  void OnWindowRemoved(WaylandWindow* window) override;

 private:
  struct Blur {
    std::vector<gfx::Rect> region;
    wl::Object<ext_background_effect_surface_v1> ext;
    wl::Object<org_kde_kwin_blur> kwin;
  };

  static void OnCapabilities(void* data, ext_background_effect_manager_v1* manager, uint32_t flags);

  bool CanBlur() const { return (ext_ && ext_blurs_) || kwin_; }
  void Set(gfx::AcceleratedWidget widget, const std::vector<gfx::Rect>& region);
  void Apply(gfx::AcceleratedWidget widget, Blur& blur);
  // One of the two came, went or changed its mind.
  void Changed(bool could);

  const raw_ptr<WaylandConnection> connection_;
  wl::Object<ext_background_effect_manager_v1> ext_;
  wl::Object<org_kde_kwin_blur_manager> kwin_;
  bool watching_ = false;
  uint32_t ext_name_ = 0;
  uint32_t kwin_name_ = 0;
  bool ext_blurs_ = false;
  std::map<gfx::AcceleratedWidget, Blur> blurs_;
};

}  // namespace ui

#endif  // UI_OZONE_PLATFORM_WAYLAND_HOST_CRA_WAYLAND_BACKDROP_H_
