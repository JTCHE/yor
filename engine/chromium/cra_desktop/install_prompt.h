// Cra's sheet in place of Chrome's extension install dialog (engine/chromium/cra/extension_install_prompt.mm is the Mac's).
#ifndef CRA_DESKTOP_INSTALL_PROMPT_H_
#define CRA_DESKTOP_INSTALL_PROMPT_H_

#include <memory>

#include "base/values.h"
#include "chrome/browser/extensions/extension_install_prompt.h"

class ExtensionInstallPromptShowParams;

namespace cra_desktop {

// g_install_prompt (install_hook.h).
bool TakeInstallPrompt(std::unique_ptr<ExtensionInstallPromptShowParams>& show_params,
                       ExtensionInstallPrompt::DoneCallback& done,
                       std::unique_ptr<extensions::InstallPromptData>& prompt);

// Runs the shell's order when it is its answer to one, "answerInstall". False for any other.
bool RunInstallAnswer(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_INSTALL_PROMPT_H_
