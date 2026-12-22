// Cra's permission prompt: Chrome's permission request manager makes one for a page of Cra's instead of its bubble, and
// the interface asks (engine/chromium/cra/permission_prompt.mm is the Mac's).
#ifndef CRA_DESKTOP_PERMISSION_PROMPT_H_
#define CRA_DESKTOP_PERMISSION_PROMPT_H_

#include <memory>
#include <string>

#include "components/permissions/permission_prompt.h"

namespace cra_desktop {

// Asks the shell for `tab`'s page.
std::unique_ptr<permissions::PermissionPrompt> MakePermissionPrompt(permissions::PermissionPrompt::Delegate* delegate,
                                                                    const std::string& tab);

// The shell's answer to request `n`; nothing when Chrome dropped it meanwhile.
void AnswerPermission(int n, bool allow);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PERMISSION_PROMPT_H_
