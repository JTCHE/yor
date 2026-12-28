// Cra's window: the interface over all of Chrome's BrowserView, and the shown page where the interface leaves it room.
// The shell says which tabs there are; the window's TabStripModel only holds the pages that are loaded.
#ifndef CRA_DESKTOP_CRA_VIEW_H_
#define CRA_DESKTOP_CRA_VIEW_H_

#include <map>
#include <memory>
#include <optional>
#include <set>
#include <string>
#include <vector>

#include "base/callback_list.h"
#include "base/functional/callback.h"
#include "base/functional/function_ref.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/ref_counted_memory.h"
#include "base/memory/scoped_refptr.h"
#include "base/memory/weak_ptr.h"
#include "base/scoped_observation.h"
#include "base/timer/timer.h"
#include "base/values.h"
#include "chrome/browser/media/webrtc/media_stream_capture_indicator.h"
#include "chrome/browser/ui/tabs/tab_strip_model_observer.h"
#include "cra_desktop/covered.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/downloads.h"
#include "cra_desktop/extensions.h"
#include "cra_desktop/glass.h"
#include "cra_desktop/growth.h"
#include "cra_desktop/panes.h"
#include "cra_desktop/side_panel.h"
#include "cra_desktop/search_engines.h"
#include "cra_desktop/wheels.h"
#include "cra_desktop/window_buttons.h"
#include "third_party/blink/public/common/page/drag_operation.h"
#include "ui/base/metadata/metadata_header_macros.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/rounded_corners_f.h"
#include "ui/gfx/geometry/vector2d_f.h"
#include "ui/views/controls/webview/webview.h"
#include "ui/views/view_tracker.h"
#include "ui/views/widget/widget.h"
#include "ui/views/widget/widget_observer.h"

class BrowserWindowInterface;
class Profile;
namespace tabs {
class TabModel;
}
namespace content {
struct DropData;
}
namespace input {
struct NativeWebKeyboardEvent;
}

namespace cra_desktop {

class CraView : public views::WebView,
                public TabStripModelObserver,
                public views::WidgetObserver,
                public MediaStreamCaptureIndicator::Observer {
  METADATA_HEADER(CraView, views::WebView)

 public:
  explicit CraView(BrowserWindowInterface* browser);
  ~CraView() override;

  static CraView* ForBrowser(const BrowserWindowInterface* browser);
  // The window whose pages are `browser`'s: its own, or one of its sides'.
  static CraView* ShowingFor(const BrowserWindowInterface* browser);
  static bool MakingSide();
  static bool IsOutOfSight(const views::View* view);
  // The Cra window that is `view`'s, or that shows the pages of its window, kept out of sight. Null for none.
  static CraView* ShowingFor(const views::View* view);
  static CraView* FromInterface(content::WebContents* contents);
  // The interface of a window, whichever; null without one.
  static content::WebContents* AnyInterface();
  // Whether a window of `profile` can stand beside those there are.
  static bool TakesProfile(Profile* profile);
  // The id of a window of `profile`, "" for none.
  static std::string AnyOf(Profile* profile);
  // The shell's tab whose page this is, in any window; "" for none.
  // Every window's pages.
  static std::vector<content::WebContents*> OpenPages();
  static std::string TabAnywhere(content::WebContents* contents);
  // Whether the shell closes the page, or has asked it.
  static bool ClosesUnasked(content::WebContents* contents);
  // A page's own column of a window of Cra's, from the window's top (patches/cra-page-window-bounds.patch).
  static bool PageWindow(aura::Window* page, gfx::Rect* bounds);
  // The window whose shell tab `contents`' page is, or null.
  static CraView* Showing(content::WebContents* contents);
  // Selects the tab of a page of this window's, asked for by an extension or by the page.
  void Reveal(content::WebContents* contents);
  // The window that has `contents`'s page, or "".
  static std::string WindowOf(content::WebContents* contents);
  // Tells its window where the pointer is as `contents`' page starts a download.
  static void TellDownloadStarted(content::WebContents* contents);

  // From the shell: something to do in `window`, then every window's new state.
  static void OnShellOrder(const std::string& window, const std::string& json);
  static void OnShellStates();

  // The tab's page as it was last seen, a JPEG for the tab switcher; null when there is none.
  static scoped_refptr<base::RefCountedMemory> Picture(const std::string& id);
  // What a window last showed of a page another has now, by "<window>/<tab>".
  static scoped_refptr<base::RefCountedMemory> Away(const std::string& id);

  // Every window of Cra's.
  static void EachWidget(base::FunctionRef<void(views::Widget*)> run);

  // One of the windows a person can see now, or none.
  static aura::Window* SeenWindow();

  // For an agent (agents.h): a tab's page, a page a window gives back, and a window, in sight if there is one.
  static content::WebContents* PageAnywhere(const std::string& id);
  static std::unique_ptr<content::WebContents> GiveBack(const std::string& id);
  static aura::Window* AnyWindow();

  // A closing Peek's page, for the interface to move.
  static scoped_refptr<base::RefCountedMemory> PeekPicture(const std::string& id);
  // Whether the shell opens the page's link to `url` itself, in a Peek or elsewhere. `how` Chrome would: "link" in its own
  // tab, "newTab", "window" (Shift), "behind", "split" or "download"; `keeps_opener` for a script that holds on to it.
  static bool OpensPeek(content::WebContents* source, const GURL& url, const std::string& how, bool keeps_opener = false);
  // Whether the block lists stop the tab or window `source`'s page opens for `url`.
  static bool StopsPopup(content::WebContents* source, const GURL& url);
  // Whether the shell opens a page another program asked for.
  static bool OpensOutside(const GURL& url, bool from_page = false);

  BrowserWindowInterface* browser() { return browser_; }
  bool ShowsPagesOf(const BrowserWindowInterface* browser) { return ShownBrowser() == browser; }
  // The shell's id for it, and where it opens (empty: anywhere).
  const std::string& window() const { return window_; }
  const gfx::Rect& first_frame() const { return first_frame_; }
  // A Little Window: its page fills it, square as the window's corners are.
  bool little() const { return little_; }
  bool fixed() const { return fixed_; }
  // The least the window can be.
  const gfx::Size& minimum() const { return minimum_; }
  // The window has the whole screen, and no page of it took it for itself.
  bool WindowFillsScreen() const;

  // The window is about to close: its pages go on in another that lists their tabs.
  void HandOver();

  // Where the panes go, in this view; nothing until the interface has said.
  const std::optional<gfx::Rect>& page_bounds() const { return page_bounds_; }

  Panes& panes() { return panes_; }
  // The parts of the interface that are glass over the page.
  const PageBlurs& page_blurs() const { return page_blurs_; }
  // The interface lets the desktop through: nothing else of the window's frame is drawn.
  bool SeesThrough() const { return glass_ && glass_->on(); }
  // Chrome's own view of the active page.
  void PagesGoIn(views::WebView* view);
  // The tab whose page is the window's active one, and whether that is no page at all.
  std::string ActiveTab();
  bool ShowsBlank() const;
  // The page shown is another profile's, in a pane.
  bool ShowsSide() const { return side_page_ != nullptr; }
  // An extension's side panel beside the page.
  SidePanels& side_panels() { return side_panels_; }
  // The name of a profile's folder, by which the shell knows it.
  static std::string ProfileFolder(Profile* profile);
  // The window that holds the pages of the profile in `folder`, null while there is none.
  BrowserWindowInterface* BrowserOf(const std::string& folder);
  // An extension's button as the interface last had it, "" for none.
  std::string ExtensionIcon(const std::string& id);
  // Whether a page that opens may take the keys: the window has them, and nothing of the interface's is open.
  bool GivesKeys();
  void FocusPage();
  // Chrome's split view, as Cra's: `url` beside the page `from`, or an empty pane beside the one shown.
  void Split(content::WebContents* from, const GURL& url);

  // How an extension's popup and side panel are drawn (DesktopExtensionLook).
  struct ExtensionLook {
    bool popover = false;
    bool header_above = false;
    gfx::Vector2d offset;
  };
  // Of the popup PopupAnchor was asked for last.
  const ExtensionLook& popup_look() const { return popup_look_; }

  // The Peek over the page, "" for none, and its page's place in its card.
  const std::string& peek() const { return peek_; }
  const std::optional<gfx::Rect>& peek_bounds() const { return peek_bounds_; }
  gfx::RoundedCornersF peek_corners() const;
  // Scales the pages behind a Peek, and hides its own until its card has landed, once they are laid out.
  void PutPagesSoon();

  // Runs one of the interface's `craEngine` functions with a JSON argument.
  using Interface = base::RepeatingCallback<void(const std::string& function, const std::string& json)>;
  void SetInterface(Interface interface);
  void OnInterfaceMessage(const std::string& json);
  // What is dragged over a page of its, for the interface to take it (drag_picture.h).
  void TellDrag(const std::string& what);

  // What part of the window's frame `point`, in this view, is.
  FramePart PartAt(const gfx::Point& point) const;

  // The shell's tab whose page this is, "" for none.
  std::string TabOf(content::WebContents* contents);

  // Where an extension's popup opens.
  views::View* PopupAnchor(bool* from_right);
  // For Chrome's own bubbles, which open under its app menu's button: the page's top right corner.
  views::View* BubbleAnchor();

  bool OnKey(const input::NativeWebKeyboardEvent& event, bool unhandled);
  // The key it just didn't take is Cra's once the page has left it.
  bool key_waits() const { return key_waits_; }

  // content::WebContentsObserver, of the interface:
  void OnFocusChangedInPage(const content::FocusedNodeDetails& details) override;
  void PrimaryMainFrameRenderProcessGone(base::TerminationStatus status) override;

  // views::View:
  void AddedToWidget() override;
  bool CanDragEnter(content::WebContents* source, const content::DropData& data, blink::DragOperationsMask operations_allowed) override;
  void RemovedFromWidget() override;

  // views::WidgetObserver:
  void OnWidgetActivationChanged(views::Widget* widget, bool active) override;
  void OnWidgetBoundsChanged(views::Widget* widget, const gfx::Rect& bounds) override;
  void OnWidgetDestroying(views::Widget* widget) override;

  // MediaStreamCaptureIndicator::Observer:
  void OnIsCapturingVideoChanged(content::WebContents* contents, bool capturing) override;
  void OnIsCapturingAudioChanged(content::WebContents* contents, bool capturing) override;

  // TabStripModelObserver:
  void OnTabStripModelChanged(TabStripModel* model,
                              const TabStripModelChange& change,
                              const TabStripSelectionChange& selection) override;
  void WillCloseAllTabs(TabStripModel* model) override;
  void CloseAllTabsStopped(TabStripModel* model, CloseAllStoppedReason reason) override;
  void OnTabStripModelDestroyed(TabStripModel* model) override;

 private:
  class Page;
  class Presses;
  class Keyboard;
  // Another profile's pages in this window: the strip of a Chrome window of that profile which is never shown. Its pages
  // are drawn in this window's panes, and its active one is the last of them shown.
  struct Side {
    Side(BrowserWindowInterface* browser);
    ~Side();
    raw_ptr<BrowserWindowInterface> browser;
    raw_ptr<TabStripModel> model;
    raw_ptr<content::WebContents> blank = nullptr;
    std::shared_ptr<Downloads> downloads;
    Extensions extensions;
  };
  // The side of the profile in `folder`; null while it loads, and then the tabs are shown again.
  Side* SideFor(const std::string& folder);
  void LoadProfile(const std::string& folder);
  // Of the profile in `folder`, once it has loaded.
  void NewIncognitoWindow(const std::string& folder);
  // The strip that has the page, null for none.
  TabStripModel* StripOf(content::WebContents* contents);
  // Puts every window's pages in the order of `ranks`, by tab, as extensions see them (tab_order.h).
  static void OrderPages(const std::map<std::string, int>& ranks);
  bool IsBlank(content::WebContents* contents) const;
  // Whether pages of the profile in `folder` are this window's own.
  bool IsOwn(const std::string& folder) const;
  void CloseSides();
  // Their find bars hang from this window.
  void DropFindBars();
  // The page the window shows, and the browser it is in.
  content::WebContents* Shown() const;
  // The page, or Cra's interface, with the keys in a text field of it.
  content::WebContents* TypedIn();
  // Tells the shell the clipboard's text. `pressed`: by Paste and Go's own keys.
  void ReadClipboard(bool pressed);
  // Full screen as a window, not for a page.
  bool FillsScreen() const;
  // Whether a page has the whole window.
  bool PageFillsScreen() const;
  BrowserWindowInterface* ShownBrowser();
  // Of the profile of the page shown.
  Extensions& ShownExtensions();

  // The window, if any, that has the page of the tab `id`.
  static CraView* Holding(const std::string& id);
  bool Send(const std::string& json);
  std::optional<base::DictValue> ShellState() const;
  void TellInterface();
  // Whether the window is the active one and fills the screen, and which of its buttons is under the pointer or held.
  void TellWindow();
  // With no tab, the keyboard is the interface's: the blank page is out of sight.
  void TakeKeysOfBlank();
  // A button goes down in the window: whether the keyboard is only lent to the interface it lands on.
  void LendKeys();
  // To the view that lent it, once the interface is done with the click.
  void GiveKeysBack();
  void TellFrame();
  // Looks at the pointer 30 times a second while the shell follows it.
  void FollowPointer(bool on);
  void LookAtPointerEvery(int ms);
  void TellPointer(bool pressed);
  // A finger at `at`: it touched there, or (`came_in`) moved in from the window's edge there.
  void TellFinger(const gfx::Point& at, bool came_in);
  void RunOrder(const std::string& json);
  // Goes out over `time`, from what it is at, and then closes.
  void Fade(base::TimeTicks began, base::TimeDelta time);
  void CloseWindow();
  void Unload(const std::string& id);
  // Asks the page whether it lets go ("Leave site?"). The answer: {"do":"pageAnswered","id":…,"on":…}.
  void AskToLeave(const std::string& id);
  // Off the page, which is about to close: Chrome would show a neighbour.
  void LeavePage(content::WebContents* contents);
  // Matches the strip to the shell: what is on screen, then what is gone.
  void ShowShellTabs();
  void ShowTabs();
  void CloseGone();
  // The tab's page with all it holds, for another window; and one from there.
  std::unique_ptr<tabs::TabModel> Give(const std::string& id);
  void Take(std::unique_ptr<tabs::TabModel> tab, const std::string& id);
  bool PageIsNew(const Page& page) const;
  // A link waiting for its load gives it what the link's own new tab would have (opened_link.h).
  content::WebContents* AddPage(TabStripModel& model, const std::string& url, bool show, const std::pair<std::string, int>* state = nullptr);
  // The page of the shell's tab `id`, muted if the tab is; null while its profile loads.
  content::WebContents* AddTab(const Tabs& tabs, const std::string& id, bool empty = false);
  Page* PageFor(const std::string& id);
  Page* PageFor(content::WebContents* contents);
  content::WebContents* ContentsOf(const std::string& id);
  // Gives a page that went somewhere its tab.
  void Adopt(Page& page);
  // In front of the page and with the keyboard (the command bar, a menu), or behind it.
  void SetOverlay(bool on);
  // In front of the page, which keeps the keyboard, and the pointer but over `parts` (a toast); none: as SetOverlay.
  void SetNotice(std::vector<gfx::Rect> parts);
  // The interface draws what is dragged itself, over this window.
  void Carry(bool on);
  // Out of Yor, with the card it is on for its picture.
  void DragFileFrom(const base::FilePath& file);
  // Puts this view in front of the page or behind it, as the two above need.
  void Stack();
  // Takes the pictures of the pages on screen.
  void TakePictures();
  // Of whole pages, for when another window takes them.
  void TakeAways();
  void TakePicture(Page& page);
  void Relayout();
  void PutPages();
  // Tells the desktop which part of the window shows it.
  void ShapeGlass();
  // Where the page of the Peek `id`'s tab is, in this view.
  gfx::Rect UnderPeek(const std::string& id);
  // Tells the shell what is under the Peek `id`, so that it finds the link.
  void LookForPeek(const std::string& id, bool reopened);
  // Runs `script` in the page of the Peek's tab: its value in JSON, nothing when it is late or fails.
  void AskUnderPeek(const std::string& id, const std::string& script, base::TimeDelta wait, base::OnceCallback<void(std::optional<std::string>)> done);
  // Takes the picture of the Peek's page and finds its link again, then the card goes.
  void LeavePeek(const std::string& id, const std::string& script);
  void PeekGoes();
  // The page of a pane was clicked, or took the keyboard.
  void FocusPane(const std::string& id);

  raw_ptr<BrowserWindowInterface> browser_;
  raw_ptr<TabStripModel> model_;
  std::shared_ptr<Downloads> downloads_;
  Extensions extensions_;
  // The interface's site controls button.
  gfx::Rect sites_;
  // A pinned extension's own button, from its press to the popup it opens.
  gfx::Rect pressed_;
  ExtensionLook extension_look_, popup_look_;
  bool key_waits_ = false;
  SidePanels side_panels_{*this};
  raw_ptr<views::View> popup_anchor_ = nullptr;
  raw_ptr<views::View> bubble_anchor_ = nullptr;
  std::map<content::WebContents*, std::unique_ptr<Page>> pages_;
  // Always in the strip, shown when no tab is: Chrome closes a window with no tab.
  raw_ptr<content::WebContents> blank_ = nullptr;
  // By the profile's folder. `side_page_`: the page of one the window shows; its own strip is then on `blank_`.
  std::map<std::string, std::unique_ptr<Side>> sides_;
  std::set<std::string> loading_;
  raw_ptr<content::WebContents> side_page_ = nullptr;
  Interface interface_;
  std::unique_ptr<Wheels> wheels_;
  // The files last dragged in over the interface, whose places its page isn't told.
  std::vector<GURL> dragged_;
  Panes panes_;
  base::CallbackListSubscription page_leaves_;
  std::string shown_;
  std::string window_;
  gfx::Rect first_frame_;
  gfx::Size minimum_;
  bool little_ = false;
  // Settings or the import in a window of its own (Shell+Panel.swift).
  bool fixed_ = false;
  // A Little Window whose page is on its way to a tab: it closes with it gone.
  bool closes_once_given_ = false;
  // Nobody asked the shell for the window, and nothing was looked for in it yet.
  bool fresh_ = false;
  base::OneShotTimer frame_timer_;
  base::RepeatingTimer pointer_timer_;
  // A click can be over between two looks.
  std::unique_ptr<Presses> presses_;
  std::unique_ptr<Keyboard> keyboard_;
  // What had the keyboard before a click on the interface.
  views::ViewTracker lender_;
  bool lent_ = false;
  bool gave_back_ = false;
  std::string pointer_;
  // Looks left at a pointer that rests: a wait at the window's edge ends without a move.
  int looks_ = 0;
  std::map<std::string, scoped_refptr<base::RefCountedMemory>> aways_;
  base::ScopedObservation<views::Widget, views::WidgetObserver> widget_{this};
  std::optional<gfx::Rect> page_bounds_;
  // Where the interface lets the window be dragged, and its controls there.
  std::vector<gfx::Rect> drags_;
  std::vector<gfx::Rect> controls_;
  bool drags_over_ = false;  // under what is over the page too
  std::unique_ptr<WindowButtons> buttons_;
  // The desktop's look for them, on Linux.
  base::CallbackListSubscription system_buttons_;
  std::unique_ptr<Covered> covered_;
  std::string told_window_;
  // A Little Window's way in: its sizes, until it is made.
  std::vector<float> grows_;
  std::unique_ptr<Growth> growth_;
  std::unique_ptr<Glass> glass_;
  PageBlurs page_blurs_;
  bool active_ = false;
  bool overlay_ = false;
  // The Peek on screen: its page's place and whether that is seen, and its card has a bar.
  std::string peek_;
  std::optional<gfx::Rect> peek_bounds_;
  bool peek_seen_ = false;
  // Two fingers have its card, `peek_card_` at rest: so far to the side, and so much of its size.
  float peek_tug_ = 0;
  float peek_size_ = 1;
  gfx::Rect peek_card_;
  bool peek_bar_ = false;
  // The tab each Peek is over.
  std::map<std::string, std::string> peek_tabs_;
  // The back and forward list a Peek brought back opens with, and its place in it (page_state.h), until its page is made.
  std::map<std::string, std::pair<std::string, int>> peek_states_;
  // The one closing: what its picture and its script are waited for, and what they gave.
  std::string leaving_;
  int leaving_waits_ = 0;
  std::optional<std::string> leaving_answer_;
  scoped_refptr<base::RefCountedMemory> peek_picture_;
  // The pages' behind a Peek, and one's that swells as it lands.
  gfx::Vector2dF page_scale_{1, 1};
  base::ScopedObservation<MediaStreamCaptureIndicator, MediaStreamCaptureIndicator::Observer> captures_{this};
  std::vector<gfx::Rect> notice_;
  gfx::Rect drag_from_;
  int drag_from_corner_ = 0;
  InterfaceReturns returns_;
  // The strip is being changed to match the shell.
  bool showing_ = false;
  // A page goes to another window as it is.
  bool giving_ = false;
  // The window is closing: its tabs stay in the shell.
  bool closing_ = false;
  base::WeakPtrFactory<CraView> weak_factory_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_CRA_VIEW_H_
