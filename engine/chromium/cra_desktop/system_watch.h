// The computer, for the shell: Power saving mode with Chromium's own Energy Saver, and how long nobody has touched it.
#ifndef CRA_DESKTOP_SYSTEM_WATCH_H_
#define CRA_DESKTOP_SYSTEM_WATCH_H_

#include "base/values.h"

namespace cra_desktop {

// {"do":"powerSaving"}: `n` a performance_manager::user_tuning::prefs::BatterySaverModeState; the shell then hears whether it
// saves power now, and each change. {"do":"idle"}: the shell hears for how many seconds, and whether an
// installed site's own window is open. {"do":"linksInFront"}: `n` 1, "Open Link in New Tab" goes to the tab. False for another order.
bool RunSystemWatch(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SYSTEM_WATCH_H_
