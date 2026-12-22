// Cra's hook into chrome/browser/ui/views/permissions/permission_prompt_factory.cc, apart from cra_desktop_hooks.h, whose
// other callers don't know components/permissions.
#ifndef CRA_DESKTOP_PERMISSION_HOOK_H_
#define CRA_DESKTOP_PERMISSION_HOOK_H_

#include <memory>

#include "components/permissions/permission_prompt.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// The prompt for a request of a page of Cra's; null for another page, whose prompt is Chrome's.
inline std::unique_ptr<permissions::PermissionPrompt> (*g_permission_prompt)(
    content::WebContents* contents, permissions::PermissionPrompt::Delegate* delegate) = nullptr;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PERMISSION_HOOK_H_
