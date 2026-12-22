// Where Chrome's javascript_tab_modal_dialog_view_views.cc hands a page's alert(), confirm() or prompt() to Cra. Set by install.cc.
#ifndef CRA_DESKTOP_PAGE_ASK_HOOK_H_
#define CRA_DESKTOP_PAGE_ASK_HOOK_H_

#include <string>

#include "base/memory/weak_ptr.h"
#include "content/public/browser/javascript_dialog_manager.h"

namespace javascript_dialogs {
class TabModalDialogView;
}

namespace cra_desktop {

// Cra's sheet over the page, which takes `reply`. Null, and `reply` is still there: Chrome shows its own dialog.
inline base::WeakPtr<javascript_dialogs::TabModalDialogView> (*g_page_dialog)(content::WebContents* contents,
                                                                             const std::u16string& title,
                                                                             content::JavaScriptDialogType type,
                                                                             const std::u16string& message,
                                                                             const std::u16string& prompt,
                                                                             content::JavaScriptDialogManager::DialogClosedCallback& reply) = nullptr;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_ASK_HOOK_H_
