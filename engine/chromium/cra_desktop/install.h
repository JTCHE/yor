#ifndef CRA_DESKTOP_INSTALL_H_
#define CRA_DESKTOP_INSTALL_H_

namespace cra_desktop {

// From ChromeMain, once the command line is read: sets Cra's hooks (chrome/browser/cra_desktop_hooks.h) in the browser
// process and gives it a profile folder of Cra's own.
void Install();

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_INSTALL_H_
