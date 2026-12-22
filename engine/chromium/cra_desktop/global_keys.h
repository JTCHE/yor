// New Little Window's shortcut in every application (GlobalHotkey.swift on the Mac), with Chromium's own listener: Windows'
// RegisterHotKey, X11's grab, or on Wayland the desktop's GlobalShortcuts portal.
#ifndef CRA_DESKTOP_GLOBAL_KEYS_H_
#define CRA_DESKTOP_GLOBAL_KEYS_H_

#include "base/values.h"

namespace cra_desktop {

// {"do":"globalKey"}: `n` the keys (DesktopGlobalKey.Key.number), none to give them back; `title` what they do, for the
// desktop's own list. The shell hears how it went (DesktopGlobalKey.Answer). False for another order.
bool RunGlobalKey(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_GLOBAL_KEYS_H_
