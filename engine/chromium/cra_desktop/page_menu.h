// Arc's right-click menu on a page: Chrome's with a few changes (bridge.mm's BuildArcMenu on the Mac).
#ifndef CRA_DESKTOP_PAGE_MENU_H_
#define CRA_DESKTOP_PAGE_MENU_H_

namespace content {
class WebContents;
struct ContextMenuParams;
}
namespace ui {
class SimpleMenuModel;
}

namespace cra_desktop {

// g_page_menu_built and g_page_menu_command (cra_desktop_hooks.h).
void BuildPageMenu(content::WebContents* contents, const content::ContextMenuParams& params, ui::SimpleMenuModel* model);
bool RunPageMenu(content::WebContents* contents, const content::ContextMenuParams& params, int command);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_MENU_H_
