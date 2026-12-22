// The icon picked for Cra (the shell's AppIcon): on its windows, and on Windows on its shortcuts. The launcher of a Linux
// desktop takes it from files the shell writes.
#ifndef CRA_DESKTOP_APP_ICON_H_
#define CRA_DESKTOP_APP_ICON_H_

#include "base/values.h"

namespace views {
class Widget;
}

namespace cra_desktop {

// {"do":"appIcon"}: `text` a PNG's path, `title` an .ico's; both empty for the program's own. False for another order.
bool RunAppIcon(const base::DictValue& run);

// A window that has just been made.
void PutAppIcon(views::Widget* widget);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_APP_ICON_H_
