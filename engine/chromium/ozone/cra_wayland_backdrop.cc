#include "ui/ozone/platform/wayland/host/cra_wayland_backdrop.h"

#include <blur-client-protocol.h>
#include <ext-background-effect-v1-client-protocol.h>

#include <memory>

#include "ui/gfx/geometry/rect_conversions.h"
#include "ui/ozone/platform/wayland/host/wayland_connection.h"
#include "ui/ozone/platform/wayland/host/wayland_surface.h"
#include "ui/ozone/platform/wayland/host/wayland_window.h"
#include "ui/ozone/platform/wayland/host/wayland_window_manager.h"
#include "ui/ozone/public/cra_backdrop.h"

namespace wl {

#define CRA_WAYLAND_OBJECT_TRAITS(TYPE, DELETER)                                  \
  const wl_interface* ObjectTraits<struct TYPE>::interface = &TYPE##_interface; \
  void (*ObjectTraits<struct TYPE>::deleter)(struct TYPE*) = &DELETER;

CRA_WAYLAND_OBJECT_TRAITS(ext_background_effect_manager_v1, ext_background_effect_manager_v1_destroy)
CRA_WAYLAND_OBJECT_TRAITS(ext_background_effect_surface_v1, ext_background_effect_surface_v1_destroy)
// Its `release` tells KWin; its `destroy` only frees the proxy.
CRA_WAYLAND_OBJECT_TRAITS(org_kde_kwin_blur, org_kde_kwin_blur_release)
CRA_WAYLAND_OBJECT_TRAITS(org_kde_kwin_blur_manager, org_kde_kwin_blur_manager_destroy)

#undef CRA_WAYLAND_OBJECT_TRAITS

}  // namespace wl

namespace ui {
namespace {

// The process has one connection.
CraWaylandBackdrop* g_backdrop = nullptr;

}  // namespace

// static
void CraWaylandBackdrop::Instantiate(WaylandConnection* connection,
                                     wl_registry* registry,
                                     uint32_t name,
                                     const std::string& interface,
                                     uint32_t version) {
  if (!wl::CanBind(interface, version, 1, 1)) {
    return;
  }
  if (!connection->cra_backdrop_) {
    connection->cra_backdrop_ = std::make_unique<CraWaylandBackdrop>(connection);
  }
  CraWaylandBackdrop& self = *connection->cra_backdrop_;
  const bool could = self.CanBlur();
  if (interface == kExtName && !self.ext_) {
    self.ext_ = wl::Bind<ext_background_effect_manager_v1>(registry, name, 1);
    self.ext_name_ = name;
    if (self.ext_) {
      static constexpr ext_background_effect_manager_v1_listener kListener = {.capabilities = &OnCapabilities};
      ext_background_effect_manager_v1_add_listener(self.ext_.get(), &kListener, &self);
    }
  } else if (interface == kKwinName && !self.kwin_) {
    self.kwin_ = wl::Bind<org_kde_kwin_blur_manager>(registry, name, 1);
    self.kwin_name_ = name;
  }
  self.Changed(could);
}

CraWaylandBackdrop::CraWaylandBackdrop(WaylandConnection* connection) : connection_(connection) {
  g_backdrop = this;
  g_cra_can_blur = [] { return g_backdrop && g_backdrop->CanBlur(); };
  g_cra_blur = [](gfx::AcceleratedWidget widget, const std::vector<gfx::Rect>& region) {
    if (g_backdrop) {
      g_backdrop->Set(widget, region);
    }
  };
}

CraWaylandBackdrop::~CraWaylandBackdrop() {
  g_backdrop = nullptr;
  if (watching_) {
    connection_->window_manager()->RemoveObserver(this);
  }
}

void CraWaylandBackdrop::OnGlobalRemoved(uint32_t name) {
  const bool could = CanBlur();
  if (ext_ && name == ext_name_) {
    for (auto& [widget, blur] : blurs_) {
      blur.ext.reset();
    }
    ext_.reset();
    ext_blurs_ = false;
  } else if (kwin_ && name == kwin_name_) {
    for (auto& [widget, blur] : blurs_) {
      blur.kwin.reset();
    }
    kwin_.reset();
  } else {
    return;
  }
  Changed(could);
}

void CraWaylandBackdrop::OnWindowRemoved(WaylandWindow* window) {
  blurs_.erase(window->GetWidget());
}

// static
void CraWaylandBackdrop::OnCapabilities(void* data, ext_background_effect_manager_v1* manager, uint32_t flags) {
  auto* self = static_cast<CraWaylandBackdrop*>(data);
  const bool could = self->CanBlur();
  self->ext_blurs_ = flags & EXT_BACKGROUND_EFFECT_MANAGER_V1_CAPABILITY_BLUR;
  self->Changed(could);
}

void CraWaylandBackdrop::Changed(bool could) {
  for (auto& [widget, blur] : blurs_) {
    Apply(widget, blur);
  }
  if (could != CanBlur() && g_cra_blur_changed) {
    g_cra_blur_changed();
  }
}

void CraWaylandBackdrop::Set(gfx::AcceleratedWidget widget, const std::vector<gfx::Rect>& region) {
  if (!watching_) {
    watching_ = true;
    connection_->window_manager()->AddObserver(this);
  }
  const auto found = blurs_.find(widget);
  if (region.empty() && found == blurs_.end()) {
    return;
  }
  Blur& blur = blurs_[widget];
  blur.region = region;
  Apply(widget, blur);
  if (region.empty()) {
    blurs_.erase(widget);
  }
}

void CraWaylandBackdrop::Apply(gfx::AcceleratedWidget widget, Blur& blur) {
  WaylandWindow* window = connection_->window_manager()->GetWindow(widget);
  if (!window || !window->root_surface()) {
    return;
  }
  wl_surface* surface = window->root_surface()->surface();
  wl::Object<wl_region> region(wl_compositor_create_region(connection_->compositor()));
  for (const gfx::Rect& each : blur.region) {
    const gfx::Rect at = gfx::ScaleToEnclosedRect(each, 1.f / window->applied_state().window_scale);
    wl_region_add(region.get(), at.x(), at.y(), at.width(), at.height());
  }
  if (ext_ && ext_blurs_) {
    if (blur.kwin) {
      blur.kwin.reset();
      org_kde_kwin_blur_manager_unset(kwin_.get(), surface);
    }
    if (!blur.ext) {
      blur.ext.reset(ext_background_effect_manager_v1_get_background_effect(ext_.get(), surface));
    }
    ext_background_effect_surface_v1_set_blur_region(blur.ext.get(), blur.region.empty() ? nullptr : region.get());
  } else if (kwin_ && blur.region.empty()) {
    blur.kwin.reset();
    org_kde_kwin_blur_manager_unset(kwin_.get(), surface);
  } else if (kwin_) {
    if (!blur.kwin) {
      blur.kwin.reset(org_kde_kwin_blur_manager_create(kwin_.get(), surface));
    }
    org_kde_kwin_blur_set_region(blur.kwin.get(), region.get());
    org_kde_kwin_blur_commit(blur.kwin.get());
  }
  // Both wait for the surface's next commit, and the window may have no frame to draw.
  window->root_surface()->Commit();
}

}  // namespace ui
