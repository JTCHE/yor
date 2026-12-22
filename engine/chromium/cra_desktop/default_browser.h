#ifndef CRA_DESKTOP_DEFAULT_BROWSER_H_
#define CRA_DESKTOP_DEFAULT_BROWSER_H_

#include "base/values.h"

namespace cra_desktop {

// Runs the shell's order when it is "defaultBrowser": says whether Cra opens other programs' links, once it has made it so
// with "n": 1. False for any other.
bool RunDefaultBrowser(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_DEFAULT_BROWSER_H_
