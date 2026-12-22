// Whether a window is out of sight: covered by others, minimized or on another desktop, as far as Windows, X11 or the Wayland
// desktop says (the Mac's WindowCoverage reads the window server's own list).
#ifndef CRA_DESKTOP_COVERED_H_
#define CRA_DESKTOP_COVERED_H_

#include "base/functional/callback.h"
#include "base/memory/raw_ptr.h"
#include "base/scoped_observation.h"
#include "base/timer/timer.h"
#include "ui/aura/window.h"
#include "ui/aura/window_observer.h"

namespace cra_desktop {

class Covered : public aura::WindowObserver {
 public:
  // `told` hears each change once it has lasted a moment.
  Covered(aura::Window* window, base::RepeatingCallback<void(bool)> told);
  Covered(const Covered&) = delete;
  Covered& operator=(const Covered&) = delete;
  ~Covered() override;

  // aura::WindowObserver:
  void OnWindowOcclusionChanged(aura::Window* window) override;
  void OnWindowVisibilityChanged(aura::Window* window, bool visible) override;
  void OnWindowDestroying(aura::Window* window) override;

  void Suspended(bool suspended);
  aura::Window* window() { return window_; }

 private:
  void Look();
  void Settle();

  raw_ptr<aura::Window> window_;
  const base::RepeatingCallback<void(bool)> told_;
  bool suspended_ = false;
  bool covered_ = false;
  base::OneShotTimer lasts_;
  base::ScopedObservation<aura::Window, aura::WindowObserver> watched_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_COVERED_H_
