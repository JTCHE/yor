#include "cra_desktop/system_watch.h"

#include <algorithm>
#include <string>
#include <utility>

#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/performance_manager/public/user_tuning/battery_saver_mode_manager.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/browser_window/public/global_browser_collection.h"
#include "components/performance_manager/public/user_tuning/prefs.h"
#include "components/prefs/pref_service.h"
#include "cra_desktop/shell_library.h"
#include "ui/base/idle/idle.h"

namespace cra_desktop {
namespace {

using performance_manager::user_tuning::BatterySaverModeManager;

void Tell(base::DictValue what) {
  ShellLibrary::Get().Send("", base::WriteJson(std::move(what).Set("do", "system")).value_or("{}"));
}

class PowerWatch : public BatterySaverModeManager::Observer {
 public:
  static void Start() {
    static base::NoDestructor<PowerWatch> watch;
    if (!watch->watching_ && BatterySaverModeManager::HasInstance()) {
      watch->watching_ = true;
      BatterySaverModeManager::GetInstance()->AddObserver(watch.get());
    }
    if (watch->watching_) {
      watch->OnBatterySaverActiveChanged(BatterySaverModeManager::GetInstance()->IsBatterySaverActive());
    }
  }

  // BatterySaverModeManager::Observer:
  void OnBatterySaverActiveChanged(bool is_active) override { Tell(base::DictValue().Set("title", "power").Set("on", is_active)); }
  // It is gone from GetInstance by now.
  void OnBatterySaverModeManagerDestroyed() override { watching_ = false; }

 private:
  bool watching_ = false;
};

}  // namespace

bool RunSystemWatch(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  if (verb == "powerSaving") {
    g_browser_process->local_state()->SetInteger(performance_manager::user_tuning::prefs::kBatterySaverModeState,
                                                 std::clamp(run.FindInt("n").value_or(0), 0, 3));
    PowerWatch::Start();
    return true;
  }
  if (verb == "linksInFront") {
    g_links_in_front = run.FindInt("n").value_or(0) != 0;
    return true;
  }
  if (verb == "idle") {
    bool apps = false;
    GlobalBrowserCollection::GetInstance()->ForEach([&apps](BrowserWindowInterface* browser) {
      apps |= browser->GetType() == BrowserWindowInterface::Type::TYPE_APP;
      return !apps;
    });
    Tell(base::DictValue().Set("title", "idle").Set("n", ui::CalculateIdleTime()).Set("on", apps));
    return true;
  }
  return false;
}

}  // namespace cra_desktop
