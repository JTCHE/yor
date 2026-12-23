#include "cra_desktop/protected_video.h"

#include <algorithm>
#include <optional>
#include <string>
#include <vector>

#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/location.h"
#include "base/task/sequenced_task_runner.h"
#include "base/time/time.h"
#include "base/version.h"
#include "build/build_config.h"
#include "chrome/browser/browser_process.h"
#include "chrome/common/media/cdm_registration.h"
#include "components/component_updater/component_updater_service.h"
#include "cra_desktop/shell_library.h"

namespace cra_desktop {
namespace {

// Its key's hash, as widevine_cdm_component_installer.cc has it.
constexpr char kWidevineId[] = "oimompecagnajdejgnnjijobebaeigek";
constexpr base::TimeDelta kLook = base::Seconds(5);
// Over the updater's own half hour between two such requests.
constexpr base::TimeDelta kAskAgain = base::Minutes(31);

// Nothing: not registered yet, which Chrome does a moment after it started.
std::optional<bool> Installed(component_updater::ComponentUpdateService* updater) {
  const std::vector<component_updater::ComponentInfo> all = updater->GetComponents();
  const auto found = std::ranges::find(all, kWidevineId, &component_updater::ComponentInfo::id);
  if (found == all.end()) {
    return std::nullopt;
  }
  return found->version.IsValid() && found->version > base::Version("0.0.0.0");
}

void Look(std::optional<base::TimeTicks> asked) {
  component_updater::ComponentUpdateService* updater = g_browser_process ? g_browser_process->component_updater() : nullptr;
  if (!updater) {
    return;
  }
  const std::optional<bool> installed = Installed(updater);
  if (installed.value_or(false)) {
#if BUILDFLAG(IS_LINUX)
    // Come since the start, now or in an earlier run whose notice went unseen: this one plays nothing protected.
    if (!g_cra_found_cdm) {
      ShellLibrary::Get().Send("", R"({"do":"videosReady"})");
    }
#endif
    return;
  }
  const base::TimeTicks now = base::TimeTicks::Now();
  if (installed && (!asked || now - *asked > kAskAgain)) {
    asked = now;
    updater->MaybeThrottle(kWidevineId, base::DoNothing());
  }
  base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(&Look, asked), kLook);
}

}  // namespace

void FetchWidevine() {
  base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(&Look, std::nullopt), kLook);
}

}  // namespace cra_desktop
