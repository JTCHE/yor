// What Cra's sheets ask in place of Chrome's dialogs: a page's alert(), confirm() and prompt(), and "Save password?" (the
// Mac's engine/chromium/cra/page_dialog.mm and password_prompt.mm). DesktopPageAsk in CraCore says what they say.
#ifndef CRA_DESKTOP_PAGE_ASKS_H_
#define CRA_DESKTOP_PAGE_ASKS_H_

#include "base/values.h"

namespace cra_desktop {

// Sets the hooks (cra_desktop_hooks.h).
void InstallPageAsks();

// Runs the shell's order when it is its answer to one, "answerPage" or "answerPassword". False for any other.
bool RunPageAnswer(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_ASKS_H_
