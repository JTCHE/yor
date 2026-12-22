// "Dark websites": which pages Blink draws dark (patches/cra-adaptive-dark-mode.patch).
#ifndef CRA_DESKTOP_DARK_WEBSITES_H_
#define CRA_DESKTOP_DARK_WEBSITES_H_

#include "base/values.h"

namespace cra_desktop {

// The shell's plan, a "darkWebsites" order (DesktopDarkWebsites.json): the pages that are open follow it at once. False: another order.
bool RunDarkWebsites(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_DARK_WEBSITES_H_
