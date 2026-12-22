// The taskbar and the dock: how many files download and how far they are on Cra's icon, what its menu offers, and what another
// start of Cra asks the one that runs for (desktop/linux/yor.desktop, the jump list).
#ifndef CRA_DESKTOP_TASKBAR_H_
#define CRA_DESKTOP_TASKBAR_H_

#include "base/values.h"

namespace base {
class CommandLine;
}

namespace cra_desktop {

// Sets the hooks of the jump list and of a second start.
void InstallTaskbar();

// The shell's orders. `downloads`: `n` files download, `text` of it is done (0 to 1), `title` says so aloud. `jumpList`: `text`
// is a list of {title, name, value}, each a row that starts Cra with the switch --name=value. False: not one of these.
bool RunTaskbar(const base::DictValue& run);

// --new-little-window and --space=<id>, of this start or of another that hands its command line over. True: the shell did it; false:
// nothing of the sort, or no window yet, and the shell does it in the next one.
bool Launch(const base::CommandLine& line);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_TASKBAR_H_
