// Cra's hooks into Chrome on Windows and Linux, copied to chrome/browser/ by engine/chromium/apply-desktop.py. Null
// until cra_desktop::Install(), and then Chrome behaves as Chrome.
#ifndef CHROME_BROWSER_CRA_DESKTOP_HOOKS_H_
#define CHROME_BROWSER_CRA_DESKTOP_HOOKS_H_

#include <map>
#include <memory>
#include <optional>
#include <string>
#include <vector>

// The Mac's hooks, for its patches that are taken whole.
#include "chrome/browser/cra_engine_hooks.h"
#include "ui/base/window_open_disposition.h"
#include "url/gurl.h"

class BrowserViewLayout;
class BrowserViewLayoutDelegate;
class BrowserWindowInterface;
class ChromeBrowserMainExtraParts;
struct BrowserViewLayoutViews;
namespace aura {
class Window;
}
namespace base {
class CommandLine;
}
namespace content {
struct ContextMenuParams;
struct GlobalRenderFrameHostId;
struct Referrer;
class NavigationThrottleRegistry;
class WeakDocumentPtr;
class WebContents;
}
namespace gfx {
class Point;
class Rect;
}
namespace input {
struct NativeWebKeyboardEvent;
}
namespace mojo {
template <typename Interface>
class PendingRemote;
}
namespace network::mojom {
class URLLoaderFactory;
}
namespace ui {
class OSExchangeData;
class SimpleMenuModel;
}
namespace url {
class Origin;
}
namespace views {
class View;
}
namespace web_modal {
class WebContentsModalDialogHost;
}

namespace cra_desktop {

// The links the system hands the app, which open in it and not in another program (desktop/windows/registration.py and
// desktop/linux/yor.desktop register the same): yor:, a Boost's or an easel's, which are Cra's on the Mac too, and a page's in a
// named container.
inline bool IsOwnLink(const GURL& url) {
  return url.SchemeIs("yor") || url.SchemeIs("cra-boost") || url.SchemeIs("cra-easel") || url.SchemeIs("ext+container");
}

// Cra's part of the browser process's start, after Chrome's own.
inline std::unique_ptr<ChromeBrowserMainExtraParts> (*g_make_parts)() = nullptr;

// Whether a new window is drawn by Cra, and then its layout.
inline bool (*g_takes_window)(BrowserWindowInterface* browser) = nullptr;
inline std::unique_ptr<BrowserViewLayout> (*g_make_layout)(std::unique_ptr<BrowserViewLayoutDelegate> delegate,
                                                           BrowserWindowInterface* browser,
                                                           BrowserViewLayoutViews views) = nullptr;

// Whether the window's close, minimise and zoom buttons are Cra's. Asked before its layout is made.
inline bool (*g_draws_buttons)(BrowserWindowInterface* browser) = nullptr;

// A key in a page, before the page sees it and (`unhandled`) after it left it. True: Cra ran it.
inline bool (*g_key)(BrowserWindowInterface* browser, const input::NativeWebKeyboardEvent& event, bool unhandled) = nullptr;

// The key g_key just left is one of Cra's own once the page has had it: no extension's shortcut takes it before.
inline bool (*g_key_waits)(BrowserWindowInterface* browser) = nullptr;

// What `point`, in `browser_view`, is of the window's frame (ui/base/hit_test.h): HTCAPTION in the interface's own title bar,
// HTMINBUTTON, HTMAXBUTTON or HTCLOSE on its buttons, HTNOWHERE for the rest.
inline int (*g_hit_test)(views::View* browser_view, const gfx::Point& point) = nullptr;
// How many pixels at the top of a window of Cra's resize it, on its buttons and beside them (Windows). Set with g_draws_buttons.
inline int (*g_top_edge)(bool on_button) = nullptr;

// Whether the window of `frame` lets the desktop show through it (Glass): its frame then paints no ground of its own.
inline bool (*g_clear_frame)(const views::View* frame) = nullptr;

// Where an extension's popup of this window opens: `anchor`'s place, from its top right corner (under the button that was
// pressed) or its top left. Null: Chrome's own button.
inline views::View* (*g_popup_anchor)(BrowserWindowInterface* browser, bool* from_right) = nullptr;

// Where a bubble of Chrome's own opens in `view`'s window when it would be under the app menu's button, which Cra never shows.
// Null: not a window of Cra's.
inline views::View* (*g_bubble_anchor)(const views::View* view) = nullptr;

// Chrome's own split view, asked for from its page menu (`url` beside the page `from`) or its keys (no `url`). True: Cra
// made one of its own.
inline bool (*g_split)(BrowserWindowInterface* browser, content::WebContents* from, const GURL& url) = nullptr;

// Looks at a page's navigations before their requests go out: a clicked link may open in a Peek.
inline void (*g_navigation_throttles)(content::NavigationThrottleRegistry& registry) = nullptr;

// `source`'s page opens `url` elsewhere than in its own tab, `keeps_opener` for a script that holds on to it. True: Cra
// opened it (a Peek, a Little Window, a split), and Chrome drops it. `initiator_origin` and `referrer`: the frame the link is
// in and what its request says it came from, where Chrome still has them.
inline bool (*g_link_open)(content::WebContents* source, const GURL& url, ui::mojom::WindowOpenDisposition disposition, bool user_gesture,
                           bool keeps_opener, const std::optional<url::Origin>& initiator_origin, const content::Referrer& referrer) = nullptr;

// `source`'s page starts the download of `url` itself: an Alt-click does. True: Cra opened it instead.
inline bool (*g_download_opens)(content::WebContents* source, const GURL& url, const std::optional<url::Origin>& initiator_origin) = nullptr;

// Another program opened `url` with the browser, which runs. True: Cra opened it.
inline bool (*g_outside_link)(const GURL& url) = nullptr;

// Cra was started while it runs, by its icon's menu. True: Cra did what the command line says.
inline bool (*g_launch)(const base::CommandLine& line) = nullptr;

// Rows for the menu of Cra's icon in Windows' taskbar, below Chrome's New Window and New Incognito Window: each starts Cra with the
// switch `name`=`value`. Called on the jump list's own thread.
struct JumpItem {
  std::u16string title;
  std::string name;
  std::string value;
};
inline std::vector<JumpItem> (*g_jump_items)() = nullptr;

// "Open Link in New Tab" in a page's menu goes to the tab (Settings > Tabs).
inline bool g_links_in_front = false;

// An address no page can show, on its way to the system's programs: `from_page` for a page's own, `user_gesture` when it was
// clicked. True: it was Cra's.
inline bool (*g_external_link)(const GURL& url, bool from_page, bool user_gesture) = nullptr;

// Two fingers swiped back over a page with nothing behind it; `goes`: all the way. True: Cra closes its tab or its window for it, on a later turn.
inline bool (*g_swipes_back)(content::WebContents* contents, bool goes) = nullptr;

// The ways a document of the origin `document` has to addresses of its own: Library ▸ Media's files, for the interface.
inline void (*g_document_factories)(const std::optional<url::Origin>& document,
                                    std::map<std::string, mojo::PendingRemote<network::mojom::URLLoaderFactory>>* factories) = nullptr;

// A Boost's colours on the page (blink::web_pref::WebPreferences::cra_boost_tint), "" for none.
inline std::string (*g_boost_tint)(content::WebContents* contents) = nullptr;

// A window kept out of sight for the pages of another profile (CraView::Side): the browser of the window they show in, whose
// find bar, dialogs and full screen are theirs. Null for any other window.
inline BrowserWindowInterface* (*g_front)(BrowserWindowInterface* browser) = nullptr;

// Whether `view` is in such a window: it takes no page, which would leave the one in sight for it.
inline bool (*g_out_of_sight)(const views::View* view) = nullptr;

// Where the tab-modal dialogs of a page of Cra's go: over the page itself, in the window it is seen in. Null: Chrome's place.
inline web_modal::WebContentsModalDialogHost* (*g_dialog_host)(content::WebContents* contents) = nullptr;

// The window `window` is seen as: the one that shows its pages, for one kept out of sight; else itself.
inline aura::Window* (*g_window_in_sight)(aura::Window* window) = nullptr;

// Developer tools have loaded, and can be docked beside their page.
inline void (*g_devtools_shown)(content::WebContents* frontend) = nullptr;

// On a Linux desktop that lays windows out itself: its small windows have names of their own, for its rules to know them by
// (CraCore's DesktopTiling).
inline bool g_small_windows_named = false;
inline constexpr char kPictureWindowName[] = "yor-picture";
// A browser window's own, null for the program's.
inline const char* (*g_window_name)(const BrowserWindowInterface* browser) = nullptr;

// Where a new window goes; false: where Chrome puts it.
inline bool (*g_window_place)(const BrowserWindowInterface* browser, gfx::Rect* bounds) = nullptr;

// Whether a new window opens put away: an agent wanted the browser, not the person.
inline bool (*g_starts_away)() = nullptr;

// The window was asked to close, before its pages are.
inline void (*g_window_closing)(BrowserWindowInterface* browser) = nullptr;

// A request no page navigates with, before extensions see it. True: Cra's lists block it. `top_frame`: the page's, for a
// frame's navigation, else null.
inline bool (*g_block_request)(const GURL& url, const content::GlobalRenderFrameHostId& frame, const url::Origin* top_frame) = nullptr;

// Whether an extension's network rules leave a request alone: Cra's own do on a site its ad blocking is off for. `frame`: the
// one that asks, or a new frame's parent. `initiator`: null for a frame's navigation.
inline bool (*g_rules_let)(const std::string& extension, const content::GlobalRenderFrameHostId& frame, const url::Origin* initiator) = nullptr;

// The page the shell closes, or has asked already: its "Leave site?" is answered "Leave" without a word.
inline bool (*g_closing_without_asking)(content::WebContents* contents) = nullptr;

// The last window closes while files download. True: Cra asks, and the window stays.
inline bool (*g_asks_about_downloads)(BrowserWindowInterface* browser) = nullptr;

// The link under the pointer in a page, "" for none. True: Cra shows it, and Chrome's bubble stays away.
inline bool (*g_target_url)(content::WebContents* source, const GURL& url) = nullptr;

// A page wants another program, whose name is `program`. True: Cra asks.
inline bool (*g_open_app)(content::WebContents* contents, const GURL& url, const std::optional<url::Origin>& origin,
                          content::WeakDocumentPtr document, const std::u16string& program) = nullptr;

// A page was zoomed, by a shortcut or by Ctrl and the wheel.
inline void (*g_zoomed)(content::WebContents* contents) = nullptr;

// Whether the window is Cra's: Chrome's zoom bubble stays away.
inline bool (*g_is_cra)(const BrowserWindowInterface* browser) = nullptr;

// A page's own column of the window, which it takes for its window. False: it has all of it.
inline bool (*g_page_window)(aura::Window* page, gfx::Rect* bounds) = nullptr;

// Whether a page is on screen in a window of Cra's: its confirm() and prompt() are asked, also beside the pane with the keys.
inline bool (*g_page_in_sight)(content::WebContents* contents) = nullptr;

// Whether a page is one of Cra's: what it asks as it loads is asked in Cra's card, not behind an icon of Chrome's address bar.
inline bool (*g_is_page)(content::WebContents* contents) = nullptr;

// Cra on a data folder of its own (a test's): it never makes itself the computer's program for a kind of link.
inline bool g_test_copy = false;

// Chrome's notice for the page that took the screen, the pointer or the keyboard (`type`: its ExclusiveAccessBubbleType; null
// and 0: none has them now). `full`: the window was full screen before. True: Cra says it, and Chrome's bubble stays away.
inline bool (*g_exclusive_access)(content::WebContents* contents, int type, bool force, bool full) = nullptr;

// Chrome is about to show its password bubble for a page. True: Cra asks "Save password?" in its own sheet. And the bubble
// goes, of one page or (null) whichever has it.
inline bool (*g_password_prompt)(content::WebContents* contents, bool user_action) = nullptr;
inline void (*g_password_prompt_closes)(content::WebContents* contents) = nullptr;

// A page's right-click menu, once Chrome has made it; and its commands. True: the command was Cra's.
inline constexpr int kMenuOpenLinkSplitView = 56701;
inline constexpr int kMenuOpenLinkLittleWindow = 56702;
inline constexpr int kMenuCaptureImage = 56703;
inline constexpr int kMenuTranslatePage = 56704;
inline constexpr int kMenuTranslateSelection = 56705;
// Whether it comes up at all: not for an agent's click.
inline bool (*g_menu_comes_up)(content::WebContents* contents) = nullptr;
inline void (*g_page_menu_built)(content::WebContents* contents, const content::ContextMenuParams& params, ui::SimpleMenuModel* model) = nullptr;
inline bool (*g_page_menu_command)(content::WebContents* contents, const content::ContextMenuParams& params, int command) = nullptr;

// Something is dragged over a page: a row of another of Yor's windows, or a link, is the interface's to take. Null: no longer.
inline void (*g_page_dragged_over)(content::WebContents* page, const ui::OSExchangeData* data) = nullptr;

}  // namespace cra_desktop

#endif  // CHROME_BROWSER_CRA_DESKTOP_HOOKS_H_
