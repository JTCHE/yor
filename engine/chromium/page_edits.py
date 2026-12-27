"""What pages and their privacy need of Chrome's own files on Windows and Linux, as edits for apply-desktop.py: (file,
Chrome's text, Cra's). Chrome's text must be there exactly once."""
import mac_patches

INCLUDE = '#include "chrome/browser/cra_desktop_hooks.h"\n'
HERE = '#include "chrome/browser/cra_desktop_hooks.h"  // nogncheck: Cra\'s layer\n'
DIALOGS = "components/javascript_dialogs/app_modal_dialog_manager.cc"
UNLOAD = "chrome/browser/ui/unload_controller.cc"
PROFILE = "chrome/browser/profiles/profile_impl.cc"
PROGRAMS = "chrome/browser/ui/views/external_protocol_dialog.cc"
MENUS = "chrome/browser/ui/views/tab_contents/chrome_web_contents_view_delegate_views.cc"
MENU = "chrome/browser/renderer_context_menu/render_view_context_menu.cc"
VIEW = "content/browser/renderer_host/render_widget_host_view_aura.cc"
ASKS = "chrome/browser/ui/views/javascript_tab_modal_dialog_view_views.cc"
ASKED = "chrome/browser/ui/javascript_dialogs/javascript_tab_modal_dialog_manager_delegate_desktop.cc"
PASSWORDS = "chrome/browser/ui/views/passwords/password_bubble_view_base.cc"
TAB_DIALOGS = "chrome/browser/ui/views/tab_dialogs_views.cc"
DELEGATE = "chrome/browser/ui/browser_web_contents_delegate/browser_web_contents_delegate.cc"
OS_LINKS = "chrome/browser/custom_handlers/chrome_protocol_handler_registry_delegate.cc"
TAKEN = "chrome/browser/ui/exclusive_access/exclusive_access_manager.cc"
SWIPE = "content/browser/web_contents/aura/gesture_nav_simple.cc"
WIDEVINE = "chrome/common/media/cdm_registration"
WIDEVINE_NOTE = "chrome/common/media/component_widevine_cdm_hint_file_linux.cc"
SPELLING = "chrome/browser/spellchecker/spellcheck_hunspell_dictionary.cc"
FRAMES = "chrome/renderer/chrome_render_frame_observer"

# A script that runs in a frozen page: Blink's part of the Mac's patch. What asks for one is below (CraAsk).
ASLEEP = [each for each in mac_patches.hunks((mac_patches.HERE / "cra-native-scripts.patch").read_text()) if each[0].startswith("third_party/blink/")]

EDITS = ASLEEP + [
    # Whether a hidden page can be put to sleep is asked of the page itself, and Chromium freezes those: a frozen page keeps what the browser
    # sends to its frame, and the scripts it is sent, until it thaws (#2674). This way in is not of the frame's own queue.
    ("chrome/common/chrome_render_frame.mojom", 'import "mojo/public/mojom/base/unguessable_token.mojom";\n',
     'import "mojo/public/mojom/base/unguessable_token.mojom";\nimport "mojo/public/mojom/base/values.mojom";\n'),
    ("chrome/common/chrome_render_frame.mojom", "                  url.mojom.Url page_url);\n};\n",
     "                  url.mojom.Url page_url);\n\n"
     "  // Cra: what `javascript` gives in the browser's own world, or the page's; none when it fails.\n"
     "  CraAsk(mojo_base.mojom.BigString16 javascript, bool main_world)\n      => (mojo_base.mojom.Value value);\n};\n"),
    (FRAMES + ".h", "  void SetShouldDeferMediaLoad(bool should_defer) override;\n",
     "  void SetShouldDeferMediaLoad(bool should_defer) override;\n"
     "  void CraAsk(const std::u16string& javascript,\n              bool main_world,\n              CraAskCallback callback) override;\n"),
    (FRAMES + ".cc", '#include "base/trace_event/trace_event.h"\n', '#include "base/trace_event/trace_event.h"\n#include "base/values.h"\n'),
    (FRAMES + ".cc", '#include "extensions/buildflags/buildflags.h"\n',
     '#include "extensions/buildflags/buildflags.h"\n#include "mojo/public/cpp/bindings/callback_helpers.h"\n'),
    (FRAMES + ".cc", '#include "third_party/blink/public/platform/browser_interface_broker_proxy.h"\n',
     '#include "third_party/blink/public/mojom/script/script_evaluation_params.mojom-shared.h"\n'
     '#include "third_party/blink/public/platform/browser_interface_broker_proxy.h"\n'),
    (FRAMES + ".cc", '#include "third_party/blink/public/web/web_security_policy.h"\n',
     '#include "third_party/blink/public/web/web_scoped_run_while_frozen.h"\n#include "third_party/blink/public/web/web_script_source.h"\n'
     '#include "third_party/blink/public/web/web_security_policy.h"\n'),
    (FRAMES + ".cc", "void ChromeRenderFrameObserver::OnRenderFrameObserverRequest(\n",
     "void ChromeRenderFrameObserver::CraAsk(const std::u16string& javascript,\n                                       bool main_world,\n"
     "                                       CraAskCallback callback) {\n"
     "  blink::WebLocalFrame* frame = render_frame()->GetWebFrame();\n"
     "  if (!frame || frame->IsProvisional()) {\n    std::move(callback).Run(base::Value());\n    return;\n  }\n"
     "  blink::WebScriptSource source(blink::WebString::FromUtf16(javascript));\n"
     "  auto done = mojo::WrapCallbackWithDefaultInvokeIfNotRun(\n      base::BindOnce(\n"
     "          [](CraAskCallback callback, std::optional<base::Value> value,\n             base::TimeTicks) {\n"
     "            std::move(callback).Run(value ? std::move(*value) : base::Value());\n          },\n"
     "          std::move(callback)),\n      std::optional<base::Value>(), base::TimeTicks());\n"
     "  blink::WebScopedRunWhileFrozen run_while_frozen;\n"
     "  frame->RequestExecuteScript(\n"
     "      main_world ? static_cast<int32_t>(content::ISOLATED_WORLD_ID_GLOBAL)\n"
     "                 : static_cast<int32_t>(ISOLATED_WORLD_ID_CHROME_INTERNAL),\n"
     "      base::span_from_ref(source),\n      blink::mojom::UserActivationOption::kDoNotActivate,\n"
     "      blink::mojom::EvaluationTiming::kSynchronous,\n      blink::mojom::LoadEventBlockingOption::kDoNotBlock, std::move(done),\n"
     "      blink::BackForwardCacheAware::kAllow,\n      blink::mojom::WantResultOption::kWantResult,\n"
     "      blink::mojom::PromiseResultOption::kDoNotWait,\n      /*script_injector_id=*/blink::WebString());\n}\n\n"
     "void ChromeRenderFrameObserver::OnRenderFrameObserverRequest(\n"),
    (FRAMES + ".cc", '#include "base/command_line.h"\n', '#include "base/command_line.h"\n#include "base/containers/span.h"\n'),
    # Not asked of Google at rest, on top of the Mac's patches/ungoogled: whether its AI search may be offered in an address
    # bar Cra doesn't have, and a connection to the search engine kept open in case of a search.
    ("components/omnibox/browser/aim_eligibility_service_features.cc",
     "BASE_FEATURE(kAimServerRequestOnStartupEnabled,\n             base::FEATURE_ENABLED_BY_DEFAULT);\n",
     "BASE_FEATURE(kAimServerRequestOnStartupEnabled,\n             base::FEATURE_DISABLED_BY_DEFAULT);\n"),
    ("chrome/browser/navigation_predictor/search_engine_preconnector.cc",
     "BASE_FEATURE(kPreconnectToSearch, base::FEATURE_ENABLED_BY_DEFAULT);\n",
     "BASE_FEATURE(kPreconnectToSearch, base::FEATURE_DISABLED_BY_DEFAULT);\n"),
    # Which Google accounts the cookies hold, asked at every start as the browser's own sign-in would need: only with an account in
    # the browser's own sign-in. A Google sign-in in a page still has it looked at (its cookie changes).
    ("components/signin/internal/identity_manager/gaia_cookie_manager_service.cc",
     "  if (list_accounts_stale_) {\n    // `ListAccounts()` doesn't mean a change has happened",
     "  if (list_accounts_stale_ && !token_service_->GetAccounts().empty()) {\n    // `ListAccounts()` doesn't mean a change has happened"),
    # The dictionaries that come with Cra (cra_desktop/BUILD.gn); Google's server is asked for the other languages alone. On
    # Windows the folder beside the program is Chrome's own place for them, and Windows checks the spelling itself.
    (SPELLING, "      spellcheck::GetVersionedFileName(language, dict_dir);\n\n  return OpenDictionaryFile(task_runner, dict_path);\n",
     "      spellcheck::GetVersionedFileName(language, dict_dir);\n"
     "#if BUILDFLAG(IS_LINUX)\n  base::FilePath program;\n"
     "  if (!base::PathExists(dict_path) && base::PathService::Get(base::DIR_EXE, &program)) {\n"
     "    const base::FilePath own = program.Append(\"Dictionaries\").Append(dict_path.BaseName());\n"
     "    if (base::PathExists(own)) {\n      dict_path = own;\n    }\n  }\n#endif\n\n"
     "  return OpenDictionaryFile(task_runner, dict_path);\n"),
    # patches/cra-close-without-asking: a page the shell closes has been asked.
    (DIALOGS, '#include "components/javascript_dialogs/app_modal_dialog_manager_delegate.h"\n',
     HERE + '#include "components/javascript_dialogs/app_modal_dialog_manager_delegate.h"\n'),
    (DIALOGS, "  // Build the dialog message. We explicitly do _not_ allow the webpage to\n",
     "  if (cra_desktop::g_closing_without_asking && cra_desktop::g_closing_without_asking(web_contents)) {\n"
     "    std::move(callback).Run(true, std::u16string());\n    return;\n  }\n\n"
     "  // Build the dialog message. We explicitly do _not_ allow the webpage to\n"),
    # The last window closed while files download: Cra's own question.
    (UNLOAD, '#include "chrome/browser/ui/unload_controller.h"\n', '#include "chrome/browser/ui/unload_controller.h"\n' + INCLUDE),
    (UNLOAD, "  // `CanCloseWithInProgressDownloads()` may trigger a modal dialog.\n",
     "  if (int count = 0; cra_desktop::g_asks_about_downloads &&\n"
     "                     OkToCloseWithInProgressDownloads(&count) == DownloadCloseType::kBrowserShutdown &&\n"
     "                     cra_desktop::g_asks_about_downloads(browser_)) {\n    return WarnBeforeClosingResult::kDoNotClose;\n  }\n\n"
     "  // `CanCloseWithInProgressDownloads()` may trigger a modal dialog.\n"),
    # patches/cra-session-cookies: Cra restores its own tabs, so a site's sign-in kept in a session cookie lasts too.
    (PROFILE, '#include "chrome/browser/profiles/profile_impl.h"\n', '#include "chrome/browser/profiles/profile_impl.h"\n' + INCLUDE),
    (PROFILE, "bool ProfileImpl::ShouldRestoreOldSessionCookies() {\n#if BUILDFLAG(IS_ANDROID)\n",
     "bool ProfileImpl::ShouldRestoreOldSessionCookies() {\n  if (cra_desktop::g_takes_window) {\n    return true;\n  }\n#if BUILDFLAG(IS_ANDROID)\n"),
    (PROFILE, "          features::kClearSessionStorageDiskStateOnStartup)) {\n    return false;\n  }\n",
     "          features::kClearSessionStorageDiskStateOnStartup) ||\n      cra_desktop::g_takes_window /* as the cookies */) {\n    return false;\n  }\n"),
    # The link under the pointer.
    ("chrome/browser/ui/browser_web_contents_delegate/browser_web_contents_delegate.cc",
     "                                                 const GURL& url) {\n  std::vector<StatusBubble*> status_bubbles =\n",
     "                                                 const GURL& url) {\n"
     "  if (cra_desktop::g_target_url && cra_desktop::g_target_url(source, url)) {\n    return;\n  }\n"
     "  std::vector<StatusBubble*> status_bubbles =\n"),
    # A window that changes under a pointer at rest has it moved there again, for what it is over now. Wayland tells no window where
    # it is, so all are at the same place: one window's pointer lit up the same row in the others. Only in the window it is in.
    ("ui/aura/window_event_dispatcher.cc",
     "  gfx::Point mouse_location = display::Screen::Get()->GetCursorScreenPoint();\n  ConvertPointFromScreen(&mouse_location);\n",
     "  gfx::Point mouse_location = display::Screen::Get()->GetCursorScreenPoint();\n"
     "#if BUILDFLAG(IS_LINUX)\n  if (Window* const under = display::Screen::Get()->GetWindowAtScreenPoint(mouse_location);\n"
     "      !under || under->GetRootWindow() != window()) {\n    return details;\n  }\n#endif\n"
     "  ConvertPointFromScreen(&mouse_location);\n"),
    # Speech in a page is recognised here by a model Chromium fetches from Google as a page first asks. Nothing is fetched in this
    # version: the page hears that its language isn't there.
    ("components/soda/soda_installer.h", "  bool never_download_soda_for_testing_ = false;\n", "  bool never_download_soda_for_testing_ = true;\n"),
    ("chrome/browser/accessibility/soda_installer_impl.cc",
     "  if (never_download_soda_for_testing_) {\n    return;\n  }\n\n  speech::LanguageCode locale = speech::GetLanguageCode(language);\n",
     "  speech::LanguageCode locale = speech::GetLanguageCode(language);\n"
     "  if (never_download_soda_for_testing_) {\n    NotifyOnSodaInstallError(locale, ErrorCode::kUnspecifiedError);\n    return;\n  }\n"),
    # Chrome asks a call for its window as its tab is left, and so does Cra, before or after: its handler ran twice.
    ("chrome/browser/picture_in_picture/auto_picture_in_picture_tab_helper.cc",
     "  cra_hidden_ = true;\n  MaybeEnterAutoPictureInPicture();\n",
     "  const bool asked = auto_picture_in_picture_activation_time_ > clock_->NowTicks();\n"
     "  cra_hidden_ = true;\n  if (!asked) {\n    MaybeEnterAutoPictureInPicture();\n  }\n"),
    ("chrome/browser/picture_in_picture/auto_picture_in_picture_tab_helper.cc",
     "  } else {\n    auto* active_contents = tab_observer_helper_->GetActiveWebContents();\n",
     "  } else if (!cra_hidden_) {\n    auto* active_contents = tab_observer_helper_->GetActiveWebContents();\n"),
    ("chrome/browser/picture_in_picture/auto_picture_in_picture_tab_helper.cc",
     "  cra_hidden_ = false;\n  // We're the newly active tab",
     "  cra_hidden_ = false;\n  auto_picture_in_picture_activation_time_ = base::TimeTicks();\n  // We're the newly active tab"),
    # An agent's page is no tab, and only a tab's had Page.printToPDF: page_pdf found nothing.
    ("chrome/browser/devtools/chrome_devtools_session.cc",
     "  if (agent_host->GetWebContents() &&\n      (agent_host->GetType() == content::DevToolsAgentHost::kTypePage ||\n       agent_host->GetType() == content::DevToolsAgentHost::kTypeFrame)) {\n",
     "  if (agent_host->GetWebContents() && !page_handler_ && channel->GetClient()->IsTrusted() &&\n"
     "      agent_host->GetType() == content::DevToolsAgentHost::kTypeOther) {\n"
     "    page_handler_ = std::make_unique<PageHandler>(agent_host, agent_host->GetWebContents(), dispatcher(), /*is_trusted=*/true);\n  }\n"
     "  if (agent_host->GetWebContents() &&\n      (agent_host->GetType() == content::DevToolsAgentHost::kTypePage ||\n       agent_host->GetType() == content::DevToolsAgentHost::kTypeFrame)) {\n"),
    # A page holds its first picture until it has content, 4 s at most (the Mac's patch), and a frame's isn't its own: one of a frame and
    # a script alone (a game, a sign-in, "are you human?") stayed white, and took no wheel, for all of it. Its script is no content.
    ("third_party/blink/renderer/core/frame/local_frame_view.cc",
     '#include "third_party/blink/renderer/core/html/html_iframe_element.h"\n',
     '#include "third_party/blink/renderer/core/html/html_iframe_element.h"\n'
     '#include "third_party/blink/renderer/core/html/html_script_element.h"\n'
     '#include "third_party/blink/renderer/core/html/html_style_element.h"\n'),
    ("third_party/blink/renderer/core/frame/local_frame_view.cc",
     "  for (const Node* child = body->firstChild(); child;\n       child = child->nextSibling()) {\n"
     "    if (const auto* text = DynamicTo<Text>(child)) {\n",
     "  bool frames = false, scripts = false;\n"
     "  for (const Node* child = body->firstChild(); child;\n       child = child->nextSibling()) {\n"
     "    if (IsA<HTMLScriptElement>(*child) || IsA<HTMLStyleElement>(*child)) {\n      scripts = true;\n      continue;\n    }\n"
     "    frames = frames || IsA<HTMLIFrameElement>(*child);\n"
     "    if (const auto* text = DynamicTo<Text>(child)) {\n"),
    ("third_party/blink/renderer/core/frame/local_frame_view.cc",
     "    return false;\n  }\n  return true;\n}\n\n}  // namespace\n\n// The maximum number of updatePlugins",
     "    return false;\n  }\n  // Without a frame, the script is what draws the page.\n  return frames || !scripts;\n}\n\n}  // namespace\n\n// The maximum number of updatePlugins"),
    # Cra's toast says the zoom, whatever changed it: a shortcut, Chrome's own or Ctrl and the wheel.
    ("chrome/browser/ui/browser_commands.cc",
     "  zoom::PageZoom::Zoom(browser->GetTabStripModel()->GetActiveWebContents(),\n                       zoom);\n}\n",
     "  zoom::PageZoom::Zoom(browser->GetTabStripModel()->GetActiveWebContents(),\n                       zoom);\n"
     "  if (cra_desktop::g_zoomed) {\n    cra_desktop::g_zoomed(browser->GetTabStripModel()->GetActiveWebContents());\n  }\n}\n"),
    ("chrome/browser/ui/views/frame/browser_view.cc",
     "  toolbar_button_provider()->ZoomChangedForActiveTab(can_show_bubble &&\n",
     "  can_show_bubble = can_show_bubble && !(cra_desktop::g_is_cra && cra_desktop::g_is_cra(browser_.get()));\n"
     "  toolbar_button_provider()->ZoomChangedForActiveTab(can_show_bubble &&\n"),
    # "Open <program>?" is Cra's sheet.
    (PROGRAMS, '#include "chrome/browser/ui/views/external_protocol_dialog.h"\n',
     '#include "chrome/browser/ui/views/external_protocol_dialog.h"\n' + INCLUDE),
    (PROGRAMS, "  // Windowing system takes ownership.\n  new ExternalProtocolDialog(",
     "  if (cra_desktop::g_open_app && cra_desktop::g_open_app(web_contents, url, initiating_origin, initiator_document, program_name)) {\n"
     "    return;\n  }\n\n  // Windowing system takes ownership.\n  new ExternalProtocolDialog("),
    # patches/cra-page-menu.
    # An agent's right click is the page's alone (cra_desktop/agents.h).
    (MENUS, '#include "chrome/browser/ui/views/tab_contents/chrome_web_contents_view_delegate_views.h"\n',
     '#include "chrome/browser/ui/views/tab_contents/chrome_web_contents_view_delegate_views.h"\n' + INCLUDE),
    (MENUS, "  BuildMenuAsync(render_frame_host, params,\n                 base::BindOnce(&ChromeWebContentsViewDelegateViews::ShowMenu,\n",
     "  if (auto* page = content::WebContents::FromRenderFrameHost(&render_frame_host);\n"
     "      cra_desktop::g_menu_comes_up && !cra_desktop::g_menu_comes_up(page)) {\n    page->NotifyContextMenuClosed(GURL());\n    return;\n  }\n"
     "  BuildMenuAsync(render_frame_host, params,\n                 base::BindOnce(&ChromeWebContentsViewDelegateViews::ShowMenu,\n"),
    (MENU, '#include "chrome/browser/renderer_context_menu/render_view_context_menu.h"\n',
     '#include "chrome/browser/renderer_context_menu/render_view_context_menu.h"\n' + INCLUDE),
    (MENU, "        !took_simplified_page_items_path) {\n      AppendReadAnythingItem();\n    }\n  }\n}\n",
     "        !took_simplified_page_items_path) {\n      AppendReadAnythingItem();\n    }\n  }\n\n"
     "  if (cra_desktop::g_page_menu_built) {\n    cra_desktop::g_page_menu_built(source_web_contents_, params_, &menu_model_);\n  }\n}\n"),
    (MENU, "bool RenderViewContextMenu::IsCommandIdEnabled(int id) const {\n",
     "bool RenderViewContextMenu::IsCommandIdEnabled(int id) const {\n"
     "  if (id == cra_desktop::kMenuOpenLinkSplitView || id == cra_desktop::kMenuOpenLinkLittleWindow ||\n"
     "      id == cra_desktop::kMenuCaptureImage || id == cra_desktop::kMenuTranslatePage || id == cra_desktop::kMenuTranslateSelection) {\n    return true;\n  }\n"),
    (MENU, "void RenderViewContextMenu::ExecuteCommand(int id, int event_flags) {\n",
     "void RenderViewContextMenu::ExecuteCommand(int id, int event_flags) {\n"
     "  if (cra_desktop::g_page_menu_command && cra_desktop::g_page_menu_command(source_web_contents_, params_, id)) {\n"
     "    command_executed_ = true;\n    return;\n  }\n"),
    # A page's language is told by CLD3, in its own process: Chrome's newer reader waits for a model from Google that never comes.
    ("components/translate/content/renderer/translate_agent.cc",
     "  } else if (translate::IsTFLiteLanguageDetectionEnabled()) {\n    // Use TFLite and page contents",
     "  } else if (translate::IsTFLiteLanguageDetectionEnabled() && translate_language_detection_model_->IsAvailable()) {\n    // Use TFLite and page contents"),
    # patches/cra-page-window-bounds: beside the sidebar, outerWidth - innerWidth looks like open DevTools to a site.
    (VIEW, '#include "content/browser/renderer_host/render_widget_host_view_aura.h"\n',
     '#include "content/browser/renderer_host/render_widget_host_view_aura.h"\n\n' + HERE),
    (VIEW, "gfx::Rect RenderWidgetHostViewAura::GetBoundsInScreen() {\n",
     "gfx::Rect RenderWidgetHostViewAura::GetBoundsInScreen() {\n"
     "  if (gfx::Rect column; widget_type_ == WidgetType::kFrame && cra_desktop::g_page_window &&\n"
     "                        cra_desktop::g_page_window(window_, &column)) {\n    return column;\n  }\n"),
    # A page's alert(), confirm() and prompt() in Cra's sheet, over the page (patches/cra-native-page-dialogs).
    (ASKS, '#include "chrome/browser/ui/views/javascript_tab_modal_dialog_view_views.h"\n',
     '#include "chrome/browser/ui/views/javascript_tab_modal_dialog_view_views.h"\n\n#include "cra_desktop/page_ask_hook.h"\n'),
    (ASKS, "    base::OnceClosure dialog_force_closed_callback) {\n  return (new JavaScriptTabModalDialogViewViews(\n",
     "    base::OnceClosure dialog_force_closed_callback) {\n"
     "  if (cra_desktop::g_page_dialog) {\n"
     "    if (auto asked = cra_desktop::g_page_dialog(web_contents_, title, dialog_type, message_text, default_prompt_text, dialog_callback)) {\n"
     "      return asked;\n    }\n  }\n  return (new JavaScriptTabModalDialogViewViews(\n"),
    (ASKED, '#include "chrome/browser/profiles/profile.h"\n', INCLUDE + '#include "chrome/browser/profiles/profile.h"\n'),
    (ASKED, "bool JavaScriptTabModalDialogManagerDelegateDesktop::IsWebContentsForemost() {\n",
     "bool JavaScriptTabModalDialogManagerDelegateDesktop::IsWebContentsForemost() {\n"
     "  if (cra_desktop::g_page_in_sight && cra_desktop::g_page_in_sight(web_contents_)) {\n    return true;\n  }\n"),
    # The window a page asks for with a size (a sign-in) is a tab of Cra's, or a Peek, never a window of Chrome's.
    (DELEGATE, "  if (disposition == ui::mojom::WindowOpenDisposition::kNewSplitView &&\n      !user_gesture) {\n",
     "  if (disposition == ui::mojom::WindowOpenDisposition::kNewPopup && source && cra_desktop::g_is_page && cra_desktop::g_is_page(source)) {\n"
     "    disposition = ui::mojom::WindowOpenDisposition::kNewForegroundTab;\n  }\n\n"
     "  if (disposition == ui::mojom::WindowOpenDisposition::kNewSplitView &&\n      !user_gesture) {\n"),
    (DELEGATE, "  chrome::ConfigureTabGroupForNavigation(popup_delegate->nav_params());\n",
     "  if (NavigateParams* asked = popup_delegate->nav_params(); asked->disposition == ui::mojom::WindowOpenDisposition::kNewPopup && source &&\n"
     "                                                            cra_desktop::g_is_page && cra_desktop::g_is_page(source)) {\n"
     "    asked->disposition = ui::mojom::WindowOpenDisposition::kNewForegroundTab;\n  }\n\n"
     "  chrome::ConfigureTabGroupForNavigation(popup_delegate->nav_params());\n"),
    # A site that asks as it loads to open a kind of link (Gmail) asks in Cra's card too (patches/cra-link-handlers).
    (DELEGATE, "      PageSpecificContentSettingsDelegate::FromWebContents(web_contents);\n  if (!user_gesture) {\n",
     "      PageSpecificContentSettingsDelegate::FromWebContents(web_contents);\n"
     "  if (!user_gesture && !(cra_desktop::g_is_page && cra_desktop::g_is_page(web_contents))) {\n"),
    (OS_LINKS, '#include "build/build_config.h"\n', '#include "build/build_config.h"\n' + INCLUDE),
    (OS_LINKS, "::RegisterWithOSAsDefaultClient(\n    const std::string& protocol,\n    DefaultClientCallback callback) {\n",
     "::RegisterWithOSAsDefaultClient(\n    const std::string& protocol,\n    DefaultClientCallback callback) {\n"
     "  if (cra_desktop::g_test_copy) {\n    std::move(callback).Run(true);\n    return;\n  }\n"),
    # What a page takes, said in Cra's toast (patches/cra-exclusive-access-notice).
    (TAKEN, '#include "chrome/browser/app_mode/app_mode_utils.h"\n', '#include "chrome/browser/app_mode/app_mode_utils.h"\n' + INCLUDE),
    (TAKEN, "    ExclusiveAccessBubbleHideCallback first_hide_callback,\n    bool force_update) {\n",
     "    ExclusiveAccessBubbleHideCallback first_hide_callback,\n    bool force_update) {\n"
     "  if (cra_desktop::g_exclusive_access) {\n"
     "    content::WebContents* tab = fullscreen_controller_.exclusive_access_tab();\n"
     "    if (!tab) {\n      tab = pointer_lock_controller_.exclusive_access_tab();\n    }\n"
     "    if (!tab) {\n      tab = keyboard_lock_controller_.exclusive_access_tab();\n    }\n"
     "    if (cra_desktop::g_exclusive_access(tab, GetExclusiveAccessExitBubbleType(), force_update,\n"
     "                                        fullscreen_controller_.IsFullscreenForBrowser())) {\n"
     "      exclusive_access_context_->UpdateExclusiveAccessBubble(\n"
     "          {.origin = GetExclusiveAccessBubbleOrigin(), .type = EXCLUSIVE_ACCESS_BUBBLE_TYPE_NONE},\n"
     "          std::move(first_hide_callback));\n      return;\n    }\n  }\n"),
    # "Save password?" in Cra's sheet (patches/cra-password-save-prompt).
    (PASSWORDS, '#include "chrome/browser/profiles/profile.h"\n', INCLUDE + '#include "chrome/browser/profiles/profile.h"\n'),
    (PASSWORDS, "void PasswordBubbleViewBase::ShowBubble(content::WebContents* web_contents,\n                                        DisplayReason reason) {\n",
     "void PasswordBubbleViewBase::ShowBubble(content::WebContents* web_contents,\n                                        DisplayReason reason) {\n"
     "  if (cra_desktop::g_password_prompt &&\n"
     "      cra_desktop::g_password_prompt(web_contents, reason == LocationBarBubbleDelegateView::USER_GESTURE)) {\n    return;\n  }\n"),
    (PASSWORDS, "void PasswordBubbleViewBase::CloseCurrentBubble() {\n",
     "void PasswordBubbleViewBase::CloseCurrentBubble() {\n"
     "  if (cra_desktop::g_password_prompt_closes) {\n    cra_desktop::g_password_prompt_closes(nullptr);\n  }\n"),
    (TAB_DIALOGS, '#include "build/build_config.h"\n', '#include "build/build_config.h"\n' + INCLUDE),
    (TAB_DIALOGS, "void TabDialogsViews::HideManagePasswordsBubble() {\n",
     "void TabDialogsViews::HideManagePasswordsBubble() {\n"
     "  if (cra_desktop::g_password_prompt_closes) {\n    cra_desktop::g_password_prompt_closes(web_contents_);\n  }\n"),
    # A swipe back over a page with nothing behind it closes what a link opened (the Mac's ChromiumHistorySwipe.swift).
    (SWIPE, '#include "content/browser/web_contents/aura/gesture_nav_simple.h"\n',
     '#include "content/browser/web_contents/aura/gesture_nav_simple.h"\n\n' + HERE),
    (SWIPE, "// Records user action for the cancelled overscroll.\n",
     "// Cra closes what a link opened; `goes`: the fingers went all the way.\n"
     "bool SwipesBack(WebContents* contents, OverscrollMode mode, bool goes) {\n"
     "  return mode == (base::i18n::IsRTL() ? OVERSCROLL_WEST : OVERSCROLL_EAST) && cra_desktop::g_swipes_back &&\n"
     "         !contents->GetController().CanGoBack() && cra_desktop::g_swipes_back(contents, goes);\n}\n\n"
     "// Records user action for the cancelled overscroll.\n"),
    (SWIPE, "    RecordAction(base::UserMetricsAction(\"Overscroll_Navigated.Back\"));\n  } else {\n",
     "    RecordAction(base::UserMetricsAction(\"Overscroll_Navigated.Back\"));\n"
     "  } else if (SwipesBack(web_contents_, overscroll_mode, /*goes=*/true)) {\n"
     "    // Closed on a later turn.\n  } else {\n"),
    (SWIPE, "      !ShouldNavigateBack(&controller, mode_)) {\n",
     "      !ShouldNavigateBack(&controller, mode_) && !SwipesBack(web_contents_, mode_, /*goes=*/false)) {\n"),
    # On Linux it is told this one.
    (VIEW, "gfx::Rect RenderWidgetHostViewAura::GetBoundsInScreenWithoutTransform() {\n",
     "gfx::Rect RenderWidgetHostViewAura::GetBoundsInScreenWithoutTransform() {\n"
     "  if (gfx::Rect column; widget_type_ == WidgetType::kFrame && cra_desktop::g_page_window &&\n"
     "                        cra_desktop::g_page_window(window_, &column)) {\n    return column;\n  }\n"),
    # Widevine, which Linux loads as it starts or not at all. Chromium's note of where it is holds a whole path, and the profile's
    # folder may have moved since, as Cra's became Yor's: it is beside the note then too.
    (WIDEVINE_NOTE, "  const base::FilePath path(*path_str);\n",
     "  base::FilePath path(*path_str);\n"
     "  if (base::FilePath note; !path.empty() && !base::PathExists(path) &&\n"
     "                           base::PathService::Get(chrome::FILE_COMPONENT_WIDEVINE_CDM_HINT, &note)) {\n"
     "    path = note.DirName().Append(path.BaseName());\n  }\n"),
    # And whether this start found it (cra_desktop/protected_video.cc).
    (WIDEVINE + ".h", "// Register CdmInfo for Content Decryption Modules (CDM) supported.\n",
     "// Cra's: whether this process found one as it started.\ninline bool g_cra_found_cdm = false;\n\n"
     "// Register CdmInfo for Content Decryption Modules (CDM) supported.\n"),
    (WIDEVINE + ".cc", "  AddWidevine(cdms);\n#endif\n", "  AddWidevine(cdms);\n  g_cra_found_cdm = !cdms->empty();\n#endif\n"),
]
