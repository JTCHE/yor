#include "cra_desktop/install.h"

#include <algorithm>
#include <iterator>
#include <memory>
#include <optional>
#include <string>
#include <utility>
#include <vector>

#include "base/callback_list.h"
#include "base/command_line.h"
#include "base/environment.h"
#include "base/functional/bind.h"
#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/logging.h"
#include "base/no_destructor.h"
#include "base/json/json_writer.h"
#include "base/values.h"
#include "base/version_info/version_info.h"
#include "build/build_config.h"
#include "chrome/browser/chrome_browser_main_extra_parts.h"
#include "chrome/browser/lifetime/application_lifetime_desktop.h"
#include "chrome/browser/lifetime/browser_shutdown.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/views/frame/contents_web_view.h"
#include "chrome/browser/ui/views/frame/multi_contents_view.h"
#include "chrome/common/chrome_paths_internal.h"
#include "chrome/common/chrome_switches.h"
#include "components/input/native_web_keyboard_event.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/navigation_throttle.h"
#include "content/public/browser/navigation_throttle_registry.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/webui_config_map.h"
#include "content/public/common/content_switches.h"
#include "cra_desktop/agents.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/cra_layout.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/drag_picture.h"
#include "cra_desktop/easel_live.h"
#include "cra_desktop/graphics_fallback.h"
#include "cra_desktop/history.h"
#include "cra_desktop/install_hook.h"
#include "cra_desktop/install_prompt.h"
#include "cra_desktop/interface_ui.h"
#include "cra_desktop/media.h"
#include "cra_desktop/devtools.h"
#include "cra_desktop/opened_link.h"
#include "cra_desktop/page_asks.h"
#include "cra_desktop/page_menu.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/page_place.h"
#include "cra_desktop/page_tells.h"
#include "cra_desktop/popup_frame.h"
#include "cra_desktop/permission_hook.h"
#include "cra_desktop/permission_prompt.h"
#include "cra_desktop/picture_controls.h"
#include "cra_desktop/profile_extensions.h"
#include "cra_desktop/protected_video.h"
#include "cra_desktop/shell_library.h"
#include "cra_desktop/side_panel.h"
#include "cra_desktop/taskbar.h"
#include "cra_desktop/tab_sleep.h"
#include "cra_desktop/translator.h"
#include "cra_desktop/watched_pages.h"
#include "cra_desktop/web_apps.h"
#include "ui/base/hit_test.h"
#include "ui/base/page_transition_types.h"
#include "ui/base/ui_base_switches.h"
#include "ui/base/window_open_disposition.h"
#include "ui/views/view_utils.h"

#if BUILDFLAG(IS_LINUX)
#include "base/nix/xdg_util.h"
#endif
#if BUILDFLAG(IS_WIN)
#include "chrome/chrome_elf/chrome_elf_main.h"
#endif

namespace cra_desktop {
namespace {

class CraParts : public ChromeBrowserMainExtraParts {
 public:
  // Before the first window.
  void PostProfileInit(Profile* profile, bool is_initial_profile) override {
    if (is_initial_profile && ShellLibrary::Get().Start()) {
      ShellLibrary::Get().SetRunner(base::BindRepeating(&CraView::OnShellOrder));
      ShellLibrary::Get().SetListener(base::BindRepeating(&CraView::OnShellStates));
      content::WebUIConfigMap::GetInstance().AddWebUIConfig(std::make_unique<InterfaceUIConfig>());
      content::WebUIConfigMap::GetInstance().AddWebUIConfig(std::make_unique<TranslatorUIConfig>());
      StartBlocking(profile);
      SetEaselLiveWindow(base::BindRepeating(&CraView::SeenWindow));
      StartAgents({.page = base::BindRepeating(&CraView::PageAnywhere),
                   .give = base::BindRepeating(&CraView::GiveBack),
                   .window = base::BindRepeating(&CraView::AnyWindow)});
      // The live folders' requests are RunFetch's from here.
      ShellLibrary::Get().Send("", R"({"do":"fetches","on":true})");
      ShellLibrary::Get().Send("", R"({"do":"hiddenPage","title":"ready"})");
      ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "engineVersion").Set("title", version_info::GetVersionNumber())).value_or("{}"));
      WatchMemory();
      WatchGraphicsFallback();
      FetchWidevine();
      InstallPictureControls(profile->GetPath());
      // The computer shuts down or the session ends: Chrome ends its process at once, without PostMainMessageLoopRun.
      ending_ = chrome::AddClosingAllBrowsersCallback(base::BindRepeating([](bool closing) {
        if (closing && browser_shutdown::GetShutdownType() == browser_shutdown::ShutdownType::kEndSession) {
          ShellLibrary::Get().Stop();
        }
      }));
    }
    WatchSharedExtensions(profile);
    WatchHistoryDeletions(profile);
  }
  // Started from its icon's menu.
  void PostBrowserStart() override { Launch(*base::CommandLine::ForCurrentProcess()); }
  void PostMainMessageLoopRun() override { ShellLibrary::Get().Stop(); }

 private:
  base::CallbackListSubscription ending_;
};

#if BUILDFLAG(IS_LINUX)
constexpr char kFolderVariable[] = "CHROME_USER_DATA_DIR";

// Chromium's texts are in the first language of this list, for the browser and, inherited, for the zygote the pages come
// from: on Linux no switch or setting says it (ui/base/l10n/l10n_util.cc).
constexpr char kLanguageVariable[] = "LANGUAGE";
// What it was, for the programs Cra opens. Null: Cra left it alone.
std::optional<std::optional<std::string>>& OwnLanguage() {
  static base::NoDestructor<std::optional<std::optional<std::string>>> own;
  return *own;
}
#endif

std::unique_ptr<ChromeBrowserMainExtraParts> MakeParts() {
#if BUILDFLAG(IS_LINUX)
  // It was read by now, and isn't for the programs Cra opens: one may be another Chromium.
  auto environment = base::Environment::Create();
  environment->UnSetVar(kFolderVariable);
  // Chromium's texts are loaded.
  if (const auto own = std::exchange(OwnLanguage(), std::nullopt)) {
    own->has_value() ? environment->SetVar(kLanguageVariable, **own) : environment->UnSetVar(kLanguageVariable);
  }
#endif
  return std::make_unique<CraParts>();
}

// Every browser window of the one profile, incognito too. Popups are Chrome's.
bool TakesWindow(BrowserWindowInterface* browser) {
  Profile* profile = browser->GetProfile();
  return ShellLibrary::Get().running() && !CraView::MakingSide() && browser->GetType() == BrowserWindowInterface::Type::TYPE_NORMAL &&
         !profile->IsGuestSession() && CraView::TakesProfile(profile);
}

std::unique_ptr<BrowserViewLayout> MakeLayout(std::unique_ptr<BrowserViewLayoutDelegate> delegate,
                                              BrowserWindowInterface* browser,
                                              BrowserViewLayoutViews views) {
  CraView* cra = views.browser_view->AddChildViewAt(std::make_unique<CraView>(browser), 0);
  cra->PagesGoIn(views.multi_contents_view->GetActiveContentsView());
  return std::make_unique<CraLayout>(std::move(delegate), std::move(views), cra);
}

bool OnKey(BrowserWindowInterface* browser, const input::NativeWebKeyboardEvent& event, bool unhandled) {
  CraView* view = CraView::ShowingFor(browser);
  return view && view->OnKey(event, unhandled);
}

int HitTest(views::View* browser_view, const gfx::Point& point) {
  for (views::View* child : browser_view->children()) {
    if (auto* view = views::AsViewClass<CraView>(child)) {
      switch (view->PartAt(views::View::ConvertPointToTarget(browser_view, view, point))) {
        case FramePart::kTitle:
          return HTCAPTION;
        case FramePart::kMinimize:
          return HTMINBUTTON;
        case FramePart::kMaximize:
          return HTMAXBUTTON;
        case FramePart::kClose:
          return HTCLOSE;
        case FramePart::kNone:
          return HTNOWHERE;
      }
    }
  }
  return HTNOWHERE;
}

std::unique_ptr<permissions::PermissionPrompt> PermissionPromptFor(content::WebContents* contents,
                                                                  permissions::PermissionPrompt::Delegate* delegate) {
  const std::string tab = CraView::TabAnywhere(contents);
  return tab.empty() ? nullptr : MakePermissionPrompt(delegate, tab);
}

#if BUILDFLAG(IS_LINUX)
// Never Chromium's own folder: the person may use Chromium too. On Windows yor.exe asks for it before this library is
// loaded: chrome/install_static/user_data_dir.cc has the same (yor_name.py).
base::FilePath ProfileFolder() {
  auto environment = base::Environment::Create();
  if (std::optional<std::string> data = environment->GetVar("CRA_DATA_DIR"); data && !data->empty()) {
    return base::FilePath::FromUTF8Unsafe(*data).AppendASCII("Chromium");
  }
  // The shell's word: Cra's folder is renamed at the first start (CraCore's DesktopDataFolders).
  if (const base::FilePath folder = ShellLibrary::Get().Profile(); !folder.empty()) {
    return folder;
  }
  return base::nix::GetXDGDirectory(environment.get(), base::nix::kXdgConfigHomeEnvVar, base::nix::kDotConfigDir)
      .AppendASCII("yor")
      .AppendASCII("Chromium");
}
#endif

// `folder` with its links followed; what isn't there yet, under the part that is.
base::FilePath RealFolder(const base::FilePath& folder) {
  if (base::FilePath real; base::NormalizeFilePath(folder, &real)) {
    return real.StripTrailingSeparators();
  }
#if BUILDFLAG(IS_WIN)
  const base::FilePath whole = base::MakeAbsoluteFilePath(folder).StripTrailingSeparators();
#else
  const base::FilePath whole = base::MakeAbsoluteFilePathNoResolveSymbolicLinks(folder).value_or(folder).StripTrailingSeparators();
#endif
  const base::FilePath parent = whole.DirName();
  return whole.empty() || parent == whole ? whole : RealFolder(parent).Append(whole.BaseName());
}

// The folder Chromium opens, once the switch or the variable that says it is there (InitializeUserDataDir in
// chrome/app/chrome_main_delegate.cc).
base::FilePath OpenedFolder(const base::FilePath& asked) {
#if BUILDFLAG(IS_WIN)
  wchar_t folder[MAX_PATH] = L"", refused[MAX_PATH] = L"";
  return GetUserDataDirectoryThunk(folder, std::size(folder), refused, std::size(refused), /*policy_set=*/nullptr) ? base::FilePath(folder) : asked;
#else
  return asked.empty() ? base::FilePath::FromUTF8Unsafe(base::Environment::Create()->GetVar(kFolderVariable).value_or("")) : asked;
#endif
}

// Whether `folder` is the profile the person is signed in with, or the folder it is in, however it is written
// (HeadlessLaunch.isEverydayProfile on the Mac). Only looks: CraCore's DesktopDataFolders renames Cra's.
bool IsEveryday(const base::FilePath& folder) {
  std::vector<base::FilePath> usual;
#if BUILDFLAG(IS_WIN)
  if (base::FilePath profile; chrome::GetDefaultUserDataDirectory(&profile)) {
    usual = {profile, profile.DirName()};
  }
#else
  auto environment = base::Environment::Create();
  // Another XDG_CONFIG_HOME doesn't make the usual one another folder.
  for (const base::FilePath& config : {base::nix::GetXDGDirectory(environment.get(), base::nix::kXdgConfigHomeEnvVar, base::nix::kDotConfigDir),
                                       base::GetHomeDir().Append(base::nix::kDotConfigDir)}) {
    for (const char* name : {"yor", "cra"}) {
      usual.push_back(config.Append(name));
      usual.push_back(config.Append(name).Append("Chromium"));
    }
  }
#endif
  const base::FilePath real = RealFolder(folder);
  return std::ranges::any_of(usual, [&](const base::FilePath& each) {
    return base::FilePath::CompareEqualIgnoreCase(RealFolder(each).value(), real.value());
  });
}

// Which folders this start is on. On the person's own, no switch opens the browser to other programs: any of them could start it with
// one and read every site the person is signed in to. Chrome refuses it on its own folder, and Chromium nowhere. On another
// (`--user-data-dir`), the shell's files go there too, as on the Mac: not beside the person's, which another Yor may have open.
void SettleFolders(base::CommandLine* command_line) {
  auto environment = base::Environment::Create();
  const base::FilePath asked = command_line->GetSwitchValuePath(switches::kUserDataDir);
  const bool has_data = !environment->GetVar("CRA_DATA_DIR").value_or("").empty();
#if BUILDFLAG(IS_LINUX)
  if (asked.empty()) {
    // The switch would be in the window's name, by which the desktop finds its launcher.
    environment->SetVar(kFolderVariable, ProfileFolder().AsUTF8Unsafe());
  }
#endif
  const base::FilePath opened = OpenedFolder(asked);
  if ((asked.empty() && !has_data) || IsEveryday(opened)) {
    for (const char* name : kDebuggingSwitches) {
      if (command_line->HasSwitch(name)) {
        LOG(WARNING) << "Yor: left out on the everyday profile, pass --user-data-dir=<new folder>: --" << name;
        command_line->RemoveSwitch(name);
      }
    }
  } else if (!has_data) {
    environment->SetVar("CRA_DATA_DIR", OwnDataFolder(PathToShell(RealFolder(opened))));
  }
}

}  // namespace

namespace {

// A clicked link of a page's own tab, before its request goes out (CraNavigationThrottle on the Mac).
class LinkThrottle : public content::NavigationThrottle {
 public:
  explicit LinkThrottle(content::NavigationThrottleRegistry& registry) : content::NavigationThrottle(registry) {}

  ThrottleCheckResult WillStartRequest() override {
    content::NavigationHandle* handle = navigation_handle();
    const ui::PageTransition transition = handle->GetPageTransition();
    // Not a new page's first load: only a page's own link.
    const bool link = handle->IsInPrimaryMainFrame() && handle->HasUserGesture() && handle->IsRendererInitiated() &&
                      !handle->GetWebContents()->GetController().IsInitialNavigation() &&
                      ui::PageTransitionCoreTypeIs(transition, ui::PAGE_TRANSITION_LINK) && !(transition & ui::PAGE_TRANSITION_FORWARD_BACK);
    if (link) {
      NoteLink(handle->GetWebContents(), handle->GetURL(), /*click=*/true, handle->GetInitiatorOrigin(), content::Referrer(handle->GetReferrer()));
    }
    return link && CraView::OpensPeek(handle->GetWebContents(), handle->GetURL(), "link") ? CANCEL_AND_IGNORE : PROCEED;
  }
  const char* GetNameForLogging() override { return "CraLinkThrottle"; }
};

}  // namespace

void Install() {
  base::CommandLine* command_line = base::CommandLine::ForCurrentProcess();
  if (command_line->HasSwitch(switches::kProcessType)) {
    return;
  }
  // Else Chrome opens on the profile used last, or asks which; the others are for a space's pages (CraView::SideFor).
  if (!command_line->HasSwitch(switches::kProfileDirectory)) {
    command_line->AppendSwitchASCII(switches::kProfileDirectory, "Default");
  }
  // Before the shell is asked for anything: it reads the person's settings.
  SettleFolders(command_line);
#if BUILDFLAG(IS_LINUX)
  if (auto environment = base::Environment::Create(); !environment->HasVar("CHROME_DESKTOP")) {
    environment->SetVar("CHROME_DESKTOP", "yor.desktop");
  }
#endif
  // Chromium speaks Cra's language.
  if (const std::string locale = ShellLibrary::Get().Locale(); !locale.empty() && !command_line->HasSwitch(switches::kLang)) {
#if BUILDFLAG(IS_LINUX)
    auto environment = base::Environment::Create();
    OwnLanguage() = environment->GetVar(kLanguageVariable);
    environment->SetVar(kLanguageVariable, locale);
#else
    command_line->AppendSwitchASCII(switches::kLang, locale);
#endif
  }
  g_make_parts = &MakeParts;
  g_takes_window = &TakesWindow;
  g_make_layout = &MakeLayout;
  g_draws_buttons = [](BrowserWindowInterface* browser) { return CraView::ForBrowser(browser) || TakesWindow(browser); };
  g_key = &OnKey;
  g_key_waits = [](BrowserWindowInterface* browser) {
    CraView* view = CraView::ShowingFor(browser);
    return view && view->key_waits();
  };
  g_permission_prompt = &PermissionPromptFor;
  g_install_prompt = &TakeInstallPrompt;
  g_hit_test = &HitTest;
  g_top_edge = &TopEdge;
  g_clear_frame = [](const views::View* frame) {
    const CraView* window = CraView::ShowingFor(frame);
    return window && window->SeesThrough();
  };
  g_navigation_throttles = [](content::NavigationThrottleRegistry& registry) {
    AddListsThrottle(registry);
    if (!CraView::TabAnywhere(registry.GetNavigationHandle().GetWebContents()).empty()) {
      registry.AddThrottle(std::make_unique<LinkThrottle>(registry));
    } else {
      AddWebAppThrottle(registry);
      AddWatchedThrottle(registry);
    }
  };
  g_link_open = [](content::WebContents* source, const GURL& url, WindowOpenDisposition disposition, bool user_gesture,
                   bool keeps_opener, const std::optional<url::Origin>& initiator_origin, const content::Referrer& referrer) {
    if (disposition != WindowOpenDisposition::kCurrentTab && CraView::StopsPopup(source, url)) {
      return true;
    }
    const char* how = disposition == WindowOpenDisposition::kNewForegroundTab   ? "newTab"
                      : disposition == WindowOpenDisposition::kNewPopup         ? "newTab"
                      : disposition == WindowOpenDisposition::kNewWindow        ? "window"
                      : disposition == WindowOpenDisposition::kNewBackgroundTab ? "behind"
                      : disposition == WindowOpenDisposition::kNewSplitView     ? "split"
                                                                                : nullptr;
    NoteOpenedLink(source, url, /*click=*/true, initiator_origin, referrer);
    return user_gesture && how && CraView::OpensPeek(source, url, how, keeps_opener);
  };
  g_block_request = &BlocksRequest;
  g_rules_let = &RulesLet;
  g_download_opens = [](content::WebContents* source, const GURL& url, const std::optional<url::Origin>& initiator_origin) {
    NoteLink(source, url, /*click=*/false, initiator_origin, content::Referrer());
    return CraView::OpensPeek(source, url, "download");
  };
  g_outside_link = [](const GURL& url) { return CraView::OpensOutside(url); };
  InstallTaskbar();
  g_external_link = [](const GURL& url, bool from_page, bool user_gesture) {
    if (!IsOwnLink(url)) {
      return false;
    }
    // A page can't ask by itself.
    if (!from_page || user_gesture) {
      CraView::OpensOutside(url, from_page);
    }
    return true;
  };
  g_closing_without_asking = &CraView::ClosesUnasked;
  g_asks_about_downloads = [](BrowserWindowInterface* browser) {
    CraView* view = CraView::ForBrowser(browser);
    return view && ShellLibrary::Get().Send(view->window(), R"({"do":"lastCloses"})");
  };
  g_is_cra = [](const BrowserWindowInterface* browser) { return CraView::ShowingFor(browser) != nullptr; };
  g_page_window = &CraView::PageWindow;
  g_page_menu_built = &BuildPageMenu;
  g_page_dragged_over = &PageDraggedOver;
  g_menu_comes_up = &MenuComesUp;
  g_starts_away = &WindowsStartAway;
  g_page_menu_command = &RunPageMenu;
  g_test_copy = base::Environment::Create()->HasVar("CRA_DATA_DIR");
  InstallPageAsks();
  InstallPageTells();
  InstallPagePlaces();
  InstallPopupFrames();
  InstallSidePanels();
  InstallDevToolsHandle();
  g_document_factories = &AddMediaFactory;
  g_boost_tint = &BoostTint;
  g_split = [](BrowserWindowInterface* browser, content::WebContents* from, const GURL& url) {
    CraView* view = CraView::ShowingFor(browser);
    if (view) {
      view->Split(from, url);
    }
    return view != nullptr;
  };
  g_window_name = [](const BrowserWindowInterface* browser) -> const char* {
    CraView* view = g_small_windows_named ? CraView::ForBrowser(browser) : nullptr;
    return !view ? nullptr : view->little() ? "yor-little" : view->fixed() ? "yor-settings" : nullptr;
  };
  g_window_place = [](const BrowserWindowInterface* browser, gfx::Rect* bounds) {
    CraView* view = CraView::ForBrowser(browser);
    if (!view || view->first_frame().IsEmpty()) {
      return false;
    }
    *bounds = view->first_frame();
    return true;
  };
  g_window_closing = [](BrowserWindowInterface* browser) {
    if (CraView* view = CraView::ForBrowser(browser)) {
      view->HandOver();
    }
  };
  g_front = [](BrowserWindowInterface* browser) -> BrowserWindowInterface* {
    CraView* view = CraView::ForBrowser(browser) ? nullptr : CraView::ShowingFor(browser);
    return view ? view->browser() : nullptr;
  };
  g_out_of_sight = &CraView::IsOutOfSight;
  g_popup_anchor = [](BrowserWindowInterface* browser, bool* from_right) -> views::View* {
    CraView* view = CraView::ShowingFor(browser);
    return view ? view->PopupAnchor(from_right) : nullptr;
  };
  g_bubble_anchor = [](const views::View* in) -> views::View* {
    CraView* view = CraView::ShowingFor(in);
    return view ? view->BubbleAnchor() : nullptr;
  };
}

}  // namespace cra_desktop
