// Cra's hook into chrome/browser/ui/views/extensions/extension_install_dialog_view.cc (hooks/cra_extension_install_hook.h
// is the Mac's), apart from cra_desktop_hooks.h, whose other callers don't know Chrome's install prompt.
#ifndef CRA_DESKTOP_INSTALL_HOOK_H_
#define CRA_DESKTOP_INSTALL_HOOK_H_

#include <memory>

#include "chrome/browser/extensions/extension_install_prompt.h"

class ExtensionInstallPromptShowParams;

namespace cra_desktop {

// Chrome is about to show its install dialog. True: Cra asks instead, took all three and runs `done` once, as the dialog
// would. False leaves them as they were.
inline bool (*g_install_prompt)(std::unique_ptr<ExtensionInstallPromptShowParams>& show_params,
                                ExtensionInstallPrompt::DoneCallback& done,
                                std::unique_ptr<extensions::InstallPromptData>& prompt) = nullptr;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_INSTALL_HOOK_H_
