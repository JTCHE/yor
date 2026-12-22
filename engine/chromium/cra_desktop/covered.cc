#include "cra_desktop/covered.h"

#include <set>
#include <utility>

#include "base/no_destructor.h"
#include "base/time/time.h"
#include "cra_desktop/covered_hook.h"
#include "ui/aura/window_tree_host.h"
#include "ui/base/idle/idle.h"

namespace cra_desktop {
namespace {

// The way from one window to another passes over them all.
constexpr base::TimeDelta kLasts = base::Milliseconds(300);

std::set<Covered*>& All() {
  static base::NoDestructor<std::set<Covered*>> all;
  return *all;
}

}  // namespace

Covered::Covered(aura::Window* window, base::RepeatingCallback<void(bool)> told) : window_(window), told_(std::move(told)) {
  All().insert(this);
  g_window_suspended = [](gfx::AcceleratedWidget which, bool suspended) {
    for (Covered* each : All()) {
      if (each->window() && each->window()->GetHost() && each->window()->GetHost()->GetAcceleratedWidget() == which) {
        each->Suspended(suspended);
      }
    }
  };
  watched_.Observe(window);
  window->TrackOcclusionState();
}

Covered::~Covered() {
  All().erase(this);
}

void Covered::OnWindowOcclusionChanged(aura::Window* window) {
  if (window == window_) {
    Look();
  }
}

void Covered::OnWindowVisibilityChanged(aura::Window* window, bool visible) {
  Look();
}

void Covered::OnWindowDestroying(aura::Window* window) {
  lasts_.Stop();
  watched_.Reset();
  window_ = nullptr;
}

void Covered::Suspended(bool suspended) {
  suspended_ = suspended;
  Look();
}

void Covered::Look() {
  lasts_.Start(FROM_HERE, kLasts, this, &Covered::Settle);
}

void Covered::Settle() {
  if (!window_) {
    return;
  }
  const aura::Window::OcclusionState seen = window_->GetOcclusionState();
  const bool covered = suspended_ || seen == aura::Window::OcclusionState::OCCLUDED || seen == aura::Window::OcclusionState::HIDDEN;
  // A locked screen is no other place to watch it from; it is looked at again as the window shows.
  if (covered == covered_ || (covered && ui::CheckIdleStateIsLocked())) {
    return;
  }
  covered_ = covered;
  told_.Run(covered);
}

}  // namespace cra_desktop
