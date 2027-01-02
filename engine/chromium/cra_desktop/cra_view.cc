#include "cra_desktop/cra_view.h"

#include <algorithm>
#include <set>
#include <utility>
#include <vector>

#include "base/auto_reset.h"
#include "base/base64.h"
#include "base/command_line.h"
#include "base/containers/fixed_flat_map.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/no_destructor.h"
#include "base/process/kill.h"
#include "base/strings/string_split.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/bind_post_task.h"
#include "base/types/expected.h"
#include "base/values.h"
#include "build/build_config.h"
#include "chrome/app/chrome_command_ids.h"
#include "chrome/browser/lifetime/application_lifetime.h"
#include "chrome/browser/download/download_core_service.h"
#include "chrome/browser/lifetime/browser_shutdown.h"
#include "chrome/browser/media/webrtc/media_capture_devices_dispatcher.h"
#include "chrome/browser/platform_util.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/ui/browser_window/public/create_browser_window.h"
#include "chrome/browser/ui/browser_window.h"
#include "chrome/browser/ui/find_bar/find_bar_controller.h"
#include "chrome/browser/themes/theme_service.h"
#include "chrome/browser/themes/theme_service_factory.h"
#include "chrome/browser/ui/browser_commands.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/exclusive_access/exclusive_access_manager.h"
#include "chrome/browser/ui/tabs/tab_enums.h"
#include "chrome/browser/ui/tabs/tab_model.h"
#include "chrome/browser/ui/tabs/tab_strip_model.h"
#include "chrome/browser/ui/views/chrome_layout_provider.h"
#include "chrome/browser/ui/views/frame/browser_view.h"
#include "chrome/browser/ui/views/frame/browser_widget.h"
#include "chrome/browser/ui/views/frame/contents_web_view.h"
#include "chrome/browser/ui/views/frame/multi_contents_view.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "chrome/common/pref_names.h"
#include "components/prefs/pref_service.h"
#include "cra_desktop/picture_gesture.h"
#include "cra_desktop/picture_in_picture.h"
#include "components/input/native_web_keyboard_event.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/render_widget_host_view.h"
#include "content/public/browser/cra_live_connection.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "content/public/common/drop_data.h"
#include "cra_desktop/agents.h"
#include "cra_desktop/app_icon.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/capture.h"
#include "cra_desktop/dark_websites.h"
#include "cra_desktop/default_browser.h"
#include "cra_desktop/devtools.h"
#include "cra_desktop/drag_file.h"
#include "cra_desktop/drag_picture.h"
#include "cra_desktop/easel_live.h"
#include "cra_desktop/fetch.h"
#include "cra_desktop/global_keys.h"
#include "cra_desktop/hidden_pages.h"
#include "cra_desktop/history.h"
#include "cra_desktop/import.h"
#include "cra_desktop/install_prompt.h"
#include "cra_desktop/interface_ui.h"
#include "cra_desktop/media.h"
#include "cra_desktop/now_playing.h"
#include "cra_desktop/link_handlers.h"
#include "cra_desktop/opened_link.h"
#include "cra_desktop/page_asks.h"
#include "cra_desktop/page_icons.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/page_state.h"
#include "cra_desktop/page_tells.h"
#include "cra_desktop/perf_watch.h"
#include "cra_desktop/permission_prompt.h"
#include "cra_desktop/share.h"
#include "cra_desktop/shell_library.h"
#include "cra_desktop/privacy.h"
#include "cra_desktop/popup_frame.h"
#include "cra_desktop/profile_extensions.h"
#include "cra_desktop/save_file.h"
#include "cra_desktop/site_data.h"
#include "cra_desktop/tab_order.h"
#include "cra_desktop/tab_sharing.h"
#include "cra_desktop/system_watch.h"
#include "cra_desktop/taskbar.h"
#include "cra_desktop/tab_sleep.h"
#include "cra_desktop/translator.h"
#include "cra_desktop/watched_pages.h"
#include "cra_desktop/web_apps.h"
#include "content/public/browser/focused_node_details.h"
#include "content/public/browser/navigation_entry.h"
#include "content/public/browser/render_widget_host.h"
#include "content/public/browser/render_widget_host_observer.h"
#include "content/public/browser/ssl_status.h"
#include "net/base/filename_util.h"
#include "third_party/blink/public/common/input/web_input_event.h"
#include "third_party/blink/public/common/input/web_keyboard_event.h"
#include "third_party/blink/public/common/input/web_mouse_event.h"
#include "components/viz/common/frame_sinks/copy_output_result.h"
#include "third_party/skia/include/core/SkColor.h"
#include "ui/aura/env.h"
#include "ui/aura/window.h"
#include "ui/aura/window_targeter.h"
#include "ui/aura/window_tree_host_platform.h"
#include "ui/compositor/layer.h"
#include "ui/compositor/compositor.h"
#include "ui/display/display.h"
#include "ui/display/screen.h"
#include "ui/base/clipboard/clipboard.h"
#include "ui/base/clipboard/scoped_clipboard_writer.h"
#include "ui/base/ui_base_switches.h"
#include "ui/base/metadata/metadata_impl_macros.h"
#include "ui/events/keycodes/keyboard_codes.h"
#include "ui/gfx/animation/tween.h"
#include "ui/gfx/codec/jpeg_codec.h"
#include "ui/gfx/scrollbar_size.h"
#include "ui/views/focus/focus_manager.h"
#include "ui/views/view_targeter.h"
#include "ui/views/view_targeter_delegate.h"
#include "ui/events/event.h"
#include "ui/events/event_observer.h"
#include "ui/gfx/geometry/rect_conversions.h"
#include "ui/gfx/geometry/transform.h"
#include "ui/gfx/geometry/vector2d.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/gfx/image/image_skia_operations.h"
#include "ui/views/event_monitor.h"
#include "ui/views/focus/focus_manager.h"
#include "ui/views/view_utils.h"
#include "ui/views/widget/widget.h"
#include "url/url_constants.h"

#if BUILDFLAG(IS_WIN)
#include <windows.h>

#include "ui/events/win/system_event_state_lookup.h"
#include "ui/views/win/hwnd_util.h"
#endif

#if BUILDFLAG(IS_LINUX)
#include "chrome/browser/shell_integration_linux.h"
#include "cra_desktop/system_buttons.h"
#include "ui/ozone/public/ozone_platform.h"
#include "ui/platform_window/platform_window.h"
#endif

namespace cra_desktop {
namespace {

#if BUILDFLAG(IS_WIN)
// The window the GPU process draws in is a child of the browser's, on a thread of its own. After resizes from outside (AltDrag) it
// was found away from the browser's corner, with all that is drawn off by as much; what moves it there is not known.
void PutSurfaceBack(views::Widget* widget) {
  const HWND window = views::HWNDForWidget(widget);
  const HWND surface = ::FindWindowEx(window, nullptr, L"Intermediate D3D Window", nullptr);
  RECT at;
  POINT corner = {0, 0};
  if (surface && ::GetWindowRect(surface, &at) && ::ClientToScreen(window, &corner) && (at.left != corner.x || at.top != corner.y)) {
    ::SetWindowPos(surface, nullptr, 0, 0, 0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_NOOWNERZORDER | SWP_ASYNCWINDOWPOS);
  }
}
#endif

// A page that is no tab of the person's: extensions neither list nor count it (patches/cra-hidden-pages-tabs-query.patch).
void HideFromExtensions(content::WebContents* contents) {
  if (contents) {
    contents->SetUserData(content::CraSparePageKey(), std::make_unique<base::SupportsUserData::Data>());
  }
}

// The windows, the oldest first.
std::vector<CraView*>& CraWindows() {
  static base::NoDestructor<std::vector<CraView*>> views;
  return *views;
}

scoped_refptr<base::RefCountedMemory> Jpeg(const SkBitmap& bitmap) {
  std::optional<std::vector<uint8_t>> bytes = gfx::JPEGCodec::Encode(bitmap, 80);
  return bytes ? base::MakeRefCounted<base::RefCountedBytes>(std::move(*bytes)) : nullptr;
}

void ReadRows(const base::DictValue& space, std::string_view list, Tabs& tabs) {
  const base::ListValue* rows = space.FindList(list);
  if (!rows) {
    return;
  }
  for (const base::Value& value : *rows) {
    const base::DictValue* row = value.GetIfDict();
    const std::string* id = row ? row->FindString("id") : nullptr;
    if (!id) {
      continue;
    }
    if (row->FindBool("folder").value_or(false) || row->FindDict("split")) {
      ReadRows(*row, "children", tabs);
    } else if (const std::string* url = row->FindString("url")) {
      tabs.urls[*id] = *url;
      if (row->FindBool("muted").value_or(false)) {
        tabs.muted.insert(*id);
      }
      if (const std::string* profile = row->FindString("profile")) {
        tabs.profiles[*id] = *profile;
      }
    }
  }
}

std::optional<Tabs> ReadTabs(const base::DictValue& state) {
  const base::ListValue* spaces = state.FindList("spaces");
  const std::string* focused = state.FindString("focusedSpace");
  if (!spaces || !focused) {
    return std::nullopt;
  }
  Tabs tabs;
  tabs.forced_dark = state.FindBool("forcedDark");
  for (const base::Value& value : *spaces) {
    const base::DictValue* space = value.GetIfDict();
    if (!space) {
      return std::nullopt;
    }
    for (std::string_view list : {"favorites", "pinned", "today"}) {
      ReadRows(*space, list, tabs);
    }
    const std::string* id = space->FindString("id");
    const std::string* selected = space->FindString("selectedTab");
    if (id && *id == *focused && selected) {
      tabs.shown = *selected;
    }
  }
  if (const base::DictValue* split = state.FindDict("panes")) {
    for (const base::Value& pane : *split->FindList("panes")) {
      tabs.panes.push_back(*pane.GetDict().FindString("id"));
    }
  }
  if (const base::ListValue* peeks = state.FindList("peeks")) {
    for (const base::Value& peek : *peeks) {
      const std::string& id = *peek.GetDict().FindString("id");
      tabs.urls[id] = *peek.GetDict().FindString("url");
      if (const std::string* profile = peek.GetDict().FindString("profile")) {
        tabs.profiles[id] = *profile;
      }
    }
  }
  if (const base::DictValue* peek = state.FindDict("peek")) {
    tabs.peek = *peek->FindString("id");
  }
  std::set<std::string> elsewhere;
  if (const base::ListValue* ids = state.FindList("elsewhere")) {
    for (const base::Value& id : *ids) {
      elsewhere.insert(id.GetString());
    }
  }
  LeaveElsewhere(tabs, elsewhere);
  return tabs;
}

// MainWindowController's minSize, and LittleMetrics.minSize.
constexpr gfx::Size kMinimum(640, 420);
constexpr gfx::Size kLittleMinimum(480, 360);

// Shell.engineCommands and the window's own buttons, as Chrome's commands.
constexpr auto kEngineCommands = base::MakeFixedFlatMap<std::string_view, int>({
    {"cast", IDC_ROUTE_MEDIA},
    {"closeWindow", IDC_CLOSE_WINDOW},
    {"devTools", IDC_DEV_TOOLS_TOGGLE},
    {"find", IDC_FIND},
    {"findNext", IDC_FIND_NEXT},
    {"findPrevious", IDC_FIND_PREVIOUS},
    {"fullScreenWindow", IDC_FULLSCREEN},
    {"goBack", IDC_BACK},
    {"goForward", IDC_FORWARD},
    {"hardReload", IDC_RELOAD_BYPASSING_CACHE},
    {"inspectElement", IDC_DEV_TOOLS_INSPECT},
    {"jsConsole", IDC_DEV_TOOLS_CONSOLE},
    {"minimizeWindow", IDC_MINIMIZE_WINDOW},
    {"newWindow", IDC_NEW_WINDOW},
    {"print", IDC_PRINT},
    {"reload", IDC_RELOAD},
    {"resetZoom", IDC_ZOOM_NORMAL},
    {"savePageAs", IDC_SAVE_PAGE},
    {"stop", IDC_STOP},
    {"taskManager", IDC_TASK_MANAGER},
    {"viewSource", IDC_VIEW_SOURCE},
    {"zoomIn", IDC_ZOOM_PLUS},
    {"zoomOut", IDC_ZOOM_MINUS},
});

// [[x, y, width, height], …]
std::vector<gfx::Rect> ReadRects(const base::DictValue& from, std::string_view key) {
  std::vector<gfx::Rect> rects;
  const base::ListValue* list = from.FindList(key);
  if (!list) {
    return rects;
  }
  for (const base::Value& value : *list) {
    if (const base::ListValue* r = value.GetIfList(); r && r->size() == 4) {
      const auto at = [&](size_t i) { return static_cast<float>((*r)[i].GetIfDouble().value_or(0)); };
      rects.push_back(gfx::ToEnclosedRect(gfx::RectF(at(0), at(1), at(2), at(3))));
    }
  }
  return rects;
}

// Whether a point of the interface is the page's under it: anywhere on the page but over a notice.
struct NoticePlaces {
  std::vector<gfx::Rect> pages;
  std::vector<gfx::Rect> parts;
  bool IsPage(const gfx::Point& at) const {
    const auto holds = [&](const gfx::Rect& rect) { return rect.Contains(at); };
    return std::ranges::any_of(pages, holds) && std::ranges::none_of(parts, holds);
  }
};

// The interface's window, and its view (Widget::ShouldDescendIntoChildForEventHandling asks both), leave the page's
// points to it.
class NoticeTargeter : public aura::WindowTargeter {
 public:
  explicit NoticeTargeter(NoticePlaces places) : places_(std::move(places)) {}

 protected:
  bool EventLocationInsideBounds(aura::Window* window, const ui::LocatedEvent& event) const override {
    return WindowTargeter::EventLocationInsideBounds(window, event) &&
           !places_.IsPage(ConvertEventLocationToWindowCoordinates(window, event));
  }

 private:
  const NoticePlaces places_;
};

class NoticeViewTargeter : public views::ViewTargeterDelegate {
 public:
  explicit NoticeViewTargeter(NoticePlaces places) : places_(std::move(places)) {}
  bool DoesIntersectRect(const views::View* target, const gfx::Rect& rect) const override {
    return ViewTargeterDelegate::DoesIntersectRect(target, rect) && !places_.IsPage(rect.CenterPoint());
  }

 private:
  const NoticePlaces places_;
};

// A pane's bar acts on its own page, focused or not.
bool RunOn(content::WebContents* page, std::string_view verb) {
  if (page && verb == "goBack") {
    page->GetController().GoBack();
  } else if (page && verb == "goForward") {
    page->GetController().GoForward();
  } else if (page && verb == "reload") {
    page->GetController().Reload(content::ReloadType::NORMAL, /*check_for_repost=*/true);
  } else if (page && verb == "stop") {
    page->Stop();
  } else {
    return false;
  }
  return true;
}

constexpr gfx::Vector2dF kWhole(1, 1);

// How the pages stand back behind a Peek: `scale` about `centre`, for a layer whose corner is at `origin`.
gfx::Transform Standing(const gfx::Vector2dF& scale, const gfx::PointF& centre, const gfx::Point& origin) {
  gfx::Transform transform;
  if (scale != kWhole) {
    transform.Translate(centre.x() - origin.x(), centre.y() - origin.y());
    transform.Scale(scale.x(), scale.y());
    transform.Translate(origin.x() - centre.x(), origin.y() - centre.y());
  }
  return transform;
}

// A side's window is being made, and Chrome asks what kind it is.
bool g_making_side = false;

std::string FolderOf(Profile* profile) {
  return profile->GetOriginalProfile()->GetBaseName().AsUTF8Unsafe();
}
std::string FolderOf(content::WebContents* contents) {
  return FolderOf(Profile::FromBrowserContext(contents->GetBrowserContext()));
}

// The window whose interface draws what is dragged.
const void* g_carrier = nullptr;

std::string Json(const base::DictValue& value) {
  return base::WriteJson(value).value_or("{}");
}

}  // namespace

// Clicks anywhere in the window.
class CraView::Presses : public ui::EventObserver {
 public:
  explicit Presses(CraView* view)
      : view_(view),
        monitor_(views::EventMonitor::CreateWindowMonitor(this, view->GetWidget()->GetNativeWindow(), {ui::EventType::kMousePressed, ui::EventType::kTouchPressed,
                                                                                                           ui::EventType::kTouchMoved})) {}

  void OnEvent(const ui::Event& event) override {
    if (!event.IsTouchEvent()) {
      view_->TellPointer(true);
      return;
    }
    // A finger, which no cursor follows on Linux.
    gfx::Point at = event.AsTouchEvent()->root_location();
    views::View::ConvertPointFromWidget(view_, &at);
    if (event.type() == ui::EventType::kTouchPressed) {
      finger_ = at;
      view_->TellFinger(at, false);
    } else if (finger_ && std::abs(at.x() - finger_->x()) >= kFingerIn) {
      const bool from_left = finger_->x() < view_->width() / 2, in = from_left == (at.x() > finger_->x());
      const int edge = from_left ? finger_->x() : view_->width() - finger_->x();
      if (in && edge <= kFingerEdge && std::abs(at.x() - finger_->x()) > 2 * std::abs(at.y() - finger_->y())) {
        view_->TellFinger(*finger_, true);
      }
      finger_.reset();
    }
  }

 private:
  // DesktopFloating.fingerEdge, and how far one goes before it is a swipe.
  static constexpr int kFingerEdge = 24, kFingerIn = 16;
  std::optional<gfx::Point> finger_;
  const raw_ptr<CraView> view_;
  const std::unique_ptr<views::EventMonitor> monitor_;
};

// The keyboard in the window, whoever has it: a page hears nothing of a key let go after a shortcut of Cra's (content's
// RenderWidgetHostImpl), so a quick Ctrl+Tab would leave the switcher open with every key. And clicks on the interface,
// which only borrow the keyboard from the page.
class CraView::Keyboard : public ui::EventObserver,
                          public content::RenderWidgetHost::InputEventObserver,
                          public content::RenderWidgetHostObserver {
 public:
  explicit Keyboard(CraView* view)
      : view_(view),
        // Every window's: one window's own come once the button has moved the keyboard.
        monitor_(views::EventMonitor::CreateApplicationMonitor(
            this, view->GetWidget()->GetNativeWindow(), {ui::EventType::kMousePressed, ui::EventType::kKeyReleased})) {}

  // The interface's, which says when it is done with a click.
  void Follow(content::RenderWidgetHost* host) {
    acks_.Reset();
    host_.Reset();
    acks_.Observe(host);
    host_.Observe(host);
  }

  // ui::EventObserver:
  void OnEvent(const ui::Event& event) override {
    views::Widget* const widget = view_->GetWidget();
    if (!widget || !event.target() || !widget->GetNativeWindow()->Contains(static_cast<aura::Window*>(event.target()))) {
      return;
    }
    if (event.type() == ui::EventType::kMousePressed) {
      view_->LendKeys();
      return;
    }
    const ui::KeyEvent& key = *event.AsKeyEvent();
    const std::optional<int> held = LeftHeld({.code = key.key_code(), .ctrl = key.IsControlDown(), .shift = key.IsShiftDown(), .alt = key.IsAltDown()});
    if (held) {
      ShellLibrary::Get().Key(view_->window_, key.key_code(), *held, 3);
    }
  }

  // content::RenderWidgetHost::InputEventObserver:
  void OnInputEventAck(const content::RenderWidgetHost&, blink::mojom::InputEventResultSource, blink::mojom::InputEventResultState,
                       const blink::WebInputEvent& event) override {
    using blink::WebInputEvent;
    // A drag ends without the button's own event: the pointer's next move, with none down, says so.
    constexpr int kButtons = WebInputEvent::kLeftButtonDown | WebInputEvent::kMiddleButtonDown | WebInputEvent::kRightButtonDown;
    if (event.GetType() == WebInputEvent::Type::kMouseUp ||
        (event.GetType() == WebInputEvent::Type::kMouseMove && !(event.GetModifiers() & kButtons))) {
      view_->GiveKeysBack();
    }
  }

  // content::RenderWidgetHostObserver:
  void RenderWidgetHostDestroyed(content::RenderWidgetHost*) override {
    acks_.Reset();
    host_.Reset();
  }

 private:
  const raw_ptr<CraView> view_;
  const std::unique_ptr<views::EventMonitor> monitor_;
  base::ScopedObservation<content::RenderWidgetHost, content::RenderWidgetHost::InputEventObserver> acks_{this};
  base::ScopedObservation<content::RenderWidgetHost, content::RenderWidgetHostObserver> host_{this};
};

namespace {

// Whether what is typed goes to `contents`.
bool HasKeys(content::WebContents* contents) {
  content::RenderWidgetHostView* view = contents ? contents->GetRenderWidgetHostView() : nullptr;
  return view && view->HasFocus();
}

// CrashedPage.shows(ended:)'s words, as the Mac's bridge says them.
std::string_view EndedAs(base::TerminationStatus status) {
  switch (status) {
    case base::TERMINATION_STATUS_NORMAL_TERMINATION:
      return "normal exit";
    case base::TERMINATION_STATUS_ABNORMAL_TERMINATION:
      return "abnormal termination";
    case base::TERMINATION_STATUS_PROCESS_WAS_KILLED:
      return "killed";
    case base::TERMINATION_STATUS_PROCESS_CRASHED:
      return "crashed";
    case base::TERMINATION_STATUS_OOM:
      return "out of memory";
    case base::TERMINATION_STATUS_LAUNCH_FAILED:
      return "launch failed";
    default:
      return "other";
  }
}

}  // namespace

// A loaded page and the tab it is.
class CraView::Page : public content::WebContentsObserver {
 public:
  Page(CraView& view, content::WebContents* contents, std::string id)
      : content::WebContentsObserver(contents), id(std::move(id)), view_(view) {
    AddPageScripts(contents);
    WatchLanguage(contents);
    WatchMedia(contents);
    WatchIcon(contents);
    WatchSharing(contents);
  }

  std::string id;      // "" until it goes somewhere
  std::string opener;  // the tab whose page made it
  // The tab it opened in front of. Until it has an address of its own the shell doesn't know it, and any state it tells
  // puts that tab back in front.
  std::optional<std::string> over;
  scoped_refptr<base::RefCountedMemory> picture;
  // The last time a button went down in it.
  base::TimeTicks pressed;
  // The same for a click or a Return, which opens a link as one does, until a link has it; and the keys held then, as
  // cra_shell_key has them, 8 for the middle button.
  base::TimeTicks clicked;
  int held = 0;
  // The shell waits for it to say whether it lets go; and it closes, no tab's any more.
  bool asks = false;
  bool goes = false;

  void Goes() {
    goes = true;
    asks = false;
    Gone();
  }
  // The shell's tab has no page.
  void Gone() {
    if (!id.empty()) {
      ShellLibrary::Get().Send("", Json(base::DictValue().Set("do", "pageGone").Set("id", std::exchange(id, ""))));
    }
  }
  void DidOpenRequestedURL(content::WebContents* made, content::RenderFrameHost* source, const GURL& url, const content::Referrer& referrer,
                           WindowOpenDisposition disposition, ui::PageTransition transition, bool started_from_context_menu,
                           bool renderer_initiated) override {
    NoteMadeForLink(url, source, referrer);
  }
  void BeforeUnloadFired(bool proceed) override {
    if (!std::exchange(asks, false)) {
      return;
    }
    const std::string asked = id;
    goes = proceed;
    if (proceed) {
      view_->LeavePage(web_contents());
    }
    // The tab goes before its page: one without a page would load again.
    view_->Send(Json(base::DictValue().Set("do", "pageAnswered").Set("id", asked).Set("on", proceed)));
    if (proceed) {
      Gone();
    }
  }

  void DidFinishNavigation(content::NavigationHandle* navigation) override {
    if (navigation->IsInPrimaryMainFrame() && navigation->HasCommitted() && !navigation->IsErrorPage()) {
      new_document_ |= !navigation->IsSameDocument();
      TellPage();
      // A site's next view, without a load: YouTube, GitHub. A place in the same page isn't one.
      if (navigation->IsSameDocument() && !navigation->GetURL().EqualsIgnoringRef(navigation->GetPreviousPrimaryMainFrameURL())) {
        Repaints();
      } else if (navigation->IsSameDocument()) {
        pressed_corner_.Stop();
      }
    }
    TellNav();
  }
  // CrashedPage: the shell's card is over Chrome's own until the page has a process again.
  void PrimaryMainFrameRenderProcessGone(base::TerminationStatus status) override {
    if (!browser_shutdown::HasShutdownStarted()) {
      TellEnded(EndedAs(status), web_contents()->GetCrashedErrorCode());
    }
  }
  void RenderViewReady() override { TellEnded("", 0); }
  void WebContentsDestroyed() override { Gone(); }
  // For a load that began before it had its id.
  void TellLoad() { TellNav(); }
  // Goes by another id from now on.
  void Rename(const std::string& to) {
    ShellLibrary::Get().Send("", Json(base::DictValue().Set("do", "pageGone").Set("id", id)));
    id = to;
    TellAll();
  }
  // What the shell doesn't know of a page that had another id, or was no tab's.
  void TellAll() {
    new_document_ = true;
    TellPage();
    TellNav();
    TellMedia(web_contents());
    TellIcon(web_contents());
    TellSharing(web_contents());
  }
  void DidStartLoading() override { TellNav(); }
  void DidStopLoading() override {
    TellNav();
    LookSoon();
    ReadColour();
  }
  // The site went dark, or light.
  void OnBackgroundColorChanged() override { Repaints(); }
  void DidChangeThemeColor() override { Repaints(); }
  void NavigationListPruned(const content::PrunedDetails&) override { TellNav(); }
  void OnVisibilityChanged(content::Visibility visibility) override {
    if (visibility == content::Visibility::VISIBLE && colour_.empty() && !web_contents()->IsLoading()) {
      ReadColour();
    }
  }
  void OnWebContentsFocused(content::RenderWidgetHost*) override { FocusPane(); }
  // The keyboard may be the interface's, and a click then brings no focus event.
  void DidGetUserInteraction(const blink::WebInputEvent& event) override {
    const bool down = event.GetType() == blink::WebInputEvent::Type::kMouseDown;
    if (event.GetType() == blink::WebInputEvent::Type::kGestureScrollBegin) {
      // What passes in the corner now is no answer to the click, or the change, before.
      scrolled_ = base::TimeTicks::Now();
      repaint_.Stop();
      settled_.Stop();
      pressed_corner_.Stop();
    } else if (down || (event.GetType() == blink::WebInputEvent::Type::kRawKeyDown &&
                        !KeyScrolls(static_cast<const blink::WebKeyboardEvent&>(event).windows_key_code))) {
      MayRepaint();
    }
    if (down) {
      pressed = base::TimeTicks::Now();
    }
    if (down || (event.GetType() == blink::WebInputEvent::Type::kRawKeyDown &&
                 static_cast<const blink::WebKeyboardEvent&>(event).windows_key_code == ui::VKEY_RETURN)) {
      clicked = base::TimeTicks::Now();
      const int keys = event.GetModifiers();
      held = (keys & blink::WebInputEvent::kControlKey ? 1 : 0) | (keys & blink::WebInputEvent::kAltKey ? 2 : 0) |
             (keys & blink::WebInputEvent::kShiftKey ? 4 : 0) |
             (down && static_cast<const blink::WebMouseEvent&>(event).button == blink::WebPointerProperties::Button::kMiddle ? 8 : 0);
    }
    if (event.GetType() == blink::WebInputEvent::Type::kMouseDown || event.GetType() == blink::WebInputEvent::Type::kTouchStart) {
      FocusPane();
    }
  }
  void TitleWasSet(content::NavigationEntry* entry) override { TellPage(); }
  void DidChangeVisibleSecurityState() override { TellPage(); }
  void MediaPictureInPictureChanged(bool on) override {
    if (!id.empty() && !view_->closing_) {
      ShellLibrary::Get().Send("", Json(base::DictValue().Set("do", "pictureInPicture").Set("id", id).Set("on", on)));
    }
  }
  void OnAudioStateChanged(bool audible) override {
    if (!id.empty() && !view_->closing_) {
      view_->Send(Json(base::DictValue().Set("do", "pageAudible").Set("id", id).Set("on", audible)));
    }
  }

  // A person saw a loaded page stay empty until they loaded it again. Once it has had the time to draw, what is wrong with a
  // page in front goes to the log, with nothing of what it is, and its place is worked out again.
  void LookSoon() {
    look_.Start(FROM_HERE, base::Seconds(2), base::BindOnce(&Page::Look, base::Unretained(this)));
  }

 private:
  void TellEnded(std::string_view how, int code) {
    if (!id.empty() && !view_->closing_ && (!how.empty() || ended_)) {
      ended_ = !how.empty();
      view_->Send(Json(base::DictValue().Set("do", "pageEnded").Set("id", id).Set("text", how).Set("n", code)));
    }
  }

  void Look() {
    if (id.empty() || view_->closing_ || view_->Shown() != web_contents() || web_contents()->IsLoading() || !view_->GetWidget() ||
        view_->GetWidget()->IsMinimized()) {
      return;
    }
    content::RenderWidgetHostView* page = web_contents()->GetRenderWidgetHostView();
    const aura::Window* window = web_contents()->GetNativeView();
    const bool hidden = web_contents()->GetVisibility() == content::Visibility::HIDDEN;
    const bool drawn = web_contents()->CompletedFirstVisuallyNonEmptyPaint();
    const bool surface = page && page->IsSurfaceAvailableForCopy();
    const gfx::Size size = page ? page->GetViewBounds().size() : gfx::Size();
    if (!hidden && drawn && surface && window->IsVisible() && size == window->bounds().size() && size.width() > 1 && size.height() > 1) {
      return;
    }
    LOG(ERROR) << "Cra: the page in front may be empty: hidden " << hidden << ", drawn " << drawn << ", surface " << surface << ", window "
               << window->IsVisible() << " " << window->bounds().ToString() << ", page " << size.ToString() << ", overlay " << view_->overlay_
               << ", pane " << view_->panes_.Hosts(web_contents());
    view_->Relayout();
    view_->PutPagesSoon();
  }

  void TellPage() {
    const std::string url = web_contents()->GetLastCommittedURL().spec();
    // A new tab page is a tab's own only when the shell asked for it (New tab opens > Web Page).
    if ((IsNowhere(url) && (id.empty() || !url.starts_with("chrome://"))) || view_->closing_ || goes) {
      return;
    }
    if (id.empty()) {
      view_->Adopt(*this);
    }
    if (!id.empty()) {
      // First: the lists' styles are for the site it is on now.
      if (std::exchange(new_document_, false)) {
        view_->Send(Json(base::DictValue().Set("do", "pageCommitted").Set("id", id).Set("url", url)));
      }
      base::DictValue told;
      told.Set("do", "pageChanged");
      told.Set("id", id);
      told.Set("url", url);
      told.Set("title", base::UTF16ToUTF8(web_contents()->GetTitle()));
      // ConnectionSecurity.Status.
      if (content::NavigationEntry* entry = web_contents()->GetController().GetLastCommittedEntry()) {
        const content::SSLStatus& ssl = entry->GetSSL();
        told.Set("on", ssl.initialized && ssl.certificate != nullptr);
        told.Set("x", static_cast<double>(ssl.cert_status));
        told.Set("y", ssl.content_status);
      }
      if (std::string json = Json(told); json != told_) {
        told_ = json;
        view_->Send(json);
      }
    }
  }

  // Not from inside the page's own call: the answer may give it another view.
  void FocusPane() {
    // Chrome gives the keyboard to a neighbour while a page changes views.
    if (view_->showing_) {
      return;
    }
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&CraView::FocusPane, view_->weak_factory_.GetWeakPtr(), id));
  }

  // What a pane's bar shows of its page.
  void TellNav() {
    if (id.empty() || view_->closing_) {
      return;
    }
    content::NavigationController& controller = web_contents()->GetController();
    base::DictValue told;
    told.Set("do", "pageNav");
    told.Set("id", id);
    told.Set("back", controller.CanGoBack());
    told.Set("forward", controller.CanGoForward());
    told.Set("on", web_contents()->IsLoading());
    if (!colour_.empty()) {
      told.Set("colour", colour_);
    }
    if (std::string json = Json(told); json != told_nav_) {
      told_nav_ = json;
      view_->Send(json);
    }
  }

  // ToolbarSample: 2 x 12 pt at the page's top right corner, beside a scroll bar. Nothing is said of a page that loads.
  void ReadCorner(base::OnceCallback<void(std::string)> read) {
    content::RenderWidgetHostView* view = web_contents()->GetRenderWidgetHostView();
    if (id.empty() || !view || !view->IsSurfaceAvailableForCopy()) {
      return;
    }
    const int right = view->GetViewBounds().width() - gfx::scrollbar_size();
    if (right < 2 || view->GetViewBounds().height() < 12) {
      return;
    }
    view->CopyFromSurface(gfx::Rect(right - 2, 0, 2, 12), gfx::Size(2, 12), base::Seconds(1),
                          base::BindPostTaskToCurrentDefault(base::BindOnce(
                              [](base::WeakPtr<Page> self, base::OnceCallback<void(std::string)> read, const content::CopyFromSurfaceResult& result) {
                                if (!self || !result.has_value() || self->web_contents()->IsLoading()) {
                                  return;
                                }
                                std::vector<uint32_t> pixels;
                                for (int y = 0; y < result->bitmap.height(); ++y) {
                                  for (int x = 0; x < result->bitmap.width(); ++x) {
                                    pixels.push_back(result->bitmap.getColor(x, y) & 0xFFFFFF);
                                  }
                                }
                                std::move(read).Run(MeanColour(pixels));
                              },
                              weak_factory_.GetWeakPtr(), std::move(read))));
  }
  void ReadColour() { ReadCorner(base::BindOnce(&Page::TakeColour, weak_factory_.GetWeakPtr())); }
  void TakeColour(std::string colour) {
    colour_ = std::move(colour);
    TellNav();
  }
  // Arc and the Mac read the colour once a load; here the bar follows a page that changes its own (asked for on 22 December
  // 2026). Read once it has painted, and again after a slow transition.
  void Repaints() {
    repaint_.Start(FROM_HERE, base::Milliseconds(250), base::BindOnce(&Page::ReadColour, base::Unretained(this)));
    settled_.Start(FROM_HERE, base::Milliseconds(1200), base::BindOnce(&Page::ReadColour, base::Unretained(this)));
  }
  // A click or a key may switch a site's header alone. Only a corner that it changed counts: scrolled, the corner is whatever
  // passes there.
  void MayRepaint() {
    // It may still be moving.
    if (base::TimeTicks::Now() - scrolled_ < base::Seconds(1)) {
      return;
    }
    if (!pressed_corner_.IsRunning()) {
      corner_.clear();
      ReadCorner(base::BindOnce([](base::WeakPtr<Page> self, std::string corner) {
        if (self) {
          self->corner_ = std::move(corner);
        }
      }, weak_factory_.GetWeakPtr()));
    }
    pressed_corner_.Start(FROM_HERE, base::Milliseconds(600), base::BindOnce(&Page::ReadPressed, base::Unretained(this)));
  }
  void ReadPressed() {
    ReadCorner(base::BindOnce([](base::WeakPtr<Page> self, std::string corner) {
      if (self && !self->corner_.empty() && corner != self->corner_) {
        self->TakeColour(std::move(corner));
      }
    }, weak_factory_.GetWeakPtr()));
  }

  const raw_ref<CraView> view_;
  // Its document hasn't been told, or this page is another window's until now.
  bool new_document_ = true;
  // Its process ended, and it has none yet.
  bool ended_ = false;
  std::string told_;
  std::string told_nav_;
  std::string colour_;
  std::string corner_;  // as a click or a key found it
  base::TimeTicks scrolled_;
  base::OneShotTimer look_, repaint_, settled_, pressed_corner_;
  base::WeakPtrFactory<Page> weak_factory_{this};
};

CraView::CraView(BrowserWindowInterface* browser)
    : views::WebView(browser->GetProfile()), browser_(browser), model_(browser->GetTabStripModel()), downloads_(Downloads::For(browser->GetProfile())), extensions_(browser),
      panes_(*this,
             base::BindRepeating(&CraView::Relayout, base::Unretained(this)),
             base::BindRepeating(&CraView::ShowShellTabs, base::Unretained(this))) {
  CraWindows().push_back(this);
  ShellLibrary::Window made = ShellLibrary::Get().NewWindow(browser->GetProfile()->IsOffTheRecord());
  window_ = made.id;
  first_frame_ = made.frame;
  const std::optional<base::DictValue> state = ShellState();
  const base::DictValue* little = state ? state->FindDict("little") : nullptr;
  little_ = little != nullptr;
  if (const base::ListValue* grows = little ? little->FindList("grows") : nullptr) {
    for (const base::Value& scale : *grows) {
      grows_.push_back(static_cast<float>(scale.GetIfDouble().value_or(1)));
    }
  }
  // A window that is only Settings, or the import: its size is its own.
  fixed_ = state && state->FindString("panel");
  if (fixed_) {
    const gfx::Rect room = display::Screen::Get()->GetDisplayForNewWindows().work_area();
    first_frame_.set_origin(gfx::Point(room.x() + std::max(0, (room.width() - first_frame_.width()) / 2), room.y() + std::max(0, (room.height() - first_frame_.height()) / 2)));
  }
  minimum_ = fixed_ ? first_frame_.size() : !little ? kMinimum : little->FindBool("card").value_or(false) ? first_frame_.size() : kLittleMinimum;
#if BUILDFLAG(IS_WIN)
  // Windows adds its frame to the smallest size, which would then be more than the card's own.
  if ((little || fixed_) && minimum_ == first_frame_.size()) {
    minimum_ = gfx::Size(1, 1);
  }
#endif
  SearchEngines::For(browser->GetProfile());
  fresh_ = made.fresh;
  model_->AddObserver(this);
  captures_.Observe(MediaCaptureDevicesDispatcher::GetInstance()->GetMediaStreamCaptureIndicator().get());
  popup_anchor_ = AddChildView(std::make_unique<views::View>());
  popup_anchor_->SetCanProcessEventsWithinSubtree(false);
  bubble_anchor_ = AddChildView(std::make_unique<views::View>());
  bubble_anchor_->SetCanProcessEventsWithinSubtree(false);
  buttons_ = std::make_unique<WindowButtons>(
      *this, base::BindRepeating([](CraView* self, const std::string& verb) { self->OnInterfaceMessage(Json(base::DictValue().Set("do", verb))); }, base::Unretained(this)),
      base::BindRepeating(&CraView::TellWindow, base::Unretained(this)));
  LoadInitialURL(GURL(kInterfaceURL));
  // The page shows through where the interface draws nothing, when the interface is in front.
  GetWebContents()->SetPageBaseBackgroundColor(SK_ColorTRANSPARENT);
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
      FROM_HERE, base::BindOnce(&CraView::ShowShellTabs, weak_factory_.GetWeakPtr()));
}

CraView::~CraView() {
  CloseSides();
  if (model_) {
    model_->RemoveObserver(this);
  }
  std::erase(CraWindows(), this);
  Carry(false);
  if (!browser_shutdown::IsTryingToQuit()) {
    ShellLibrary::Get().WindowClosed(window_);
  }
}

// static
CraView* CraView::ForBrowser(const BrowserWindowInterface* browser) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) { return view->browser_ == browser; });
  return found == CraWindows().end() ? nullptr : *found;
}

// static
CraView* CraView::ShowingFor(const BrowserWindowInterface* browser) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) {
    return view->browser_ == browser ||
           std::ranges::any_of(view->sides_, [&](const auto& side) { return side.second->browser == browser; });
  });
  return found == CraWindows().end() ? nullptr : *found;
}

// static
bool CraView::MakingSide() {
  return g_making_side;
}

// static
CraView* CraView::ShowingFor(const views::View* view) {
  const views::Widget* widget = view->GetWidget();
  const auto in = [&](BrowserWindowInterface* browser) {
    return widget && browser && browser->GetWindow() && browser->GetWindow()->GetNativeWindow() == widget->GetNativeWindow();
  };
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* window) {
    return in(window->browser_) || std::ranges::any_of(window->sides_, [&](const auto& side) { return in(side.second->browser); });
  });
  return found == CraWindows().end() ? nullptr : *found;
}

// static
bool CraView::IsOutOfSight(const views::View* view) {
  const views::Widget* widget = view->GetWidget();
  return widget && std::ranges::any_of(CraWindows(), [&](CraView* window) {
    return std::ranges::any_of(window->sides_, [&](const auto& side) {
      return side.second->browser && side.second->browser->GetWindow()->GetNativeWindow() == widget->GetNativeWindow();
    });
  });
}

CraView::Side::Side(BrowserWindowInterface* browser)
    : browser(browser), model(browser->GetTabStripModel()), downloads(Downloads::For(browser->GetProfile())), extensions(browser) {
  SearchEngines::For(browser->GetProfile());
}
CraView::Side::~Side() = default;

bool CraView::IsOwn(const std::string& folder) const {
  // An incognito window has the one profile.
  return browser_->GetProfile()->IsOffTheRecord() || FolderOf(browser_->GetProfile()) == folder;
}

CraView::Side* CraView::SideFor(const std::string& folder) {
  if (const auto found = sides_.find(folder); found != sides_.end()) {
    return found->second.get();
  }
  ProfileManager* profiles = g_browser_process->profile_manager();
  Profile* profile = profiles->GetProfileByPath(profiles->user_data_dir().AppendASCII(folder));
  if (!profile) {
    LoadProfile(folder);
    return nullptr;
  }
  StartBlocking(profile);
  BrowserWindowCreateParams params(*profile, /*from_user_gesture=*/false);
  params.omit_from_session_restore = true;
  params.should_trigger_session_restore = false;
  BrowserWindowInterface* browser = nullptr;
  {
    base::AutoReset<bool> making(&g_making_side, true);
    browser = CreateBrowserWindow(std::move(params));
  }
  if (!browser) {
    return nullptr;
  }
  Side* side = (sides_[folder] = std::make_unique<Side>(browser)).get();
  side->model->AddObserver(this);
  side->blank = AddPage(*side->model, "about:blank", /*show=*/true);
  HideFromExtensions(side->blank);
  return side;
}

void CraView::LoadProfile(const std::string& folder) {
  if (!loading_.insert(folder).second) {
    return;
  }
  ProfileManager* profiles = g_browser_process->profile_manager();
  profiles->CreateProfileAsync(profiles->user_data_dir().AppendASCII(folder),
                               base::BindOnce(
                                   [](base::WeakPtr<CraView> self, const std::string& folder, Profile* profile) {
                                     if (!profile) {
                                       LOG(ERROR) << "Cra: the profile " << folder << " can't be opened";
                                     } else if (self) {
                                       self->loading_.erase(folder);
                                       // Not from inside the profile manager's own call.
                                       base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
                                           FROM_HERE, base::BindOnce(&CraView::ShowShellTabs, self));
                                     }
                                   },
                                   weak_factory_.GetWeakPtr(), folder));
}

void CraView::NewIncognitoWindow(const std::string& folder) {
  ProfileManager* profiles = g_browser_process->profile_manager();
  profiles->CreateProfileAsync(profiles->user_data_dir().AppendASCII(folder), base::BindOnce([](Profile* profile) {
    if (!profile) {
      LOG(ERROR) << "Cra: no incognito window, its profile can't be opened";
      return;
    }
    // Not from inside the profile manager's own call.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([](base::WeakPtr<Profile> profile) {
      if (profile) {
        StartBlocking(profile.get());
        chrome::NewIncognitoWindow(profile.get());
      }
    }, profile->GetWeakPtr()));
  }));
}

void CraView::DropFindBars() {
  for (const auto& [folder, side] : sides_) {
    if (FindBarController* find = side->model ? FindBarController::From(side->browser) : nullptr) {
      find->DropFindBar();
    }
  }
}

void CraView::OnWidgetDestroying(views::Widget* widget) {
  // Their views are this one's neighbours, and may go before it.
  side_panels_.Clear();
  DropFindBars();
}

void CraView::CloseSides() {
  side_page_ = nullptr;
  side_panels_.Clear();
  for (auto& [folder, side] : std::exchange(sides_, {})) {
    if (!side->model) {
      continue;
    }
    side->model->RemoveObserver(this);
    std::erase_if(pages_, [&](const auto& page) { return side->model->GetIndexOfWebContents(page.first) != TabStripModel::kNoTab; });
    // This window may be going inside a call of Chrome's about all of them.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce([](base::WeakPtr<BrowserWindowInterface> browser) {
          if (browser) {
            browser->GetWindow()->Close();
          }
        }, side->browser->GetWeakPtr()));
  }
}

TabStripModel* CraView::StripOf(content::WebContents* contents) {
  if (model_ && model_->GetIndexOfWebContents(contents) != TabStripModel::kNoTab) {
    return model_;
  }
  for (const auto& [folder, side] : sides_) {
    if (side->model && side->model->GetIndexOfWebContents(contents) != TabStripModel::kNoTab) {
      return side->model;
    }
  }
  return nullptr;
}

// static
void CraView::OrderPages(const std::map<std::string, int>& ranks) {
  for (CraView* view : CraWindows()) {
    if (view->closing_ || !view->model_) {
      continue;
    }
    base::AutoReset<bool> showing(&view->showing_, true);
    const auto rank = [&](content::WebContents* contents) -> std::optional<int> {
      Page* page = view->PageFor(contents);
      const auto found = page ? ranks.find(page->id) : ranks.end();
      return found == ranks.end() ? std::nullopt : std::optional(found->second);
    };
    OrderTabs(*view->model_, view->blank_, rank);
    for (const auto& [folder, side] : view->sides_) {
      if (side->model && !side->browser->IsDeleteScheduled()) {
        OrderTabs(*side->model, side->blank, rank);
      }
    }
  }
}

bool CraView::IsBlank(content::WebContents* contents) const {
  return contents == blank_ || std::ranges::any_of(sides_, [&](const auto& side) { return side.second->blank == contents; });
}

content::WebContents* CraView::Shown() const {
  return side_page_ ? side_page_.get() : model_ ? model_->GetActiveWebContents() : nullptr;
}

// static
std::string CraView::ProfileFolder(Profile* profile) {
  return FolderOf(profile);
}

BrowserWindowInterface* CraView::BrowserOf(const std::string& folder) {
  if (IsOwn(folder)) {
    return model_ ? browser_.get() : nullptr;
  }
  const auto found = sides_.find(folder);
  return found != sides_.end() && found->second->model ? found->second->browser.get() : nullptr;
}

std::string CraView::ExtensionIcon(const std::string& id) {
  return ShownExtensions().Icon(id);
}

bool CraView::GivesKeys() {
  return !overlay_ && GetWidget() && GetWidget()->IsActive();
}

void CraView::FocusPage() {
  if (content::WebContents* page = GivesKeys() ? Shown() : nullptr; page && page != blank_) {
    page->Focus();
  }
}

BrowserWindowInterface* CraView::ShownBrowser() {
  for (const auto& [folder, side] : sides_) {
    if (side_page_ && side->model && side->model->GetIndexOfWebContents(side_page_) != TabStripModel::kNoTab) {
      return side->browser;
    }
  }
  return browser_;
}

Extensions& CraView::ShownExtensions() {
  BrowserWindowInterface* shown = ShownBrowser();
  for (const auto& [folder, side] : sides_) {
    if (side->browser == shown) {
      return side->extensions;
    }
  }
  return extensions_;
}

// static
CraView* CraView::FromInterface(content::WebContents* contents) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) { return view->web_contents() == contents; });
  return found == CraWindows().end() ? nullptr : *found;
}

// static
content::WebContents* CraView::AnyInterface() {
  const auto found = std::ranges::find_if(CraWindows(), [](CraView* view) { return view->web_contents() != nullptr; });
  return found == CraWindows().end() ? nullptr : (*found)->web_contents();
}

// static
bool CraView::TakesProfile(Profile* profile) {
  // An incognito window is of its space's profile; the others are of the one Cra started with.
  static const base::NoDestructor<std::string> own(FolderOf(profile));
  return profile->IsIncognitoProfile() || FolderOf(profile) == *own;
}

// static
std::string CraView::AnyOf(Profile* profile) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) {
    return view->browser_->GetProfile() == profile ||
           std::ranges::any_of(view->sides_, [&](const auto& side) { return side.second->model && side.second->model->profile() == profile; });
  });
  return found == CraWindows().end() ? "" : (*found)->window_;
}

// static
CraView* CraView::Showing(content::WebContents* contents) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) { return !view->TabOf(contents).empty(); });
  return found == CraWindows().end() ? nullptr : *found;
}

void CraView::Reveal(content::WebContents* contents) {
  // Chrome's own strip says nothing when the tab was its active one: another profile's, left for a page of this window's.
  if (const std::string id = TabOf(contents); !id.empty() && !showing_ && !closing_ && Shown() != contents) {
    Send(Json(base::DictValue().Set("do", "selectTab").Set("id", id).Set("on", true)));
  }
}

// static
std::string CraView::TabAnywhere(content::WebContents* contents) {
  for (CraView* view : CraWindows()) {
    if (std::string id = view->TabOf(contents); !id.empty()) {
      return id;
    }
  }
  return "";
}

// static
std::string CraView::WindowOf(content::WebContents* contents) {
  for (CraView* view : CraWindows()) {
    if (!view->TabOf(contents).empty()) {
      return view->window_;
    }
  }
  return "";
}

// static
void CraView::TellDownloadStarted(content::WebContents* contents) {
  for (CraView* view : CraWindows()) {
    if (view->TabOf(contents).empty() || !view->GetWidget() || view->GetWidget()->IsMinimized()) {
      continue;
    }
    gfx::Point at = display::Screen::Get()->GetCursorScreenPoint();
    views::View::ConvertPointFromScreen(view, &at);
    view->Send(Json(base::DictValue().Set("do", "downloadStarted").Set("x", at.x()).Set("y", at.y())));
    return;
  }
}

// static
content::WebContents* CraView::PageAnywhere(const std::string& id) {
  CraView* holder = Holding(id);
  return holder ? holder->ContentsOf(id) : nullptr;
}

// static
std::unique_ptr<content::WebContents> CraView::GiveBack(const std::string& id) {
  CraView* holder = Holding(id);
  std::unique_ptr<tabs::TabModel> tab = holder ? holder->Give(id) : nullptr;
  return tab ? tabs::TabModel::DestroyAndTakeWebContents(std::move(tab)) : nullptr;
}

// static
aura::Window* CraView::AnyWindow() {
  if (aura::Window* seen = SeenWindow()) {
    return seen;
  }
  const auto found = std::ranges::find_if(CraWindows(), [](CraView* view) { return !view->closing_ && view->GetWidget(); });
  return found == CraWindows().end() ? nullptr : (*found)->GetWidget()->GetNativeWindow();
}

CraView* CraView::Holding(const std::string& id) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) { return view->PageFor(id) != nullptr; });
  return found == CraWindows().end() ? nullptr : *found;
}

// static
std::vector<content::WebContents*> CraView::OpenPages() {
  std::vector<content::WebContents*> open;
  for (CraView* view : CraWindows()) {
    for (const auto& [contents, page] : view->pages_) {
      open.push_back(contents);
    }
  }
  return open;
}

// static
void CraView::OnShellOrder(const std::string& window, const std::string& json) {
  // For the engine itself, or a page wherever it is.
  if (window.empty()) {
    const std::optional<base::DictValue> told = base::JSONReader::ReadDict(json, base::JSON_PARSE_RFC);
    const base::DictValue* run = told ? told->FindDict("run") : nullptr;
    if (!run || !run->FindString("do") || RunBlocking(*run) || RunDefaultBrowser(*run) || RunInstallAnswer(*run) || RunImport(EngineProfile(), *run) ||
        RunMedia(*run) || RunFetch(*run) || RunEaselLive(*run) || RunHiddenPage(*run) || RunAgents(*run) || RunIcons(*run) || RunAppIcon(*run) || RunAppAnswer(*run) || RunPageAnswer(*run) || RunSecureDNS(*run) || RunDarkWebsites(*run) || RunLinkHandlers(*run) || RunMemory(*run) || RunWebApps(*run) || RunWatchedPages(*run) || RunTranslator(*run) || RunProfileExtensions(*run) ||
        RunGlobalKey(*run) || RunSystemWatch(*run) || RunTaskbar(*run) || RunPerfWatch(*run)) {
      return;
    }
    if (*run->FindString("do") == "pictureTucks") {
      SetPictureTucks(run->FindInt("n") == 1);
      return;
    }
    if (*run->FindString("do") == "orderPages") {
      std::map<std::string, int> ranks;
      const std::string* ids = run->FindString("text");
      for (const std::string& id : base::SplitString(ids ? *ids : "", "\n", base::TRIM_WHITESPACE, base::SPLIT_WANT_NONEMPTY)) {
        ranks.emplace(id, static_cast<int>(ranks.size()));
      }
      // Chromium stops at a strip changed in the middle of another change to it.
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&CraView::OrderPages, std::move(ranks)));
      return;
    }
    if (*run->FindString("do") == "smallWindowNames") {
      g_small_windows_named = true;
      return;
    }
    const bool restarts = *run->FindString("do") == "restart";
    if (restarts || *run->FindString("do") == "quit") {
      if (restarts) {
        // Chrome opens itself again once it has ended (browser_shutdown.cc), in the language Cra has then.
        g_browser_process->local_state()->SetBoolean(prefs::kRestartLastSessionOnShutdown, true);
        base::CommandLine::ForCurrentProcess()->RemoveSwitch(switches::kLang);
      }
      // Cra has asked, also about downloads: Chrome would ask again.
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([] {
        DownloadCoreService::CancelAllDownloads(DownloadCoreService::CancelDownloadsTrigger::kShutdown);
        // Not AttemptUserExit: there each window closes as if by hand, and only the last would come back.
        chrome::AttemptExit();
      }));
      return;
    }
    const std::string* id = run->FindString("id");
    if (CraView* view = id ? Holding(*id) : nullptr) {
      content::WebContents* contents = view->PageFor(*id)->web_contents();
      if (!RunPicture(contents, *id, *run) && !RunPageOrder(contents, *id, *run) && !RunPlayer(contents, *id, *run) &&
          !RunSharing(contents, *id, *run) && !RunSleep(contents, *id, *run) && !RunTranslation(contents, *id, *run) && !RunWebAppOrder(contents, *id, *run)) {
        RunOnPage(contents, *id, *run);
      }
    }
    return;
  }
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) { return view->window_ == window; });
  if (found != CraWindows().end()) {
    (*found)->RunOrder(json);
  }
}

// static
void CraView::OnShellStates() {
  std::vector<base::WeakPtr<CraView>> views;
  for (CraView* view : CraWindows()) {
    views.push_back(view->weak_factory_.GetWeakPtr());
  }
  for (const auto& view : views) {
    if (view) {
      view->TellInterface();
      view->ShowTabs();
    }
  }
  // A page one window no longer lists may have gone to another just now.
  for (const auto& view : views) {
    if (view) {
      view->CloseGone();
    }
  }
}

bool CraView::Send(const std::string& json) {
  return ShellLibrary::Get().Send(window_, json);
}

std::optional<base::DictValue> CraView::ShellState() const {
  return base::JSONReader::ReadDict(ShellLibrary::Get().state(window_), base::JSON_PARSE_RFC);
}

void CraView::AddedToWidget() {
  WebView::AddedToWidget();
  widget_.Observe(GetWidget());
#if BUILDFLAG(IS_LINUX)
  // The window was made, and named as any other, before it was known to be a Little Window; it isn't on the screen yet.
  if (const char* name = g_window_name(browser_)) {
    auto* host = static_cast<aura::WindowTreeHostPlatform*>(GetWidget()->GetNativeWindow()->GetHost());
    host->platform_window()->SetWindowClass(name, shell_integration_linux::GetProgramClassClass(), name);
  }
#endif
  if (fixed_) {
    GetWidget()->widget_delegate()->SetCanResize(false);
    GetWidget()->widget_delegate()->SetCanMaximize(false);
  }
  if (!grows_.empty()) {
    growth_ = Growth::Of(GetWidget(), std::exchange(grows_, {}));
  }
  glass_ = std::make_unique<Glass>(GetWidget(), base::BindRepeating(&CraView::TellWindow, base::Unretained(this)));
  active_ = GetWidget()->IsActive();
  keyboard_ = std::make_unique<Keyboard>(this);
  if (web_contents()) {
    keyboard_->Follow(web_contents()->GetPrimaryMainFrame()->GetRenderWidgetHost());
  }
  PutAppIcon(GetWidget());
  covered_ = std::make_unique<Covered>(GetWidget()->GetNativeWindow(), base::BindRepeating([](CraView* view, bool covered) {
    if (!view->closing_) {
      view->Send(Json(base::DictValue().Set("do", "windowCovered").Set("on", covered)));
    }
  }, base::Unretained(this)));
  TellFrame();
#if BUILDFLAG(IS_LINUX)
  const bool floats = ui::OzonePlatform::GetInstance()->GetPlatformProperties().supports_global_screen_coordinates;
#else
  const bool floats = true;
#endif
  Send(Json(base::DictValue().Set("do", "windowMade").Set("on", floats)));
}

bool CraView::FillsScreen() const {
  return browser_ && ExclusiveAccessManager::From(browser_)->fullscreen_controller()->IsFullscreenForBrowser();
}

bool CraView::WindowFillsScreen() const {
  // Another profile's page took it through its own browser, not this one.
  return FillsScreen() && !ExclusiveAccessManager::From(browser_)->fullscreen_controller()->IsTabFullscreen() && !(side_page_ && side_page_->IsFullscreen());
}

bool CraView::PageFillsScreen() const {
  return GetWidget() && GetWidget()->IsFullscreen() && !WindowFillsScreen();
}

void CraView::RemovedFromWidget() {
  DropFindBars();
  covered_.reset();
  glass_.reset();
  growth_.reset();
  widget_.Reset();
  keyboard_.reset();
  frame_timer_.Stop();
  FollowPointer(false);
  WebView::RemovedFromWidget();
}

void CraView::OnWidgetActivationChanged(views::Widget* widget, bool active) {
  if (closing_) {
    return;
  }
  active_ = active;
  TellWindow();
  if (active) {
    Send(R"({"do":"activateWindow"})");
    // Chrome gives the keyboard to its tab's page as the window comes up.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&CraView::TakeKeysOfBlank, weak_factory_.GetWeakPtr()));
  } else {
    Send(R"({"do":"deactivateWindow"})");
    Send(R"({"do":"pointerAway"})");
    if (CraWindows().size() > 1) {
      TakeAways();
    }
  }
}

void CraView::OnWidgetBoundsChanged(views::Widget* widget, const gfx::Rect& bounds) {
  TellFrame();
  TellWindow();
  // A page that fills the screen is over a Peek's card and buttons.
  if (!peek_.empty()) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&CraView::Stack, weak_factory_.GetWeakPtr()));
  }
}

void CraView::TellFrame() {
  // Once it rests: a window being dragged moves on every frame.
  frame_timer_.Start(FROM_HERE, base::Milliseconds(300), base::BindOnce(
      [](CraView* self) {
        views::Widget* widget = self->GetWidget();
        if (!widget || self->closing_ || widget->IsMinimized()) {
          return;
        }
#if BUILDFLAG(IS_WIN)
        PutSurfaceBack(widget);
#endif
        if (widget->IsFullscreen()) {
          // Not a page's own.
          if (self->FillsScreen()) {
            self->Send(R"({"do":"windowFrame","on":true})");
          }
          return;
        }
        gfx::Rect at = widget->GetRestoredBounds();
#if BUILDFLAG(IS_LINUX)
        // Where the desktop is asked for a size it is one without the shadow, whatever state it says the window is in.
        if (g_small_windows_named && self->little_ && !ui::OzonePlatform::GetInstance()->GetPlatformProperties().supports_global_screen_coordinates) {
          at = self->GetBoundsInScreen();
        }
#endif
        const gfx::Rect room = display::Screen::Get()->GetDisplayNearestWindow(widget->GetNativeWindow()).work_area();
        self->Send(Json(base::DictValue()
                            .Set("do", "windowFrame")
                            .Set("x", at.x())
                            .Set("y", at.y())
                            .Set("width", at.width())
                            .Set("height", at.height())
                            .Set("screen", base::ListValue().Append(room.x()).Append(room.y()).Append(room.width()).Append(room.height()))));
      },
      base::Unretained(this)));
}

void CraView::SetInterface(Interface interface) {
  interface_ = std::move(interface);
  wheels_.reset();
  if (interface_) {
    wheels_ = std::make_unique<Wheels>(web_contents()->GetPrimaryMainFrame()->GetRenderWidgetHost(),
                                       base::BindRepeating(interface_, "onWheel"));
    if (keyboard_) {
      keyboard_->Follow(web_contents()->GetPrimaryMainFrame()->GetRenderWidgetHost());
    }
    interface_.Run("onState", ShellLibrary::Get().state(window_));
    told_window_.clear();
#if BUILDFLAG(IS_LINUX)
    system_buttons_ = SystemButtons::Get().Follow(base::BindRepeating([](CraView* self, const std::string& json) {
      if (self->interface_ && !self->closing_) {
        self->interface_.Run("onButtons", json);
      }
    }, base::Unretained(this)));
#endif
    TellWindow();
    if (growth_) {
      growth_->Start();
    }
  }
}

void CraView::TellWindow() {
  // The buttons are made before they are kept.
  if (!interface_ || !buttons_ || !GetWidget() || closing_) {
    return;
  }
#if BUILDFLAG(IS_LINUX)
  if (const ui::Compositor* compositor = GetWidget()->GetCompositor()) {
    SystemButtons::Get().Draw(compositor->device_scale_factor());
  }
#endif
  std::string json = Json(base::DictValue()
                              .Set("active", active_)
                              .Set("maximized", GetWidget()->IsMaximized())
                              .Set("behind", glass_ ? glass_->Behind() : "opaque")
                              .Set("blurs", PageBlurs::Can())
                              .Set("carries", CanHideDragPicture())
                              .Set("hovered", buttons_->Hovered())
                              .Set("pressed", buttons_->Pressed()));
  if (json != told_window_) {
    told_window_ = json;
    interface_.Run("onWindow", json);
  }
}

void CraView::OnInterfaceMessage(const std::string& json) {
  std::optional<base::DictValue> command = base::JSONReader::ReadDict(json, base::JSON_PARSE_RFC);
  const std::string* verb = command ? command->FindString("do") : nullptr;
  if (!verb || !model_) {
    return;
  }
  if (*verb == "ready") {
    return;
  }
  if (*verb == "pageBounds") {
    const auto number = [&](std::string_view key) { return command->FindDouble(key).value_or(0); };
    page_bounds_ = gfx::ToEnclosedRect(gfx::RectF(number("x"), number("y"), number("width"), number("height")));
    panes_.set_corner(static_cast<float>(command->FindDouble("corner").value_or(Panes::kCorner)));
    Relayout();
  } else if (*verb == "peekPlace") {
    const std::string* id = command->FindString("id");
    if (const std::vector<gfx::Rect> at = ReadRects(*command, "at"); id && *id == peek_ && !peek_.empty() && at.size() == 1) {
      const bool moved = peek_bounds_ != at.front();
      peek_bounds_ = at.front();
      peek_seen_ = command->FindBool("on").value_or(false);
      PutPages();
      Stack();
      if (moved) {
        Relayout();
      }
    }
  } else if (*verb == "peekTug") {
    if (const std::vector<gfx::Rect> at = ReadRects(*command, "at"); at.size() == 1) {
      peek_card_ = at.front();
      peek_tug_ = static_cast<float>(command->FindDouble("x").value_or(0));
      peek_size_ = static_cast<float>(command->FindDouble("y").value_or(1));
      PutPages();
    }
  } else if (*verb == "pageScale") {
    page_scale_ = gfx::Vector2dF(command->FindDouble("x").value_or(1), command->FindDouble("y").value_or(1));
    PutPages();
  } else if (*verb == "overlay") {
    SetOverlay(command->FindBool("on").value_or(false));
  } else if (*verb == "notice") {
    SetNotice(ReadRects(*command, "at"));
  } else if (*verb == "carry") {
    Carry(command->FindBool("on").value_or(false));
  } else if (*verb == "dragFrom") {
    // The card a file about to be dragged is on, which goes along with the pointer.
    const std::vector<gfx::Rect> at = ReadRects(*command, "at");
    drag_from_ = at.empty() ? gfx::Rect() : at.front();
    drag_from_corner_ = command->FindInt("corner").value_or(0);
  } else if (*verb == "drag") {
    drags_ = ReadRects(*command, "at");
    controls_ = ReadRects(*command, "but");
    drags_over_ = command->FindBool("over").value_or(false);
  } else if (*verb == "glass") {
    if (glass_) {
      ShapeGlass();
      glass_->Show(command->FindBool("on").value_or(false), command->FindBool("dark").value_or(false));
    }
  } else if (*verb == "glassPanels") {
    std::vector<float> corners;
    if (const base::ListValue* list = command->FindList("corners")) {
      for (const base::Value& corner : *list) {
        corners.push_back(static_cast<float>(corner.GetIfDouble().value_or(0)));
      }
    }
    page_blurs_.Show(this, ReadRects(*command, "at"), corners);
    Stack();
    Relayout();
  } else if (*verb == "windowButtons") {
    std::vector<std::string> names;
    if (const base::ListValue* list = command->FindList("names")) {
      for (const base::Value& name : *list) {
        names.push_back(name.is_string() ? name.GetString() : "");
      }
    }
    buttons_->Place(ReadRects(*command, "at"), names);
  } else if (*verb == "dropFiles") {
    // Files let go on the sidebar: the shell makes a tab of the first it can show, as the Mac's.
    const std::string* id = command->FindString("id");
    for (const GURL& file : std::exchange(dragged_, {})) {
      if (Send(Json(base::DictValue().Set("do", "dropLink").Set("id", id ? *id : "").Set("n", command->FindInt("n").value_or(0)).Set("path", file.spec())))) {
        break;
      }
    }
  } else if (*verb == "captureDrawn") {
    // The interface put a picture together: the engine keeps it, and the shell says what for.
    const std::string* png = command->FindString("text");
    const std::string* what = command->FindString("title");
    const int n = command->FindInt("n").value_or(0);
    const bool drawn = png && ReplaceCapture(n, *png);
    Send(Json(base::DictValue().Set("do", "captureDrawn").Set("n", n).Set("title", what ? *what : "").Set("on", drawn)));
  } else if (*verb == "sites") {
    const std::vector<gfx::Rect> at = ReadRects(*command, "at");
    sites_ = at.empty() ? gfx::Rect() : at.front();
  } else if (*verb == "sidePanelPlace") {
    const std::vector<gfx::Rect> at = ReadRects(*command, "at");
    const base::ListValue* round = command->FindList("corners");
    const auto corner = [&](size_t i) { return round && round->size() == 4 ? static_cast<float>((*round)[i].GetIfDouble().value_or(0)) : 0.f; };
    side_panels_.Place(at.size() == 1 ? std::optional(at.front()) : std::nullopt, gfx::RoundedCornersF(corner(0), corner(1), corner(2), corner(3)));
    Stack();
    Relayout();
  } else if (*verb == "popupAt") {
    const std::vector<gfx::Rect> at = ReadRects(*command, "at");
    pressed_ = at.empty() ? gfx::Rect() : at.front();
  } else if (*verb == "key") {
    ShellLibrary::Get().Key(window_, command->FindInt("code").value_or(0), command->FindInt("modifiers").value_or(0),
                            /*phase=*/command->FindBool("up").value_or(false) ? 3 : 2);
  } else if (*verb == "zoomWindow") {
    chrome::ExecuteCommand(browser_, GetWidget()->IsMaximized() ? IDC_RESTORE_WINDOW : IDC_MAXIMIZE_WINDOW);
  } else if (const auto chrome_command = kEngineCommands.find(*verb); chrome_command != kEngineCommands.end()) {
    chrome::ExecuteCommand(verb->ends_with("Window") ? browser_.get() : ShownBrowser(), chrome_command->second);
  } else if (!Send(json)) {
    LOG(WARNING) << "Cra: the shell refused " << *verb;
  }
}

void CraView::TellDrag(const std::string& what) {
  if (interface_) {
    interface_.Run("onDrag", what);
  }
}

void CraView::Carry(bool on) {
  if (!CanHideDragPicture()) {
    return;
  }
  if (on) {
    g_carrier = this;
    if (!ShowDragPicture(false)) {
      // Else there would be two.
      TellDrag(R"({"stays":true})");
    }
  } else if (g_carrier == this) {
    // Another window of Yor's may be next, and says so in a moment.
    g_carrier = nullptr;
    const auto back = [] {
      if (!g_carrier) {
        ShowDragPicture(true);
      }
    };
    base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(back), base::Milliseconds(30));
  }
}

void CraView::DragFileFrom(const base::FilePath& file) {
  content::WebContents* interface = web_contents();
  content::RenderWidgetHostView* view = interface ? interface->GetRenderWidgetHostView() : nullptr;
  if (!view) {
    return;
  }
  const gfx::Rect from = std::exchange(drag_from_, gfx::Rect());
  const gfx::Vector2d offset = display::Screen::Get()->GetCursorScreenPoint() - from.origin() - interface->GetContainerBounds().OffsetFromOrigin();
  const auto drag = [](base::WeakPtr<content::WebContents> interface, const base::FilePath& file, const gfx::Vector2d& offset, int corner, float scale,
                       const content::CopyFromSurfaceResult& result) {
    // Let go meanwhile, there is no drag.
    if (!interface || !aura::Env::GetInstance()->IsMouseButtonDown()) {
      return;
    }
    gfx::ImageSkia picture;
    if (result.has_value() && !result->bitmap.drawsNothing()) {
      picture = gfx::ImageSkiaOperations::CreateImageWithRoundRectClip(corner, gfx::ImageSkia::CreateFromBitmap(result->bitmap, scale));
    }
    DragFile(interface->GetNativeView(), file, picture, offset);
  };
  auto then = base::BindPostTaskToCurrentDefault(base::BindOnce(drag, interface->GetWeakPtr(), file, offset, drag_from_corner_, view->GetDeviceScaleFactor()));
  if (from.IsEmpty()) {
    // Not inside the shell's answer: the drag runs until the file is let go.
    std::move(then).Run(base::unexpected(content::CopyFromSurfaceError::kUnknown));
  } else {
    view->CopyFromSurface(from, gfx::Size(), base::Milliseconds(200), std::move(then));
  }
}

// static
bool CraView::CanDragEnter(content::WebContents* source, const content::DropData& data, blink::DragOperationsMask operations_allowed) {
  dragged_.clear();
  for (const ui::FileInfo& file : data.filenames) {
    dragged_.push_back(net::FilePathToFileURL(file.path));
  }
  return true;
}

scoped_refptr<base::RefCountedMemory> CraView::Picture(const std::string& id) {
  CraView* view = Holding(id);
  return view ? view->PageFor(id)->picture : nullptr;
}

// static
scoped_refptr<base::RefCountedMemory> CraView::Away(const std::string& id) {
  for (CraView* view : CraWindows()) {
    if (id.starts_with(view->window_ + "/")) {
      const auto found = view->aways_.find(id.substr(view->window_.size() + 1));
      return found == view->aways_.end() ? nullptr : found->second;
    }
  }
  return nullptr;
}

void CraView::TakeAways() {
  for (const auto& [contents, page] : pages_) {
    content::RenderWidgetHostView* view = contents->GetRenderWidgetHostView();
    if (page->id.empty() || (contents != model_->GetActiveWebContents() && !panes_.Hosts(contents)) || !view ||
        !view->IsSurfaceAvailableForCopy()) {
      continue;
    }
    view->CopyFromSurface(gfx::Rect(), gfx::Size(), base::Seconds(1),
                          base::BindPostTaskToCurrentDefault(base::BindOnce(
                              [](base::WeakPtr<CraView> self, const std::string& id, const content::CopyFromSurfaceResult& result) {
                                if (self && result.has_value()) {
                                  self->aways_[id] = Jpeg(result->bitmap);
                                }
                              },
                              weak_factory_.GetWeakPtr(), page->id)));
  }
}

void CraView::TakePictures() {
  for (const auto& [contents, page] : pages_) {
    if (!page->id.empty() && (contents == model_->GetActiveWebContents() || panes_.Hosts(contents))) {
      TakePicture(*page);
    }
  }
}

void CraView::TakePicture(Page& page) {
  content::RenderWidgetHostView* view = page.web_contents()->GetRenderWidgetHostView();
  if (!view || !view->IsSurfaceAvailableForCopy()) {
    return;
  }
  // The card's 158 × 105, twice for a sharp screen, from the page's top.
  const gfx::Size size = view->GetViewBounds().size();
  const gfx::Rect top(0, 0, size.width(), std::min(size.height(), size.width() * 105 / 158));
  if (top.IsEmpty()) {
    return;
  }
  view->CopyFromSurface(top, gfx::Size(316, std::max(1, 316 * top.height() / top.width())), base::Seconds(1),
                        // Its answer may come on another sequence.
                        base::BindPostTaskToCurrentDefault(base::BindOnce(
                            [](base::WeakPtr<CraView> self, const std::string& id, const content::CopyFromSurfaceResult& result) {
                              Page* page = self ? self->PageFor(id) : nullptr;
                              if (!page || !result.has_value()) {
                                return;
                              }
                              if (scoped_refptr<base::RefCountedMemory> picture = Jpeg(result->bitmap)) {
                                page->picture = std::move(picture);
                              }
                            },
                            weak_factory_.GetWeakPtr(), page.id)));
}

bool CraView::OnKey(const input::NativeWebKeyboardEvent& event, bool unhandled) {
  key_waits_ = false;
  using blink::WebInputEvent;
  if (event.GetType() != WebInputEvent::Type::kRawKeyDown) {
    return false;
  }
  // Escape leaves a page's full screen before anything of Cra's.
  if (event.windows_key_code == ui::VKEY_ESCAPE && Shown() && Shown()->IsFullscreen()) {
    // The shell counts them while the page holds the keyboard (KeyboardLockEscape).
    return !unhandled && !(event.GetModifiers() & WebInputEvent::kIsAutoRepeat) &&
           ShellLibrary::Get().Send(window_, R"({"do":"fullscreenEscape"})");
  }
  const int modifiers = event.GetModifiers();
  bool alt_graph = (modifiers & WebInputEvent::kAltGrKey) != 0, both = false;
#if BUILDFLAG(IS_WIN)
  // Windows has Ctrl+Alt be AltGr too, for a key that makes a character with it: only the right Alt is AltGr.
  both = alt_graph && !ui::win::IsAltRightPressed();
  alt_graph = alt_graph && !both;
#endif
  const std::optional<int> pressed =
      ShellModifiers({.code = event.windows_key_code,
                      .ctrl = both || (modifiers & WebInputEvent::kControlKey) != 0,
                      .shift = (modifiers & WebInputEvent::kShiftKey) != 0,
                      .alt = both || (modifiers & WebInputEvent::kAltKey) != 0,
                      .meta = (modifiers & WebInputEvent::kMetaKey) != 0,
                      .alt_graph = alt_graph,
                      .repeat = (modifiers & WebInputEvent::kIsAutoRepeat) != 0});
  // Ctrl+Z with nothing left to undo stays the text field's: elsewhere it brings back the tab closed last.
  if (pressed == 1 && unhandled && event.windows_key_code == ui::VKEY_Z && Shown() && Shown()->IsFocusedElementEditable()) {
    return false;
  }
  if (pressed && !unhandled && event.windows_key_code == ui::VKEY_TAB && (*pressed & 3) && model_) {
    TakePictures();
  }
  const int in_field = Shown() && Shown()->IsFocusedElementEditable() ? 16 : 0;
  const int taken = pressed ? ShellLibrary::Get().Key(window_, event.windows_key_code, *pressed | in_field, unhandled ? 1 : 0) : 0;
  key_waits_ = taken == 2;
  return taken == 1;
}

content::WebContents* CraView::TypedIn() {
  for (content::WebContents* contents : {web_contents(), Shown()}) {
    content::RenderWidgetHostView* view = contents ? contents->GetRenderWidgetHostView() : nullptr;
    if (view && view->HasFocus() && contents->IsFocusedElementEditable()) {
      return contents;
    }
  }
  return nullptr;
}

void CraView::ReadClipboard(bool pressed) {
  ui::Clipboard::GetForCurrentThread()->ReadText(
      ui::ClipboardBuffer::kCopyPaste, std::nullopt,
      base::BindOnce(
          [](base::WeakPtr<CraView> view, bool typing, std::u16string text) {
            if (view) {
              view->Send(Json(base::DictValue().Set("do", "clipboard").Set("text", base::UTF16ToUTF8(text)).Set("on", typing)));
            }
          },
          weak_factory_.GetWeakPtr(), pressed && TypedIn() != nullptr));
}

FramePart CraView::PartAt(const gfx::Point& point) const {
  return FrameAt(point, drags_, controls_, buttons_->places(), overlay_ && !drags_over_, GetWidget() && GetWidget()->IsFullscreen());
}

void CraView::RunOrder(const std::string& json) {
  std::optional<base::DictValue> told = base::JSONReader::ReadDict(json, base::JSON_PARSE_RFC);
  const base::DictValue* run = told ? told->FindDict("run") : nullptr;
  const std::string* verb = run ? run->FindString("do") : nullptr;
  if (!verb || !model_ || closing_) {
    return;
  }
  const std::string* named = run->FindString("id");
  const std::string id = named ? *named : "";
  const std::string* text = run->FindString("text");
  // Two windows can list a tab; its page is in one.
  if (CraView* holder = Holding(id); holder && holder != this) {
    if (*verb != "load") {
      holder->RunOrder(json);
    }
    return;
  }
  if (*verb == "activateWindow") {
    if (GetWidget()->IsMinimized()) {
      GetWidget()->Restore();
    }
    GetWidget()->Activate();
  } else if (*verb == "placeWindow" && text) {
    // The card grows into its Little Window.
    if (const std::optional<std::array<int, 4>> at = ReadPlace(*text)) {
      minimum_ = kLittleMinimum;
      GetWidget()->OnSizeConstraintsChanged();
      GetWidget()->SetBounds(gfx::Rect((*at)[0], (*at)[1], (*at)[2], (*at)[3]));
    }
  } else if (*verb == "fadeWindow") {
#if BUILDFLAG(IS_WIN)
    // A browser window there is opaque: it would fade to black.
    CloseWindow();
#else
    Fade(base::TimeTicks::Now(), base::Milliseconds(run->FindInt("n").value_or(0)));
#endif
  } else if (*verb == "closePopup") {
    ClosePopup();
  } else if (*verb == "closeWindowOnceGiven") {
    closes_once_given_ = true;
    // The other window may have gone in the meantime.
    base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(
        FROM_HERE, base::BindOnce(&CraView::CloseWindow, weak_factory_.GetWeakPtr()), base::Seconds(3));
  } else if (*verb == "copy" && text) {
    ui::ScopedClipboardWriter(ui::ClipboardBuffer::kCopyPaste).WriteText(base::UTF8ToUTF16(*text));
  } else if (*verb == "readClipboard") {
    ReadClipboard(run->FindInt("n").value_or(0) == 1);
  } else if (*verb == "paste") {
    // 1: on an easel, which the interface draws; it reads the clipboard as the paste comes.
    if (content::WebContents* typed = run->FindInt("n") == 1 ? web_contents() : TypedIn()) {
      typed->Paste();
    }
  } else if (*verb == "editPage" && text) {
    // The Edit menu's: the menu had the keyboard, so the page has it back first.
    static constexpr auto kEdits = base::MakeFixedFlatMap<std::string_view, void (content::WebContents::*)()>({
        {"copy", &content::WebContents::Copy},
        {"cut", &content::WebContents::Cut},
        {"delete", &content::WebContents::Delete},
        {"paste", &content::WebContents::Paste},
        {"pasteAndMatchStyle", &content::WebContents::PasteAndMatchStyle},
        {"redo", &content::WebContents::Redo},
        {"selectAll", &content::WebContents::SelectAll},
        {"undo", &content::WebContents::Undo},
    });
    content::WebContents* page = run->FindInt("n") == 1 ? web_contents() : Shown();
    if (const auto edit = kEdits.find(*text); page && edit != kEdits.end()) {
      page->Focus();
      (page->*edit->second)();
    }
  } else if (*verb == "fillScreen") {
    // Once Chrome has shown the window.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
        [](base::WeakPtr<CraView> view) {
          if (view && view->browser_ && !view->closing_ && !view->GetWidget()->IsFullscreen()) {
            chrome::ToggleFullscreenMode(view->browser_, /*user_initiated=*/false);
          }
        },
        weak_factory_.GetWeakPtr()));
  } else if (*verb == "stayOnTop") {
    GetWidget()->SetZOrderLevel(run->FindInt("n").value_or(0) == 1 ? ui::ZOrderLevel::kFloatingWindow : ui::ZOrderLevel::kNormal);
  } else if (const std::string* name = run->FindString("title"); *verb == "saveFile" && text && name) {
    // 1: and shows it in its folder; 2: `text` is base64.
    const int how = run->FindInt("n").value_or(0);
    std::string bytes = *text;
    if (!(how & 2) || base::Base64Decode(*text, &bytes)) {
      SaveFile(model_->profile(), GetWidget()->GetNativeWindow(), *name, std::move(bytes), how & 1);
    }
  } else if (*verb == "dragFile" && text) {
    DragFileFrom(PathFromShell(*text));
  } else if (*verb == "pickFile") {
    PickFile(model_->profile(), GetWidget()->GetNativeWindow(),
             base::BindOnce(
                 [](base::WeakPtr<CraView> view, const base::FilePath& file) {
                   if (view) {
                     view->Send(base::WriteJson(base::DictValue().Set("do", "filePicked").Set("path", PathToShell(file))).value_or("{}"));
                   }
                 },
                 weak_factory_.GetWeakPtr()));
  } else if (const std::string* what = run->FindString("title"); *verb == "pickFolder" && text && what) {
    PickFolder(model_->profile(), GetWidget()->GetNativeWindow(), *text,
               base::BindOnce(
                   [](base::WeakPtr<CraView> view, const std::string& what, const base::FilePath& folder) {
                     if (view) {
                       view->Send(base::WriteJson(base::DictValue().Set("do", "folderPicked").Set("title", what).Set("path", PathToShell(folder))).value_or("{}"));
                     }
                   },
                   weak_factory_.GetWeakPtr(), *what));
  } else if (RunExtensionPicks(*run, GetWidget()->GetNativeWindow())) {
  } else if (*verb == "unload") {
    Unload(id);
  } else if (*verb == "leavePage") {
    AskToLeave(id);
  } else if (RunCapture(id.empty() ? nullptr : ContentsOf(id), window_, model_->profile(), GetWidget()->GetNativeWindow(), *run)) {
  } else if (*verb == "mail" && text) {
    // Share…'s new message, in the program for it.
    if (const GURL mail(*text); mail.SchemeIs(url::kMailToScheme)) {
      platform_util::OpenExternal(mail);
    }
  } else if (*verb == "sharePage" && text) {
    SharePage(Shown(), run->FindString("title") ? *run->FindString("title") : "", GURL(*text));
  } else if (RunPageOrder(ContentsOf(id), id, *run)) {
  } else if (*verb == "peekState" && text) {
    peek_states_[id] = {*text, run->FindInt("n").value_or(0)};
  } else if (*verb == "peekSource" && text) {
    peek_tabs_[id] = *text;
    // Once the shell is done with what opened it.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&CraView::LookForPeek, weak_factory_.GetWeakPtr(), id, run->FindInt("n").value_or(0) == 1));
  } else if (*verb == "peekScript" && text) {
    // PeekSource.wait.
    AskUnderPeek(id, *text, base::Milliseconds(90),
                 base::BindOnce(
                     [](base::WeakPtr<CraView> self, const std::string& id, std::optional<std::string> answer) {
                       if (self && !self->closing_) {
                         base::DictValue told;
                         told.Set("do", "peekFound");
                         told.Set("id", id);
                         if (answer) {
                           told.Set("title", *answer);
                         }
                         self->Send(Json(told));
                       }
                     },
                     weak_factory_.GetWeakPtr(), id));
  } else if (*verb == "peekLeave" && text) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(&CraView::LeavePeek, weak_factory_.GetWeakPtr(), id, *text));
  } else if (*verb == "rename" && text) {
    // An expanded Peek's page is a tab's.
    if (Page* page = PageFor(id)) {
      page->Rename(*text);
    }
  } else if (*verb == "navigate" && text) {
    // A tab with no page yet loads its own address when it is shown.
    if (Page* page = PageFor(id)) {
      page->web_contents()->GetController().LoadURLWithParams(content::NavigationController::LoadURLParams(GURL(*text)));
    }
  } else if (*verb == "mutePage" || *verb == "unmutePage") {
    if (Page* page = PageFor(id)) {
      page->web_contents()->SetAudioMuted(*verb == "mutePage");
    }
  } else if (*verb == "allowPermission" || *verb == "denyPermission") {
    AnswerPermission(run->FindInt("n").value_or(0), *verb == "allowPermission");
  } else if (*verb == "searchHistory" && text) {
    SearchHistory(ShownBrowser()->GetProfile(), *text, run->FindInt("n").value_or(0),
                  base::BindOnce(
                      [](const std::string& window, const std::string& id, base::ListValue rows) {
                        ShellLibrary::Get().Send(
                            window, Json(base::DictValue().Set("do", "historyFound").Set("id", id).Set("rows", std::move(rows))));
                      },
                      window_, id));
  } else if (*verb == "networkPanel") {
    ToggleNetworkPanel(ContentsOf(id));
  } else if (*verb == "deleteHistory" && text) {
    DeleteHistoryURL(ShownBrowser()->GetProfile(), *text);
  } else if (*verb == "load") {
    const std::optional<base::DictValue> state = ShellState();
    const std::optional<Tabs> tabs = state ? ReadTabs(*state) : std::nullopt;
    if (tabs && tabs->urls.contains(id) && !PageFor(id)) {
      base::AutoReset<bool> showing(&showing_, true);
      // 1: nothing in it yet, for an agent that looks at its first load.
      AddTab(*tabs, id, /*empty=*/run->FindInt("n") == 1);
    }
  } else if (*verb == "newIncognitoWindow") {
    // The profile of the space it is opened from: its extensions, and which of them it allows in incognito.
    const std::string* folder = run->FindString("profile");
    NewIncognitoWindow(folder ? *folder : FolderOf(browser_->GetProfile()));
  } else if (!id.empty() && RunOn(ContentsOf(id), *verb)) {
  } else if (const auto command = kEngineCommands.find(*verb); command != kEngineCommands.end()) {
    // The page's own go to its browser; the window's are this one's.
    // At the last step, where Chrome has nothing to do, the zoom is said all the same.
    if (!chrome::ExecuteCommand(verb->ends_with("Window") ? browser_.get() : ShownBrowser(), command->second) && verb->contains("oom")) {
      TellZoom(Shown());
    }
  } else if (*verb == "clearData" && text) {
    if (Page* page = PageFor(id)) {
      ClearSiteData(page->web_contents(), *text);
    }
  } else if (*verb == "focusInterface") {
    lent_ = false;
    RequestFocus();
  } else if (*verb == "focusPage") {
    if (!ShowsBlank() && !overlay_ && GetWidget()->IsActive()) {
      Shown()->Focus();
    }
  } else if (const std::string* folder = run->FindString("title");
             text && SearchEngines::Run(*verb, folder ? *folder : "", *text, run->FindInt("n").value_or(0))) {
  } else if (!ShownExtensions().Run(*verb, text, run->FindString("title")) && !Downloads::RunIn(*downloads_, *verb, run->FindInt("n").value_or(0), text)) {
    LOG(WARNING) << "Cra: the engine can't " << *verb;
  }
}

void CraView::Fade(base::TimeTicks began, base::TimeDelta time) {
  if (closing_ || !GetWidget()) {
    return;
  }
  const double part = time.is_positive() ? (base::TimeTicks::Now() - began) / time : 1;
  if (part >= 1) {
    CloseWindow();
    return;
  }
  // NSAnimationContext's own curve.
  GetWidget()->SetOpacity(1 - static_cast<float>(gfx::Tween::CalculateValue(gfx::Tween::EASE_IN_OUT, part)));
  base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(
      FROM_HERE, base::BindOnce(&CraView::Fade, weak_factory_.GetWeakPtr(), began, time), base::Milliseconds(8));
}

void CraView::CloseWindow() {
  if (!closing_ && model_) {
    chrome::ExecuteCommand(browser_, IDC_CLOSE_WINDOW);
  }
}

views::View* CraView::PopupAnchor(bool* from_right) {
  // Under the button that was pressed, or the site controls; else ExtensionPopupCorner.inset from the window's corner, but for a
  // popover, whose arrow points at a button (ExtensionPopupCorner.hangsFromWindowCorner).
  const bool clicked = ShownExtensions().TakeClicked();
  const gfx::Rect pressed = std::exchange(pressed_, gfx::Rect());
  const gfx::Rect button = clicked && !pressed.IsEmpty() ? pressed : sites_;
  *from_right = (clicked || extension_look_.popover) && !button.IsEmpty();
  // With no icon to point at it opens as with the setting off (ExtensionPopupStyle.shown, #2434).
  popup_look_ = extension_look_;
  popup_look_.popover = popup_look_.popover && *from_right;
  popup_anchor_->SetBoundsRect(*from_right ? button : gfx::Rect(40, 9, 1, 1));
  return popup_anchor_;
}

views::View* CraView::BubbleAnchor() {
  bubble_anchor_->SetBoundsRect(gfx::Rect(std::max(0, width() - 24), 44, 1, 1));
  return bubble_anchor_;
}

std::string CraView::ActiveTab() {
  return Shown() ? TabOf(Shown()) : "";
}

bool CraView::ShowsBlank() const {
  return blank_ && Shown() == blank_;
}

void CraView::Relayout() {
  if (parent()) {
    parent()->InvalidateLayout();
  }
}

gfx::RoundedCornersF CraView::peek_corners() const {
  // PeekLayout.cornerRadius.
  constexpr float kCorner = 8;
  return peek_bar_ ? gfx::RoundedCornersF(0, 0, kCorner, kCorner) : gfx::RoundedCornersF(kCorner);
}

void CraView::ShapeGlass() {
  if (!glass_ || !parent()) {
    return;
  }
  const gfx::Rect window = ConvertRectToWidget(GetLocalBounds());
  gfx::Rect page = page_bounds_.value_or(gfx::Rect());
  page.Offset(window.OffsetFromOrigin());
  float corner = 0;
#if BUILDFLAG(IS_LINUX)
  // BrowserFrameViewLinux::GetRestoredCornerRadiusDip: the frame's own, where the window stands by itself.
  if (BrowserView* view = BrowserView::GetBrowserViewForBrowser(browser_); view && !GetWidget()->IsMaximized() && !view->browser_widget()->tiled()) {
    corner = ChromeLayoutProvider::Get()->GetCornerRadiusMetric(views::Emphasis::kHigh);
  }
#endif
  glass_->Shape(window, corner, page);
}

void CraView::PutPagesSoon() {
  ShapeGlass();
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&CraView::PutPages, weak_factory_.GetWeakPtr()));
}

void CraView::PutPages() {
  if (!parent() || !model_ || !page_bounds_ || !GetWidget()) {
    return;
  }
  const gfx::PointF centre = gfx::RectF(ConvertRectToWidget(*page_bounds_)).CenterPoint();
  const auto put = [&](ContentsWebView* view, bool peek) {
    if (!view || !view->layer()) {
      return;
    }
    // The page's layer is under its view's: hidden with it, but scaled alone. A view's own transform would lay the page out
    // at that size.
    view->layer()->SetOpacity(peek && !peek_seen_ ? 0 : 1);
    view->SetBackgroundVisible(peek || page_scale_ == kWhole);
    if (view->web_contents()) {
      aura::Window* window = view->web_contents()->GetNativeView();
      gfx::Transform standing = Standing(peek ? gfx::Vector2dF(peek_size_, peek_size_) : page_scale_,
                                         peek ? gfx::RectF(ConvertRectToWidget(peek_card_)).CenterPoint() : centre, window->bounds().origin());
      if (peek) {
        standing.PostTranslate(peek_tug_, 0);
      }
      if (window->transform() != standing) {
        window->SetTransform(standing);
      }
    }
  };
  for (views::View* child : parent()->children()) {
    if (auto* main = views::AsViewClass<MultiContentsView>(child)) {
      put(main->GetActiveContentsView(), !peek_.empty() && ActiveTab() == peek_);
    } else if (auto* pane = views::AsViewClass<ContentsWebView>(child)) {
      put(pane, !peek_.empty() && TabOf(pane->web_contents()) == peek_);
    } else if (child == panes_.ring()) {
      child->layer()->SetTransform(Standing(page_scale_, centre, child->bounds().origin()));
    }
  }
}

// static
bool CraView::OpensOutside(const GURL& url, bool from_page) {
  const auto found = std::ranges::find_if(CraWindows(), [](CraView* view) { return !view->closing_ && !view->browser_->GetProfile()->IsOffTheRecord(); });
  // A link that started Cra comes before the window's place is told, by which a Little Window finds its own.
  if (found != CraWindows().end() && (*found)->frame_timer_.IsRunning()) {
    (*found)->frame_timer_.FireNow();
  }
  return found != CraWindows().end() && (*found)->Send(Json(base::DictValue().Set("do", "outsideLink").Set("url", url.spec()).Set("on", from_page)));
}

// static
bool CraView::OpensPeek(content::WebContents* source, const GURL& url, const std::string& how, bool keeps_opener) {
  for (CraView* view : CraWindows()) {
    Page* page = view->PageFor(source);
    if (!page || page->id.empty() || view->closing_) {
      continue;
    }
    base::DictValue told;
    told.Set("do", "linkOpens");
    told.Set("id", page->id);
    told.Set("url", url.spec());
    told.Set("title", how);
    told.Set("n", page->held);
    told.Set("on", keeps_opener);
    told.Set("y", page->clicked.is_null() ? -1 : (base::TimeTicks::Now() - page->clicked).InSecondsF());
    if (view->Send(Json(told))) {
      // One click, one link.
      if (Page* still = view->PageFor(source)) {
        still->clicked = base::TimeTicks();
      }
      return true;
    }
    break;
  }
  DropLink();
  return false;
}

// static
bool CraView::StopsPopup(content::WebContents* source, const GURL& url) {
  const std::string tab = TabAnywhere(source);
  return !tab.empty() && ShellLibrary::Get().Send("", Json(base::DictValue()
                                                               .Set("do", "popupOpens")
                                                               .Set("url", url.spec())
                                                               .Set("path", source->GetLastCommittedURL().spec())));
}

// static
void CraView::EachWidget(base::FunctionRef<void(views::Widget*)> run) {
  for (CraView* view : CraWindows()) {
    if (views::Widget* widget = view->GetWidget(); widget && !view->closing_) {
      run(widget);
    }
  }
}

// static
aura::Window* CraView::SeenWindow() {
  for (CraView* view : CraWindows()) {
    const views::Widget* widget = view->GetWidget();
    if (view->closing_ || !widget || !widget->IsVisible() || widget->IsMinimized()) {
      continue;
    }
    aura::Window* window = widget->GetNativeWindow();
    const aura::Window::OcclusionState seen = window->GetOcclusionState();
    if (seen != aura::Window::OcclusionState::OCCLUDED && seen != aura::Window::OcclusionState::HIDDEN) {
      return window;
    }
  }
  return nullptr;
}

// static
scoped_refptr<base::RefCountedMemory> CraView::PeekPicture(const std::string& id) {
  const auto found = std::ranges::find_if(CraWindows(), [&](CraView* view) { return view->leaving_ == id; });
  return found == CraWindows().end() ? nullptr : (*found)->peek_picture_;
}

gfx::Rect CraView::UnderPeek(const std::string& id) {
  const auto tab = peek_tabs_.find(id);
  if (tab == peek_tabs_.end() || !page_bounds_ || !PageFor(tab->second)) {
    return gfx::Rect();
  }
  return panes_.PageAt(tab->second, *page_bounds_).value_or(gfx::Rect());
}

void CraView::LookForPeek(const std::string& id, bool reopened) {
  if (closing_ || !GetWidget()) {
    return;
  }
  gfx::Point at = display::Screen::Get()->GetCursorScreenPoint();
  views::View::ConvertPointFromScreen(this, &at);
  Page* under = PageFor(peek_tabs_[id]);
  const gfx::Rect room = reopened ? GetLocalBounds() : UnderPeek(id);
  const double age = under && !under->pressed.is_null() ? (base::TimeTicks::Now() - under->pressed).InSecondsF() : 1e6;
  Send(Json(base::DictValue()
                .Set("do", "peekFrom")
                .Set("id", id)
                .Set("x", room.x())
                .Set("y", room.y())
                .Set("width", room.width())
                .Set("height", room.height())
                .Set("screen", base::ListValue().Append(at.x()).Append(at.y()).Append(age))));
}

void CraView::AskUnderPeek(const std::string& id, const std::string& script, base::TimeDelta wait, base::OnceCallback<void(std::optional<std::string>)> done) {
  auto [answered, late] = base::SplitOnceCallback(std::move(done));
  Page* under = PageFor(peek_tabs_[id]);
  if (!under) {
    std::move(answered).Run(std::nullopt);
    return;
  }
  // Whichever comes first.
  auto once = base::MakeRefCounted<base::RefCountedData<bool>>(false);
  const auto first = [](scoped_refptr<base::RefCountedData<bool>> once, base::OnceCallback<void(std::optional<std::string>)> tell, std::optional<std::string> answer) {
    if (!std::exchange(once->data, true)) {
      std::move(tell).Run(std::move(answer));
    }
  };
  base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(first, once, std::move(late), std::nullopt), wait);
  // Cra's own world: the page can't stand in for the document's functions there.
  under->web_contents()->GetPrimaryMainFrame()->ExecuteJavaScriptInIsolatedWorld(
      base::UTF8ToUTF16("JSON.stringify(" + script + ")"),
      base::BindOnce([](base::OnceCallback<void(std::optional<std::string>)> tell,
                        base::Value value) { std::move(tell).Run(value.is_string() ? std::optional(value.GetString()) : std::nullopt); },
                     base::BindOnce(first, once, std::move(answered))),
      ISOLATED_WORLD_ID_CHROME_INTERNAL);
}

void CraView::LeavePeek(const std::string& id, const std::string& script) {
  Page* page = PageFor(id);
  leaving_ = id;
  leaving_answer_.reset();
  peek_picture_ = nullptr;
  leaving_waits_ = 2;
  const auto part = [](base::WeakPtr<CraView> self, const std::string& id) {
    if (self && self->leaving_ == id && --self->leaving_waits_ == 0) {
      self->PeekGoes();
    }
  };
  // The card goes 80 ms after it was closed, whatever is still missing.
  base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(
      [](base::WeakPtr<CraView> self, const std::string& id) {
        if (self && self->leaving_ == id && self->leaving_waits_ > 0) {
          self->leaving_waits_ = 0;
          self->PeekGoes();
        }
      }, weak_factory_.GetWeakPtr(), id), base::Milliseconds(80));
  AskUnderPeek(id, script, base::Milliseconds(80), base::BindOnce(
      [](base::WeakPtr<CraView> self, const std::string& id, std::optional<std::string> answer) {
        if (self && self->leaving_ == id) {
          self->leaving_answer_ = std::move(answer);
        }
      }, weak_factory_.GetWeakPtr(), id).Then(base::BindOnce(part, weak_factory_.GetWeakPtr(), id)));
  content::RenderWidgetHostView* view = page ? page->web_contents()->GetRenderWidgetHostView() : nullptr;
  if (!view || !view->IsSurfaceAvailableForCopy()) {
    part(weak_factory_.GetWeakPtr(), id);
    return;
  }
  view->CopyFromSurface(gfx::Rect(), gfx::Size(), base::Seconds(1), base::BindPostTaskToCurrentDefault(base::BindOnce(
      [](base::WeakPtr<CraView> self, const std::string& id, const content::CopyFromSurfaceResult& result) {
        if (self && self->leaving_ == id && result.has_value()) {
          self->peek_picture_ = Jpeg(result->bitmap);
        }
      }, weak_factory_.GetWeakPtr(), id).Then(base::BindOnce(part, weak_factory_.GetWeakPtr(), id))));
}

void CraView::PeekGoes() {
  const gfx::Rect room = UnderPeek(leaving_);
  base::DictValue told;
  told.Set("do", "peekGoes");
  told.Set("id", leaving_);
  told.Set("x", room.x());
  told.Set("y", room.y());
  told.Set("width", room.width());
  told.Set("height", room.height());
  if (leaving_answer_) {
    told.Set("title", *leaving_answer_);
  }
  if (!closing_) {
    Send(Json(told));
  }
}

void CraView::OnIsCapturingVideoChanged(content::WebContents* contents, bool capturing) {
  Page* page = PageFor(contents);
  if (page && !page->id.empty() && !closing_) {
    const bool on = MediaCaptureDevicesDispatcher::GetInstance()->GetMediaStreamCaptureIndicator()->IsCapturingUserMedia(contents);
    Send(Json(base::DictValue().Set("do", "pageCapturing").Set("id", page->id).Set("on", on)));
  }
}

void CraView::OnIsCapturingAudioChanged(content::WebContents* contents, bool capturing) {
  OnIsCapturingVideoChanged(contents, capturing);
}

void CraView::FocusPane(const std::string& id) {
  // The strip may be behind the shell (Panes::Busy), so the shell's word is what counts.
  if (id != shown_ && panes_.Find(id) && !closing_ && !showing_) {
    Send(Json(base::DictValue().Set("do", "selectTab").Set("id", id)));
  }
}

void CraView::Split(content::WebContents* from, const GURL& url) {
  base::DictValue told;
  if (url.is_empty()) {
    told.Set("do", "perform");
    told.Set("title", "addSplitView");
  } else {
    told.Set("do", "openLinkInSplit");
    told.Set("url", url.spec());
    if (Page* page = from ? PageFor(from) : nullptr; page && !page->id.empty()) {
      told.Set("id", page->id);
    }
  }
  Send(Json(told));
}

std::string CraView::TabOf(content::WebContents* contents) {
  Page* page = PageFor(contents);
  return page ? page->id : "";
}

void CraView::Unload(const std::string& id) {
  Page* page = PageFor(id);
  if (!page) {
    return;
  }
  base::AutoReset<bool> showing(&showing_, true);
  content::WebContents* contents = page->web_contents();
  TabStripModel* strip = StripOf(contents);
  if (!strip) {
    return;
  }
  LeavePage(contents);
  page->Goes();
  strip->CloseWebContentsAt(strip->GetIndexOfWebContents(contents), TabCloseTypes::CLOSE_NONE);
}

void CraView::LeavePage(content::WebContents* contents) {
  base::AutoReset<bool> showing(&showing_, true);
  if (contents == model_->GetActiveWebContents() && blank_) {
    model_->ActivateTabAt(model_->GetIndexOfWebContents(blank_));
  }
}

void CraView::AskToLeave(const std::string& id) {
  Page* page = PageFor(id);
  TabStripModel* strip = page ? StripOf(page->web_contents()) : nullptr;
  if (!strip || !page->web_contents()->NeedToFireBeforeUnloadOrUnloadEvents()) {
    Send(Json(base::DictValue().Set("do", "pageAnswered").Set("id", id).Set("on", true)));
  } else if (!std::exchange(page->asks, true)) {
    // As Chrome's own Ctrl+W: a page that doesn't answer is given up on after a while.
    strip->CloseWebContentsAt(strip->GetIndexOfWebContents(page->web_contents()), TabCloseTypes::CLOSE_USER_GESTURE);
  }
}

// static
bool CraView::ClosesUnasked(content::WebContents* contents) {
  return std::ranges::any_of(CraWindows(), [&](CraView* view) {
    Page* page = view->PageFor(contents);
    return page && page->goes;
  });
}

// static
bool CraView::PageWindow(aura::Window* page, gfx::Rect* bounds) {
  aura::Window* top = page->GetToplevelWindow();
  if (!top || std::ranges::none_of(CraWindows(), [&](CraView* view) { return view->GetWidget() && view->GetWidget()->GetNativeWindow() == top; })) {
    return false;
  }
  const gfx::Rect column = page->GetBoundsInScreen();
  const int y = top->GetBoundsInScreen().y();
  if (column.IsEmpty() || column.bottom() <= y) {
    return false;
  }
  *bounds = gfx::Rect(column.x(), y, column.width(), column.bottom() - y);
  return true;
}

void CraView::TellInterface() {
  if (interface_) {
    interface_.Run("onState", ShellLibrary::Get().state(window_));
  }
  std::optional<base::DictValue> state = ShellState();
  FollowPointer(state && state->FindBool("tracks").value_or(false));
}

void CraView::FollowPointer(bool on) {
  if (!on || closing_ || !GetWidget()) {
    pointer_timer_.Stop();
    presses_.reset();
    pointer_.clear();
  } else if (!pointer_timer_.IsRunning()) {
    LookAtPointerEvery(cra_desktop::kPointerMs);
    presses_ = std::make_unique<Presses>(this);
  }
}

void CraView::LookAtPointerEvery(int ms) {
  if (!pointer_timer_.IsRunning() || pointer_timer_.GetCurrentDelay() != base::Milliseconds(ms)) {
    pointer_timer_.Start(FROM_HERE, base::Milliseconds(ms), base::BindRepeating(&CraView::TellPointer, base::Unretained(this), false));
  }
}

void CraView::TellPointer(bool pressed) {
  views::Widget* widget = GetWidget();
  if (!widget || closing_ || widget->IsMinimized()) {
    return;
  }
  const gfx::Point screen = display::Screen::Get()->GetCursorScreenPoint();
  gfx::Point at = screen;
  views::View::ConvertPointFromScreen(this, &at);
  aura::Window* top = display::Screen::Get()->GetWindowAtScreenPoint(screen);
  const bool over = top && top->GetRootWindow() == widget->GetNativeWindow()->GetRootWindow();
  pressed = pressed || aura::Env::GetInstance()->IsMouseButtonDown();
  std::string now = Json(base::DictValue()
                             .Set("do", "pointer")
                             .Set("x", at.x())
                             .Set("y", at.y())
                             .Set("width", width())
                             .Set("height", height())
                             .Set("n", (pressed ? 1 : 0) | (over ? 2 : 0) | (widget->IsActive() ? 4 : 0)));
  if (now != pointer_) {
    pointer_ = now;
    const int ms = cra_desktop::PointerMs(at.x(), width(), /*resting=*/false);
    looks_ = cra_desktop::PointerLooks(ms);
    LookAtPointerEvery(ms);
  } else if (looks_-- <= 0) {
    LookAtPointerEvery(cra_desktop::PointerMs(at.x(), width(), /*resting=*/true));
    // Then once in a while: what held the sidebar out may be over.
    if (looks_ > -8) {
      return;
    }
    looks_ = 0;
  }
  Send(now);
}

void CraView::TellFinger(const gfx::Point& at, bool came_in) {
  if (!closing_) {
    Send(Json(base::DictValue().Set("do", "pointer").Set("x", at.x()).Set("y", at.y()).Set("width", width()).Set("height", height())
                  .Set("n", 1 | 2 | 4 | 8 | (came_in ? 16 : 0))));
  }
}

void CraView::ShowShellTabs() {
  ShowTabs();
  CloseGone();
}

std::unique_ptr<tabs::TabModel> CraView::Give(const std::string& id) {
  Page* page = PageFor(id);
  if (!page || !model_ || closing_) {
    return nullptr;
  }
  base::AutoReset<bool> showing(&showing_, true);
  content::WebContents* contents = page->web_contents();
  panes_.Drop(contents);
  if (contents == model_->GetActiveWebContents()) {
    if (!blank_) {
      return nullptr;
    }
    model_->ActivateTabAt(model_->GetIndexOfWebContents(blank_));
  }
  if (closes_once_given_) {
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&CraView::CloseWindow, weak_factory_.GetWeakPtr()));
  }
  TabStripModel* strip = StripOf(contents);
  base::AutoReset<bool> giving(&giving_, true);
  return strip ? strip->DetachTabAtForInsertion(strip->GetIndexOfWebContents(contents)) : nullptr;
}

void CraView::Take(std::unique_ptr<tabs::TabModel> tab, const std::string& id) {
  base::AutoReset<bool> showing(&showing_, true);
  content::WebContents* contents = tab->GetContents();
  const std::string folder = FolderOf(contents);
  Side* side = IsOwn(folder) ? nullptr : SideFor(folder);
  TabStripModel* strip = side ? side->model.get() : model_.get();
  strip->InsertDetachedTabAt(strip->count(), std::move(tab), ADD_NONE);
  PageFor(contents)->id = id;
  aways_.erase(id);
}

void CraView::HandOver() {
  const std::optional<base::DictValue> state = ShellState();
  if (browser_shutdown::IsTryingToQuit() || closing_ || !state || state->FindBool("standalone").value_or(true)) {
    return;
  }
  const auto next = std::ranges::find_if(CraWindows(), [&](CraView* view) {
    const std::optional<base::DictValue> other = view->ShellState();
    return view != this && view->model_ && !view->closing_ && other && !other->FindBool("standalone").value_or(true);
  });
  if (next == CraWindows().end()) {
    return;
  }
  std::vector<std::string> ids;
  for (const auto& [contents, page] : pages_) {
    if (!page->id.empty()) {
      ids.push_back(page->id);
    }
  }
  for (const std::string& id : ids) {
    if (std::unique_ptr<tabs::TabModel> tab = Give(id)) {
      (*next)->Take(std::move(tab), id);
    }
  }
}

bool CraView::PageIsNew(const Page& page) const {
  content::WebContents* contents = page.web_contents();
  return page.id.empty() && page.opener.empty() && !IsBlank(contents) && !contents->HasOpener() &&
         IsNowhere(contents->GetVisibleURL().spec());
}

void CraView::ShowTabs() {
  if (closing_ || !model_) {
    return;
  }
  const std::optional<base::DictValue> state = ShellState();
  const std::optional<Tabs> tabs = state ? ReadTabs(*state) : std::nullopt;
  if (!tabs) {
    LOG(ERROR) << "Cra: unreadable state from the shell";
    return;
  }
  // Before any page goes: Chromium closes a window whose last one does, and the first may be of another profile than its space's.
  if (!blank_) {
    base::AutoReset<bool> showing(&showing_, true);
    blank_ = AddPage(*model_, "about:blank", /*show=*/false);
    HideFromExtensions(blank_);
  }
  // A page can't change profile: one whose space did loads again.
  std::map<std::string, std::string> folders;
  for (const auto& [contents, page] : pages_) {
    if (!page->id.empty() && !browser_->GetProfile()->IsOffTheRecord()) {
      folders[page->id] = FolderOf(contents);
    }
  }
  for (const std::string& id : Reprofiled(*tabs, folders)) {
    Unload(id);
  }
  std::set<std::string> open;
  for (const auto& [contents, page] : pages_) {
    if (!page->id.empty()) {
      open.insert(page->id);
    }
  }
  const Plan plan = PlanPages(*tabs, open);
  extension_look_ = ExtensionLook();
  if (const base::DictValue* look = state->FindDict("extensionLook")) {
    extension_look_ = {.popover = look->FindBool("popover").value_or(false),
                       .header_above = look->FindBool("headerAbove").value_or(false),
                       .offset = gfx::Vector2d(look->FindInt("x").value_or(0), look->FindInt("y").value_or(0))};
  }

  // prefers-color-scheme in the pages is the browser's colour mode, as on the Mac.
  ThemeService* theme = ThemeServiceFactory::GetForProfile(browser_->GetProfile());
  using Scheme = ThemeService::BrowserColorScheme;
  const Scheme scheme = !tabs->forced_dark ? Scheme::kSystem : *tabs->forced_dark ? Scheme::kDark : Scheme::kLight;
  if (theme->GetBrowserColorScheme() != scheme) {
    theme->SetBrowserColorScheme(scheme);
  }
  for (const auto& [folder, side] : sides_) {
    ThemeService* its = side->model ? ThemeServiceFactory::GetForProfile(side->model->profile()) : nullptr;
    if (its && its->GetBrowserColorScheme() != scheme) {
      its->SetBrowserColorScheme(scheme);
    }
  }

  base::AutoReset<bool> showing(&showing_, true);
  for (const std::string& id : plan.load) {
    AddTab(*tabs, id);
  }
  // A Peek's page is the window's active one, and the page it is over a pane.
  const bool peeks = !tabs->peek.empty() && PageFor(tabs->peek);
  Page* page = PageFor(peeks ? tabs->peek : tabs->shown);
  content::WebContents* contents = page ? page->web_contents() : nullptr;
  const bool peeked = !peek_.empty() && tabs->peek.empty();
  if (peek_ != tabs->peek) {
    peek_ = tabs->peek;
    peek_bounds_.reset();
    peek_seen_ = false;
    peek_tug_ = 0;
    peek_size_ = 1;
    std::erase_if(peek_tabs_, [&](const auto& pair) { return !tabs->urls.contains(pair.first); });
    std::erase_if(peek_states_, [&](const auto& pair) { return !tabs->urls.contains(pair.first); });
  }
  const base::DictValue* peek = state->FindDict("peek");
  peek_bar_ = peek && peek->FindDict("bar") && !peek->FindBool("floats").value_or(false);
  shown_ = tabs->shown;
  // A view keeps the transform a page comes with as the page's own.
  for (const auto& [loaded, unused] : pages_) {
    loaded->GetNativeView()->SetTransform(gfx::Transform());
  }
  panes_.Read(*state);
  // The next page shows before the last goes: no blank between two tabs.
  // Another profile's is in a pane, over this window's blank page.
  content::WebContents* aside = contents && StripOf(contents) != model_ ? contents : nullptr;
  const bool turned = side_page_ != aside;
  if (turned) {
    TakePictures();
    side_page_ = aside;
    if (aside) {
      TabStripModel* strip = StripOf(aside);
      strip->ActivateTabAt(strip->GetIndexOfWebContents(aside));
    }
  }
  if (aside) {
    contents = nullptr;
  }
  const int index = model_->GetIndexOfWebContents(contents ? contents : blank_.get());
  if (index != TabStripModel::kNoTab && index != model_->active_index()) {
    TakePictures();
    const bool pane = contents && panes_.Hosts(contents);
    // Its ring is there already: its page changes views once that breaks nothing in it.
    if (pane && panes_.Busy()) {
      Relayout();
      return;
    }
    if (pane) {
      panes_.Drop(contents);
    }
    model_->ActivateTabAt(index);
    // Chrome gives back the focus as it was when the tab was left, which can be the command bar's. A keyboard walking the
    // sidebar's rows stays there.
    if (contents && !overlay_ && !state->FindString("ring") && GetWidget()->IsActive()) {
      contents->Focus();
    }
  }
  contents = contents ? contents : aside;
  std::vector<content::WebContents*> others;
  if (aside) {
    others.push_back(aside);
  }
  std::vector<std::string> seen = tabs->panes;
  if (seen.empty() && peeks) {
    seen.push_back(tabs->shown);
  }
  for (const std::string& id : seen) {
    if (Page* other = PageFor(id); other && other->web_contents() != model_->GetActiveWebContents() && other->web_contents() != aside) {
      others.push_back(other->web_contents());
    }
  }
  panes_.Host(others);
  side_panels_.Read(*state);
  if (turned) {
    ShownExtensions().Show();
    if (aside && !overlay_ && !state->FindString("ring") && GetWidget()->IsActive()) {
      aside->Focus();
    }
  }
  // Its card's buttons may have had the keyboard.
  if (peeked && contents && !overlay_ && GetWidget()->IsActive()) {
    contents->Focus();
  }
  PutPages();
  Stack();
  Relayout();
  TakeKeysOfBlank();
}

void CraView::TakeKeysOfBlank() {
  // A window behind waits for its turn: focus in it would bring it to the front.
  if (ShowsBlank() && !HasFocus() && GetWidget() && GetWidget()->IsActive()) {
    RequestFocus();
    return;
  }
  // Nor to its own tab's while a page of another profile is shown: that one has it back after a dialog or a file window.
  if (side_page_ && !ShowsBlank() && GivesKeys()) {
    views::View* focused = GetFocusManager()->GetFocusedView();
    auto* page = views::AsViewClass<views::WebView>(focused);
    if (!focused || (page && page->web_contents() && model_ && page->web_contents() == model_->GetActiveWebContents())) {
      FocusPage();
    }
  }
}

void CraView::LendKeys() {
  views::FocusManager* focus = GetFocusManager();
  gave_back_ = false;
  if (!focus) {
    return;
  }
  // A window behind, which the click brings to the front, keeps what had it.
  views::View* const has = focus->GetFocusedView() ? focus->GetFocusedView() : focus->GetStoredFocusView();
  if (has && has != this) {
    // The page shown takes it back as such: the click may show another.
    lender_.SetView(HasKeys(Shown()) ? nullptr : has);
    lent_ = true;
  }
}

void CraView::GiveKeysBack() {
  if (closing_ || !GetWidget() ||
      !GivesKeysBack({.lent = lent_, .interface = HasKeys(web_contents()), .active = GetWidget()->IsActive(), .overlay = overlay_,
                      .field = web_contents()->IsFocusedElementEditable(), .blank = ShowsBlank()})) {
    return;
  }
  lent_ = false;
  gave_back_ = true;
  // No choice of a pane: the click's own may be on its way.
  base::AutoReset<bool> showing(&showing_, true);
  if (views::View* const lender = lender_.view(); lender && lender->GetWidget() == GetWidget() && lender->IsDrawn()) {
    lender->RequestFocus();
  } else {
    Shown()->Focus();
  }
}

void CraView::OnFocusChangedInPage(const content::FocusedNodeDetails& details) {
  // A field that opens from the click (the address, edited where it is) comes after the page has the keyboard again.
  if (gave_back_ && details.editable_level != content::EditableLevel::kNotEditable && !HasKeys(web_contents()) && GetWidget() && GetWidget()->IsActive()) {
    gave_back_ = false;
    lent_ = true;
    RequestFocus();
    web_contents()->Focus();
  }
}

void CraView::PrimaryMainFrameRenderProcessGone(base::TerminationStatus status) {
  if (closing_ || browser_shutdown::HasShutdownStarted() || !returns_.Again(base::TimeTicks::Now().since_origin().InSecondsF())) {
    return;
  }
  LOG(ERROR) << "the interface's process ended (" << EndedAs(status) << "): it loads again";
  // What was open over the page went with it.
  SetNotice({});
  SetOverlay(false);
  // Not from within the news of it.
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
                                                                          [](base::WeakPtr<CraView> self) {
                                                                            if (self && !self->closing_) {
                                                                              self->web_contents()->GetController().Reload(content::ReloadType::NORMAL, false);
                                                                            }
                                                                          },
                                                                          weak_factory_.GetWeakPtr()));
}

void CraView::CloseGone() {
  const std::optional<base::DictValue> state = closing_ || !model_ || !blank_ ? std::nullopt : ShellState();
  const std::optional<Tabs> tabs = state ? ReadTabs(*state) : std::nullopt;
  if (!tabs) {
    return;
  }
  base::AutoReset<bool> showing(&showing_, true);
  std::vector<content::WebContents*> going;
  bool real = false;
  for (const auto& [contents, page] : pages_) {
    if (page->goes) {
      continue;
    }
    // The new tab page Chrome opened the window with goes too.
    if ((!page->id.empty() && !tabs->urls.contains(page->id)) || (PageIsNew(*page) && StripOf(contents) && contents != StripOf(contents)->GetActiveWebContents())) {
      going.push_back(contents);
    }
    real = real || (!IsBlank(contents) && !PageIsNew(*page));
  }
  for (content::WebContents* gone : going) {
    if (TabStripModel* strip = StripOf(gone)) {
      PageFor(gone)->Goes();
      strip->CloseWebContentsAt(strip->GetIndexOfWebContents(gone), TabCloseTypes::CLOSE_NONE);
    }
  }
  if (std::exchange(fresh_, false) && !real) {
    Send(R"({"do":"openBar"})");
  }
}

content::WebContents* CraView::AddPage(TabStripModel& model, const std::string& url, bool show, const std::pair<std::string, int>* state) {
  content::WebContents::CreateParams params(model.profile());
  params.initially_hidden = !show;
  std::unique_ptr<content::WebContents> contents = content::WebContents::Create(params);
  content::WebContents* added = contents.get();
  // The strip's TabModel attaches Chrome's tab helpers, so extensions, passwords and downloads work in it.
  model.InsertWebContentsAt(model.count(), std::move(contents), show ? ADD_ACTIVE : ADD_NONE);
  if (state && RestorePageState(added, state->first, state->second)) {
    return added;
  }
  content::NavigationController::LoadURLParams load{GURL(url)};
  TakeLink(added, load);
  if (!url.empty()) {
    added->GetController().LoadURLWithParams(load);
  }
  return added;
}

content::WebContents* CraView::AddTab(const Tabs& tabs, const std::string& id, bool empty) {
  const std::string folder = ProfileOf(tabs, id);
  Side* side = IsOwn(folder) ? nullptr : SideFor(folder);
  if (!IsOwn(folder) && !side) {
    return nullptr;
  }
  TabStripModel& strip = side ? *side->model : *model_;
  if (CraView* holder = Holding(id); holder && holder != this && holder->ContentsOf(id)->GetBrowserContext() == strip.profile()) {
    if (std::unique_ptr<tabs::TabModel> tab = holder->Give(id)) {
      Take(std::move(tab), id);
      return PageFor(id)->web_contents();
    }
  }
  // One an agent hands over comes as it is.
  if (std::unique_ptr<content::WebContents> handed = TakeAgentPage(id, strip.profile())) {
    content::WebContents* contents = handed.get();
    strip.InsertWebContentsAt(strip.count(), std::move(handed), ADD_NONE);
    PageFor(contents)->id = id;
    PageFor(contents)->TellAll();
    return contents;
  }
  const auto state = peek_states_.extract(id);
  content::WebContents* contents = AddPage(strip, empty ? "" : tabs.urls.at(id), /*show=*/false, state.empty() ? nullptr : &state.mapped());
  PageFor(contents)->id = id;
  // Its load began before it had its id, which nobody was told: the loading bar would miss it. After this state is done with.
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([](base::WeakPtr<CraView> self, const std::string& id) {
    if (Page* page = self ? self->PageFor(id) : nullptr) {
      page->TellLoad();
    }
  }, weak_factory_.GetWeakPtr(), id));
  contents->SetAudioMuted(tabs.muted.contains(id));
  return contents;
}

CraView::Page* CraView::PageFor(const std::string& id) {
  if (!id.empty()) {
    for (const auto& [contents, page] : pages_) {
      if (page->id == id) {
        return page.get();
      }
    }
  }
  return nullptr;
}

content::WebContents* CraView::ContentsOf(const std::string& id) {
  Page* page = PageFor(id);
  return page ? page->web_contents() : nullptr;
}

CraView::Page* CraView::PageFor(content::WebContents* contents) {
  const auto found = pages_.find(contents);
  return found == pages_.end() ? nullptr : found->second.get();
}

void CraView::Adopt(Page& page) {
  content::WebContents* contents = page.web_contents();
  TabStripModel* strip = StripOf(contents);
  if (IsBlank(contents) || !strip) {
    return;
  }
  page.id = ShellLibrary::Get().Open(window_, contents->GetVisibleURL().spec(), page.opener,
                                     contents == strip->GetActiveWebContents() || page.over == shown_);
}

void CraView::OnTabStripModelChanged(TabStripModel* model,
                                     const TabStripModelChange& change,
                                     const TabStripSelectionChange& selection) {
  // Chrome then goes to a neighbour, which the shell didn't ask for.
  bool closes_quietly = false;
  // Each getter is only for a change of its own type.
  if (change.type() == TabStripModelChange::kInserted) {
    const TabStripModelChange::Insert* insert = change.GetInsert();
    for (const auto& added : insert->contents) {
      auto page = std::make_unique<Page>(*this, added.contents, "");
      Page& made = *page;
      if (!showing_ && selection.active_tab_changed() && selection.new_contents == added.contents) {
        made.over = shown_;
      }
      if (Page* from = selection.old_contents ? PageFor(selection.old_contents.get())
                                              : PageFor(model->GetActiveWebContents());
          from && !showing_) {
        made.opener = from->id;
      }
      pages_[added.contents] = std::move(page);
      if (!showing_ && !IsNowhere(added.contents->GetVisibleURL().spec())) {
        Adopt(made);
      }
    }
  } else if (change.type() == TabStripModelChange::kRemoved) {
    const TabStripModelChange::Remove* remove = change.GetRemove();
    for (const auto& removed : remove->contents) {
      const auto found = pages_.find(removed.contents);
      if (found == pages_.end()) {
        continue;
      }
      const std::string id = found->second->id;
      closes_quietly = closes_quietly || found->second->goes;
      if (!giving_) {
        found->second->Gone();
      }
      panes_.Drop(removed.contents);
      if (side_page_ == removed.contents) {
        side_page_ = nullptr;
      }
      pages_.erase(found);
      if (removed.contents == blank_) {
        blank_ = nullptr;
      }
      // The page closed itself (window.close, an extension).
      if (!id.empty() && !showing_ && !closing_) {
        Send(Json(base::DictValue().Set("do", "closeTab").Set("id", id)));
      }
    }
  } else if (change.type() == TabStripModelChange::kReplaced) {
    const TabStripModelChange::Replace* replace = change.GetReplace();
    if (const auto found = pages_.find(replace->old_contents); found != pages_.end()) {
      auto page = std::make_unique<Page>(*this, replace->new_contents, found->second->id);
      page->opener = found->second->opener;
      panes_.Drop(replace->old_contents);
      if (side_page_ == replace->old_contents) {
        side_page_ = replace->new_contents;
      }
      pages_.erase(found);
      pages_[replace->new_contents] = std::move(page);
      if (replace->old_contents == blank_) {
        blank_ = replace->new_contents;
      }
    }
  }
  if (selection.active_tab_changed() && !closing_) {
    ShownExtensions().Changed();
  }
  // Chrome went to another tab (an extension, a notification's click).
  if (selection.active_tab_changed() && !showing_ && !closing_ && !closes_quietly && selection.new_contents) {
    if (Page* page = PageFor(selection.new_contents.get()); page && !page->id.empty()) {
      if (page->asks && peek_tabs_.contains(page->id)) {
        // Its question is up, over the page behind the Peek.
        base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&CraView::ShowShellTabs, weak_factory_.GetWeakPtr()));
      }
      Send(Json(base::DictValue().Set("do", "selectTab").Set("id", page->id).Set("on", true)));
    }
  }
}

void CraView::PagesGoIn(views::WebView* view) {
  // Chrome goes to a tab by itself as one closes, or for an extension: it empties its view, then puts the page in. A page
  // is never in two views: the second to let go would take it out of the window.
  page_leaves_ = view->AddWebContentsDetachedCallback(base::BindRepeating(
      [](CraView* self, views::WebView*) {
        if (content::WebContents* next = self->model_ ? self->model_->GetActiveWebContents() : nullptr) {
          self->panes_.Drop(next);
        }
      },
      base::Unretained(this)));
}

void CraView::WillCloseAllTabs(TabStripModel* model) {
  // A side's goes with this window, or with all of Chrome.
  closing_ = closing_ || model == model_ || browser_shutdown::IsTryingToQuit();
}

void CraView::CloseAllTabsStopped(TabStripModel* model, CloseAllStoppedReason reason) {
  // Done, the window goes; canceled, it stays.
  if (model == model_ || reason == kCloseAllCanceled) {
    closing_ = reason != kCloseAllCanceled;
  }
}

void CraView::OnTabStripModelDestroyed(TabStripModel* model) {
  if (model != model_) {
    std::erase_if(sides_, [&](const auto& side) { return side.second->model == model; });
    return;
  }
  closing_ = true;
  pages_.clear();
  blank_ = nullptr;
  model_ = nullptr;
}

void CraView::SetOverlay(bool on) {
  if (on == overlay_ || !parent()) {
    return;
  }
  overlay_ = on;
  Stack();
  if (on) {
    lent_ = false;
    RequestFocus();
  } else if (content::WebContents* shown = GetWidget()->IsActive() ? Shown() : nullptr;
             shown && shown != blank_) {
    shown->Focus();
  }
}

void CraView::SetNotice(std::vector<gfx::Rect> parts) {
  notice_ = std::move(parts);
  Stack();
}

void CraView::Stack() {
  if (!parent()) {
    return;
  }
  const bool peeks = !peek_.empty() && ActiveTab() == peek_ && !PageFillsScreen();
  const bool front = overlay_ || !notice_.empty() || peeks;
  const size_t last = parent()->children().size() - 1;
  parent()->ReorderChildView(this, front ? last : 0);
  if (panes_.ring()) {
    parent()->ReorderChildView(panes_.ring(), front ? last - 1 : last);
  }
  if (peeks) {
    // Its page over the others and their ring, all under the interface.
    for (views::View* child : std::vector<views::View*>(parent()->children().begin(), parent()->children().end())) {
      auto* pane = views::AsViewClass<ContentsWebView>(child);
      if (side_page_ ? pane && pane->web_contents() == side_page_ : views::IsViewClass<MultiContentsView>(child)) {
        parent()->ReorderChildView(child, last - 1);
      }
    }
  }
  page_blurs_.Stack(this);
  // The window Views clips it with has the same bounds and is in front of the page as well.
  aura::Window* window = web_contents()->GetNativeView();
  if (window->parent() && window->parent() != GetWidget()->GetNativeWindow()) {
    window = window->parent();
  }
  if (!overlay_ && front && page_bounds_) {
    NoticePlaces places{.parts = notice_};
    if (PageFillsScreen()) {
      places.pages.push_back(GetLocalBounds());
    } else if (peeks) {
      if (peek_seen_ && peek_bounds_) {
        places.pages.push_back(*peek_bounds_);
      }
    } else if (panes_.shown().empty() && !ShowsBlank()) {
      // With no tab the interface is all there is: its search takes the clicks under a sidebar held out.
      places.pages.push_back(*page_bounds_);
    }
    for (const Panes::Pane& pane : peeks ? std::vector<Panes::Pane>() : panes_.shown()) {
      if (std::optional<gfx::Rect> at = panes_.PageAt(pane.id, *page_bounds_)) {
        places.pages.push_back(*at);
      }
    }
    if (side_panels_.shown() && side_panels_.place()) {
      places.pages.push_back(*side_panels_.place());
    }
    window->SetEventTargeter(std::make_unique<NoticeTargeter>(places));
    SetEventTargeter(std::make_unique<views::ViewTargeter>(std::make_unique<NoticeViewTargeter>(places)));
  } else {
    window->SetEventTargeter(nullptr);
    SetEventTargeter(nullptr);
  }
}

BEGIN_METADATA(CraView)
END_METADATA

}  // namespace cra_desktop
