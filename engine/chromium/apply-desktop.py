#!/usr/bin/env python3
"""apply-desktop.py SRC [--check]: put Cra's Windows and Linux bridge into a Chromium checkout: cra_desktop/, its hooks
header, and the few lines of Chrome that call the hooks, on Chrome's own copy of each file (the checkout's HEAD). Again on
the same checkout changes only what changed, so ninja rebuilds only that. --check writes nothing and fails when something is missing or doesn't fit."""
import argparse
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))  # python3 -I leaves the script's folder out
import boost_tint  # noqa: E402
import drag_edits  # noqa: E402
import glass_edits  # noqa: E402
import mac_patches  # noqa: E402
import page_edits  # noqa: E402
import webext_edits  # noqa: E402
import rebrand_strings  # noqa: E402
import safe_browsing_edits  # noqa: E402
import windows_icon  # noqa: E402
import yor_name  # noqa: E402

FRAME = "chrome/browser/ui/views/frame/"
EXTENSIONS = "chrome/browser/ui/views/extensions/"
THEMES = "ui/native_theme/"
INSTALL = "chrome/browser/ui/views/extensions/extension_install_dialog_view.cc"
PERMISSIONS = "chrome/browser/ui/views/permissions/"
DOWNLOADS = "chrome/browser/download/chrome_download_manager_delegate.cc"
PICTURE = "chrome/browser/ui/views/overlay/video_overlay_window_views"
CLIENT = "chrome/browser/chrome_content_browser_client.cc"
TOPLEVEL = "ui/ozone/platform/wayland/host/wayland_toplevel_window.cc"
STARTUP = "chrome/browser/ui/startup/startup_browser_creator_impl.cc"
RULES = "extensions/browser/api/declarative_net_request/ruleset_manager.cc"
REQUESTS = "extensions/browser/api/web_request/web_request_proxying_url_loader_factory.cc"
RENDERER = "chrome/renderer/chrome_content_renderer_client.cc"
THEME = "chrome/app/theme/chromium/"
INCLUDE = '#include "chrome/browser/cra_desktop_hooks.h"\n'

# (file, Chrome's text, Cra's). Chrome's text must be there exactly once.
DELEGATE = "chrome/browser/ui/browser_web_contents_delegate/browser_web_contents_delegate.cc"

# The Mac's own patches first: they are cut for Chrome's text as it is.
EDITS = mac_patches.edits() + glass_edits.edits() + [
    # The desktop entry the package installs: for "default browser", and the windows' icon under Wayland.
    ("base/version_info/nix/version_extra_utils.cc", '  return "chromium-browser.desktop";\n', '  return "yor.desktop";\n'),
    ("chrome/app/chrome_main.cc", '#include "base/base_switches.h"\n',
     '#include "base/base_switches.h"\n#include "cra_desktop/install.h"\n'),
    ("chrome/app/chrome_main.cc",
     "  int rv = content::ContentMain(std::move(params));\n",
     # Once the command line is whole: CHROME_EXTRA_FLAGS is in it, and the folder a headless browser gets when it has none.
     "  cra_desktop::Install();\n  int rv = content::ContentMain(std::move(params));\n"),
    ("chrome/browser/chrome_browser_main.cc", '#include "chrome/browser/chrome_browser_main.h"\n',
     '#include "chrome/browser/chrome_browser_main.h"\n' + INCLUDE),
    ("chrome/browser/chrome_browser_main.cc",
     "  main_parts->AddParts(\n      std::make_unique<ChromeBrowserMainExtraPartsSegmentationPlatform>());\n",
     "  main_parts->AddParts(\n      std::make_unique<ChromeBrowserMainExtraPartsSegmentationPlatform>());\n"
     "  if (cra_desktop::g_make_parts) {\n    main_parts->AddParts(cra_desktop::g_make_parts());\n  }\n"),
    (FRAME + "layout/browser_view_layout.cc", '#include "chrome/browser/ui/views/frame/layout/browser_view_layout.h"\n',
     '#include "chrome/browser/ui/views/frame/layout/browser_view_layout.h"\n' + INCLUDE),
    (FRAME + "layout/browser_view_layout.cc", "  if (browser) {\n    switch (browser->GetType()) {\n",
     "  if (browser) {\n    if (cra_desktop::g_takes_window && cra_desktop::g_takes_window(browser)) {\n"
     "      return cra_desktop::g_make_layout(std::move(delegate), browser, std::move(views));\n    }\n"
     "    switch (browser->GetType()) {\n"),
    (FRAME + "browser_view.cc", '#include "chrome/browser/ui/views/frame/browser_view.h"\n',
     '#include "chrome/browser/ui/views/frame/browser_view.h"\n' + INCLUDE),
    (FRAME + "browser_view.cc",
     "  if (focus_manager->shortcut_handling_suspended()) {\n"
     "    return content::KeyboardEventProcessingResult::NOT_HANDLED;\n  }\n",
     "  if (focus_manager->shortcut_handling_suspended()) {\n"
     "    return content::KeyboardEventProcessingResult::NOT_HANDLED;\n  }\n"
     "  if (cra_desktop::g_key && cra_desktop::g_key(browser_, event, /*unhandled=*/false)) {\n"
     "    return content::KeyboardEventProcessingResult::HANDLED;\n  }\n"),
    (FRAME + "browser_view.cc",
     "bool BrowserView::HandleKeyboardEvent(const NativeWebKeyboardEvent& event) {\n",
     "bool BrowserView::HandleKeyboardEvent(const NativeWebKeyboardEvent& event) {\n"
     "  if (cra_desktop::g_key && cra_desktop::g_key(browser_, event, /*unhandled=*/true)) {\n    return true;\n  }\n"),
    # The pointer over the interface's title bar is the window's, not the page's under it.
    (FRAME + "browser_view.cc",
     "    gfx::NativeView child,\n    const gfx::Point& location) {\n",
     "    gfx::NativeView child,\n    const gfx::Point& location) {\n"
     "  if (gfx::Point at = location; cra_desktop::g_hit_test) {\n"
     "    views::View::ConvertPointToTarget(GetWidget()->GetRootView(), this, &at);\n"
     "    if (cra_desktop::g_hit_test(this, at) != HTNOWHERE) {\n      return false;\n    }\n  }\n"),
    (FRAME + "browser_view.cc",
     "  views::View::ConvertPointToTarget(parent(), this,\n                                    &point_in_browser_view_coords);\n\n"
     "  // Check if the point is in the web_app_frame_toolbar_.",
     "  views::View::ConvertPointToTarget(parent(), this,\n                                    &point_in_browser_view_coords);\n\n"
     "  if (const int part = cra_desktop::g_hit_test ? cra_desktop::g_hit_test(this, point_in_browser_view_coords) : HTNOWHERE;\n"
     "      part != HTNOWHERE) {\n    return part;\n  }\n\n"
     "  // Check if the point is in the web_app_frame_toolbar_."),
    # The interface has the window's own close, minimise and zoom.
    (FRAME + "browser_frame_view_linux.cc", '#include "chrome/browser/ui/views/frame/browser_frame_view_linux.h"\n',
     '#include "chrome/browser/ui/views/frame/browser_frame_view_linux.h"\n' + INCLUDE),
    (FRAME + "browser_frame_view_linux.cc", "  layout->set_view(this);\n",
     "  layout->set_view(this);\n  if (cra_desktop::g_draws_buttons && cra_desktop::g_draws_buttons(browser_view->browser())) {\n"
     "    layout->SetButtonOrdering({}, {});\n    return;\n  }\n"),
    # The same on Windows, where Chrome's buttons are a view over the frame.
    (FRAME + "browser_frame_view_win.cc", '#include "chrome/browser/ui/views/frame/browser_frame_view_win.h"\n',
     '#include "chrome/browser/ui/views/frame/browser_frame_view_win.h"\n' + INCLUDE),
    (FRAME + "browser_frame_view_win.cc", '  TRACE_EVENT0("views.frame", "BrowserFrameViewWin::LayoutCaptionButtons");\n',
     '  TRACE_EVENT0("views.frame", "BrowserFrameViewWin::LayoutCaptionButtons");\n\n'
     "  if (cra_desktop::g_draws_buttons && cra_desktop::g_draws_buttons(GetBrowserView()->browser())) {\n"
     "    caption_button_container_->SetVisible(false);\n    caption_button_container_->SetBounds(width(), 0, 0, 0);\n    return;\n  }\n"),
    # All of the interface's title bar moves the window: its top edge resizes it only on the outermost pixels, corners as well.
    (FRAME + "browser_frame_view_win.cc", "    if (window_component == HTTOP && !IsMaximized()) {\n",
     "    if (cra_desktop::g_draws_buttons && cra_desktop::g_draws_buttons(GetBrowserView()->browser())) {\n"
     "      const bool on_button = frame_component == HTMINBUTTON || frame_component == HTMAXBUTTON || frame_component == HTCLOSE;\n"
     "      const bool resizes = window_component != HTNOWHERE && !IsMaximized() && !browser_widget()->IsFullscreen() &&\n"
     "                           point.y() < cra_desktop::g_top_edge(on_button);\n"
     "      return resizes ? window_component : frame_component;\n    }\n"
     "    if (window_component == HTTOP && !IsMaximized()) {\n"),
    # Cra brings its session back by itself, after a crash too: no bubble that offers to, no window of Chrome's own for each
    # profile that was open, and no bar to have Chromium do it.
    ("chrome/browser/ui/startup/startup_browser_creator.cc", '#include "chrome/browser/ui/startup/startup_browser_creator.h"\n',
     '#include "chrome/browser/ui/startup/startup_browser_creator.h"\n' + INCLUDE),
    ("chrome/browser/ui/startup/startup_browser_creator.cc", "  return ExitTypeService::GetLastSessionExitType(profile) ==\n             ExitType::kCrashed &&\n",
     "  return !cra_desktop::g_takes_window &&\n         ExitTypeService::GetLastSessionExitType(profile) ==\n             ExitType::kCrashed &&\n"),
    # Its icon's menu, while Cra runs (cra_desktop/taskbar.cc).
    ("chrome/browser/ui/startup/startup_browser_creator.cc", "  if (profile_path_info.mode == StartupProfileMode::kError) {\n    return;\n  }\n\n  Profile* profile = nullptr;\n",
     "  if (profile_path_info.mode == StartupProfileMode::kError) {\n    return;\n  }\n"
     "  if (cra_desktop::g_launch && cra_desktop::g_launch(command_line)) {\n    return;\n  }\n\n  Profile* profile = nullptr;\n"),
    ("chrome/browser/win/jumplist.cc", '#include "chrome/browser/win/jumplist.h"\n', '#include "chrome/browser/win/jumplist.h"\n' + INCLUDE),
    ("chrome/browser/win/jumplist.cc", "  return jumplist_updater->AddTasks(items);\n",
     "  if (cra_desktop::g_jump_items) {\n    for (const cra_desktop::JumpItem& row : cra_desktop::g_jump_items()) {\n"
     "      scoped_refptr<ShellLinkItem> link = CreateShellLink(cmd_line_profile_dir);\n"
     "      link->GetCommandLine()->AppendSwitchUTF8(row.name, row.value);\n"
     "      link->set_title(row.title);\n      link->set_icon(chrome_path, icon_index);\n      items.push_back(link);\n    }\n  }\n\n"
     "  return jumplist_updater->AddTasks(items);\n"),
    ("chrome/browser/win/jumplist.h", "  void Shutdown() override;\n\n private:\n",
     "  void Shutdown() override;\n\n  // Cra's rows are others now.\n  void CraItemsChanged() { OnIncognitoAvailabilityChanged(); }\n\n private:\n"),
    ("chrome/browser/ui/startup/infobar_utils.cc", '#include "chrome/browser/ui/startup/infobar_utils.h"\n',
     '#include "chrome/browser/ui/startup/infobar_utils.h"\n' + INCLUDE),
    # Nor any of the bars Chrome opens with, over the first page: pin Chromium to the task bar, make it the default browser or the
    # one for PDFs, open it with Windows, its missing Google keys. Only the warning about a dangerous switch stays.
    ("chrome/browser/ui/startup/infobar_utils.cc", "    ShowBadFlagsPrompt(web_contents);\n  }\n",
     "    ShowBadFlagsPrompt(web_contents);\n  }\n\n  if (cra_desktop::g_takes_window) {\n    return;\n  }\n"),
    # Chrome's own bubbles open under the app menu's button, which ends the browser when neither it nor the window is drawn.
    (FRAME + "app_menu_button.cc", '#include "chrome/browser/ui/views/frame/app_menu_button.h"\n',
     '#include "chrome/browser/ui/views/frame/app_menu_button.h"\n' + INCLUDE),
    (FRAME + "app_menu_button.cc", "  auto* const elements = BrowserElementsViews::From(this);\n  CHECK(elements);\n",
     "  if (views::View* cra = cra_desktop::g_bubble_anchor ? cra_desktop::g_bubble_anchor(this) : nullptr) {\n"
     "    return views::BubbleAnchor(cra);\n  }\n"
     "  auto* const elements = BrowserElementsViews::From(this);\n"
     "  if (cra_desktop::g_takes_window && !(elements && elements->GetElement(kFallbackPopupAnchorElementId))) {\n"
     "    return views::BubbleAnchor();\n  }\n  CHECK(elements);\n"),
    # Windows raises a window after Chromium has asked what covers it, when the window's thread is busy, as while Yor opens: it asks again
    # once the window is raised, or it stays blank.
    (FRAME + "browser_desktop_window_tree_host_win.cc", "      if (window_pos->flags & SWP_SHOWWINDOW && non_client_view) {\n",
     "      if (!(window_pos->flags & SWP_NOZORDER)) {\n"
     "        ::NotifyWinEvent(EVENT_OBJECT_STATECHANGE, GetHWND(), OBJID_WINDOW, CHILDID_SELF);\n      }\n"
     "      if (window_pos->flags & SWP_SHOWWINDOW && non_client_view) {\n"),
    # A profile for each space isn't a person: no picture of one over the task bar's icon.
    (FRAME + "browser_desktop_window_tree_host_win.cc", '#include "chrome/browser/ui/views/frame/browser_desktop_window_tree_host_win.h"\n',
     '#include "chrome/browser/ui/views/frame/browser_desktop_window_tree_host_win.h"\n' + INCLUDE),
    (FRAME + "browser_desktop_window_tree_host_win.cc", "  if (badged) {\n    CHECK(browser_view_);\n",
     "  if (badged && !cra_desktop::g_takes_window) {\n    CHECK(browser_view_);\n"),
    # Crashpad starts before anything has made that folder, makes only the last one itself, and without it ends a process that
    # crashes with no word and no report.
    ("chrome/install_static/install_util.cc", '  return user_data_dir.append(L"\\\\Crashpad");\n',
     '  user_data_dir.append(L"\\\\Crashpad");\n  RecursiveDirectoryCreate(user_data_dir);\n  return user_data_dir;\n'),
    # Chrome starts with the profile of the window last used; an incognito window can be another profile's than Cra's own.
    ("chrome/browser/profiles/profile_manager.cc", '#include "chrome/browser/profiles/profile_manager.h"\n',
     '#include "chrome/browser/profiles/profile_manager.h"\n' + INCLUDE),
    ("chrome/browser/profiles/profile_manager.cc", "  profile_manager_->SetProfileAsLastUsed(browser->GetProfile());\n",
     "  if (cra_desktop::g_takes_window && browser->GetProfile()->IsIncognitoProfile()) {\n    return;\n  }\n\n"
     "  profile_manager_->SetProfileAsLastUsed(browser->GetProfile());\n"),
    # A profile for each space isn't a person: the desktop's shortcut isn't renamed after one.
    ("chrome/browser/profiles/profile_shortcut_manager_win.cc", "  return chrome::IsUsingDefaultOrEnforcedDataDirectory().value_or(false);\n",
     "  return false;  // Cra's profiles are its spaces'.\n"),
    # Its pages' permission prompts are Cra's.
    (PERMISSIONS + "permission_prompt_factory.cc", '#include "chrome/browser/ui/views/permissions/permission_prompt_factory.h"\n',
     '#include "chrome/browser/ui/views/permissions/permission_prompt_factory.h"\n#include "cra_desktop/permission_hook.h"\n'),
    (PERMISSIONS + "permission_prompt_factory.cc", "  if (web_app::AppBrowserController::IsWebApp(GetBrowser(web_contents))) {\n    return CreatePwaPrompt",
     "  if (cra_desktop::g_permission_prompt) {\n    if (auto prompt = cra_desktop::g_permission_prompt(web_contents, delegate)) {\n"
     "      return prompt;\n    }\n  }\n\n"
     "  if (web_app::AppBrowserController::IsWebApp(GetBrowser(web_contents))) {\n    return CreatePwaPrompt"),
    # A plain install is asked in Cra's sheet (patches/cra-extension-install-prompt.patch).
    (INSTALL, '#include "chrome/browser/ui/views/extensions/extension_install_dialog_view.h"\n',
     '#include "chrome/browser/ui/views/extensions/extension_install_dialog_view.h"\n#include "cra_desktop/install_hook.h"\n'),
    (INSTALL, "  gfx::NativeWindow parent_window = show_params->GetParentWindow();\n  auto dialog = std::make_unique<ExtensionInstallDialogView>(",
     "  if (cra_desktop::g_install_prompt && cra_desktop::g_install_prompt(show_params, done_callback, prompt)) {\n    return;\n  }\n\n"
     "  gfx::NativeWindow parent_window = show_params->GetParentWindow();\n  auto dialog = std::make_unique<ExtensionInstallDialogView>("),
    # Extension popups: Chrome's button is never shown in Cra's window, so nothing waits for it to pop out
    # (patches/extension-popup-no-popout-wait.patch), and the popup hangs from Cra's own.
    (EXTENSIONS + "extensions_toolbar_desktop.cc", '#include "chrome/browser/ui/views/extensions/extensions_toolbar_desktop.h"\n',
     '#include "chrome/browser/ui/views/extensions/extensions_toolbar_desktop.h"\n' + INCLUDE),
    (EXTENSIONS + "extensions_toolbar_desktop.cc",
     "  UpdateIconVisibility(action_id);\n  GetAnimatingLayoutManager()->PostOrQueueAction(std::move(closure));\n",
     "  UpdateIconVisibility(action_id);\n"
     "  if (cra_desktop::g_draws_buttons && cra_desktop::g_draws_buttons(browser_)) {\n"
     "    UpdateContainerVisibility();\n    GetAnimatingLayoutManager()->ResetLayout();\n"
     "    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, std::move(closure));\n    return;\n  }\n"
     "  GetAnimatingLayoutManager()->PostOrQueueAction(std::move(closure));\n"),
    (EXTENSIONS + "extension_action_delegate_desktop.cc", '#include "chrome/browser/ui/views/extensions/extension_action_delegate_desktop.h"\n',
     '#include "chrome/browser/ui/views/extensions/extension_action_delegate_desktop.h"\n' + INCLUDE),
    (EXTENSIONS + "extension_action_delegate_desktop.cc",
     "  ExtensionPopup::ShowPopup(\n      browser_, std::move(host),\n"
     "      extensions_container_views_->GetReferenceButtonForPopup(model_->GetId()),\n",
     "  views::BubbleAnchor anchor = extensions_container_views_->GetReferenceButtonForPopup(model_->GetId());\n"
     "  bool from_right = true;\n"
     "  if (views::View* cra = cra_desktop::g_popup_anchor ? cra_desktop::g_popup_anchor(browser_, &from_right) : nullptr) {\n"
     "    anchor = views::BubbleAnchor(cra);\n"
     "    arrow = from_right ? views::BubbleBorder::TOP_RIGHT : views::BubbleBorder::TOP_LEFT;\n  }\n"
     "  ExtensionPopup::ShowPopup(\n      browser_, std::move(host),\n      anchor,\n"),
    # No bubble after an install, as in Arc (patches/extension-install-ui-null-tab.patch).
    ("chrome/browser/ui/extensions/extension_install_ui_desktop.cc", '#include "chrome/browser/ui/extensions/extension_install_ui_desktop.h"\n',
     '#include "chrome/browser/ui/extensions/extension_install_ui_desktop.h"\n' + INCLUDE),
    ("chrome/browser/ui/extensions/extension_install_ui_desktop.cc",
     "  // Extensions aren't enabled by default in incognito so we confirm\n",
     "  if (cra_desktop::g_takes_window && !extension->is_app()) {\n    return;\n  }\n\n"
     "  // Extensions aren't enabled by default in incognito so we confirm\n"),
    # A split view is Cra's own, never Chrome's: its other panes are views of the window's.
    (FRAME + "browser_view.cc", "    contents_views.push_back(inactive_contents_view);\n  }\n  return contents_views;\n",
     "    contents_views.push_back(inactive_contents_view);\n  }\n  for (views::View* child : children()) {\n"
     "    if (auto* pane = views::AsViewClass<ContentsWebView>(child)) {\n      contents_views.push_back(pane);\n    }\n  }\n"
     "  return contents_views;\n"),
    # A page of another profile is in a Chrome window out of sight, and what Chrome shows for it in the one it is seen in.
    (FRAME + "contents_web_view.cc", '#include "chrome/browser/ui/views/frame/contents_web_view.h"\n',
     '#include "chrome/browser/ui/views/frame/contents_web_view.h"\n' + INCLUDE),
    (FRAME + "contents_web_view.cc", "void ContentsWebView::SetWebContents(content::WebContents* web_contents) {\n",
     "void ContentsWebView::SetWebContents(content::WebContents* web_contents) {\n"
     "  if (web_contents && cra_desktop::g_out_of_sight && cra_desktop::g_out_of_sight(this)) {\n    return;\n  }\n"),
    (FRAME + "find_bar_owner_views.cc", '#include "chrome/browser/ui/views/frame/find_bar_owner_views.h"\n',
     '#include "chrome/browser/ui/views/frame/find_bar_owner_views.h"\n' + INCLUDE),
    (FRAME + "find_bar_owner_views.cc", "FindBarOwnerViews::FindBarOwnerViews(BrowserView* browser_view,\n",
     "namespace {\nBrowserView* InSight(BrowserView* view) {\n"
     "  BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(view->browser()) : nullptr;\n"
     "  return front ? BrowserView::GetBrowserViewForBrowser(front) : view;\n}\n}  // namespace\n\n"
     "FindBarOwnerViews::FindBarOwnerViews(BrowserView* browser_view,\n"),
    (FRAME + "find_bar_owner_views.cc", "  return browser_view_->GetWidget();\n", "  return InSight(browser_view_)->GetWidget();\n"),
    (FRAME + "find_bar_owner_views.cc", "  return browser_view_->GetFindBarBoundingBox();\n", "  return InSight(browser_view_)->GetFindBarBoundingBox();\n"),
    (FRAME + "find_bar_owner_views.cc", "  return browser_view_->bounds();\n", "  return InSight(browser_view_)->bounds();\n"),
    (FRAME + "find_bar_owner_views.cc", "  return browser_view_->GetWidgetForAnchoring();\n", "  return InSight(browser_view_)->GetWidgetForAnchoring();\n"),
    # Its find bar is that window's child, and goes before it does.
    ("chrome/browser/ui/find_bar/find_bar_controller.h", "  bool HasFindBar() const { return find_bar_ != nullptr; }\n",
     "  bool HasFindBar() const { return find_bar_ != nullptr; }\n\n  // Until it is asked for again.\n"
     "  void DropFindBar();\n"),
    ("chrome/browser/ui/find_bar/find_bar_controller.cc", "FindBarController::~FindBarController() {\n",
     "void FindBarController::DropFindBar() {\n  if (!find_bar_) {\n    return;\n  }\n  ChangeWebContents(nullptr);\n  find_bar_platform_helper_.reset();\n  find_bar_.reset();\n}\n\n"
     "FindBarController::~FindBarController() {\n"),
    (FRAME + "browser_view.cc", "WebContentsModalDialogHost* BrowserView::GetWebContentsModalDialogHost() {\n",
     "WebContentsModalDialogHost* BrowserView::GetWebContentsModalDialogHost() {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    return GetBrowserViewForBrowser(front)->GetWebContentsModalDialogHost();\n  }\n"),
    (FRAME + "browser_view.cc", "WebContentsModalDialogHost* BrowserView::GetWebContentsModalDialogHostFor(\n    content::WebContents* web_contents) {\n",
     "WebContentsModalDialogHost* BrowserView::GetWebContentsModalDialogHostFor(\n    content::WebContents* web_contents) {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    return GetBrowserViewForBrowser(front)->GetWebContentsModalDialogHostFor(web_contents);\n  }\n"),
    (FRAME + "browser_view.cc", "bool BrowserView::IsFullscreen() const {\n",
     "bool BrowserView::IsFullscreen() const {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    return GetBrowserViewForBrowser(front)->IsFullscreen();\n  }\n"),
    (FRAME + "browser_view.cc", "void BrowserView::ProcessFullscreen(bool fullscreen, const int64_t display_id) {\n",
     "void BrowserView::ProcessFullscreen(bool fullscreen, const int64_t display_id) {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    GetBrowserViewForBrowser(front)->ProcessFullscreen(fullscreen, display_id);\n    FullscreenStateChanged();\n    return;\n  }\n"),
    (FRAME + "browser_view.cc", "void BrowserView::Activate() {\n",
     "void BrowserView::Activate() {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    GetBrowserViewForBrowser(front)->Activate();\n    return;\n  }\n"),
    # Chrome shows the window it opened a link in: a link of the History page would bring out the one kept for another profile.
    (FRAME + "browser_view.cc", "void BrowserView::Show() {\n",
     "void BrowserView::Show() {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    GetBrowserViewForBrowser(front)->Show();\n    return;\n  }\n"),
    (FRAME + "browser_view.cc", "void BrowserView::ShowInactive() {\n",
     "void BrowserView::ShowInactive() {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(browser_.get()) : nullptr) {\n"
     "    GetBrowserViewForBrowser(front)->ShowInactive();\n    return;\n  }\n"),
    # Cra's windows: where each was, and their pages go to another as one closes.
    (FRAME + "browser_view.cc", "  chrome::GetSavedWindowBoundsAndShowState(browser_.get(), bounds, show_state);\n",
     "  chrome::GetSavedWindowBoundsAndShowState(browser_.get(), bounds, show_state);\n"
     "  if (cra_desktop::g_window_place && cra_desktop::g_window_place(browser_.get(), bounds)) {\n"
     "    *show_state = ui::mojom::WindowShowState::kNormal;\n  }\n"
     "  if (cra_desktop::g_starts_away && cra_desktop::g_starts_away()) {\n"
     "    *show_state = ui::mojom::WindowShowState::kMinimized;\n  }\n"),
    (FRAME + "browser_view.cc", "  // Give beforeunload handlers, the user, or policy the chance to cancel the\n",
     "  if (cra_desktop::g_window_closing) {\n    cra_desktop::g_window_closing(browser_.get());\n  }\n\n"
     "  // Give beforeunload handlers, the user, or policy the chance to cancel the\n"),
    ("chrome/browser/renderer_context_menu/render_view_context_menu.cc",
     '#include "chrome/browser/renderer_context_menu/render_view_context_menu.h"\n',
     '#include "chrome/browser/renderer_context_menu/render_view_context_menu.h"\n' + INCLUDE),
    ("chrome/browser/renderer_context_menu/render_view_context_menu.cc",
     "      ui::mojom::WindowOpenDisposition new_tab_disposition =\n          ui::mojom::WindowOpenDisposition::kNewBackgroundTab;\n",
     "      ui::mojom::WindowOpenDisposition new_tab_disposition =\n          cra_desktop::g_links_in_front ? ui::mojom::WindowOpenDisposition::kNewForegroundTab\n"
     "                                        : ui::mojom::WindowOpenDisposition::kNewBackgroundTab;\n"),
    ("chrome/browser/renderer_context_menu/render_view_context_menu.cc",
     "  CHECK(browser->GetType() == BrowserWindowInterface::TYPE_NORMAL);\n\n"
     "  TabStripModel* const tab_strip_model = browser->GetTabStripModel();\n"
     "  tabs::TabInterface* const source_tab =\n",
     "  CHECK(browser->GetType() == BrowserWindowInterface::TYPE_NORMAL);\n"
     "  if (cra_desktop::g_split && cra_desktop::g_split(browser, source_web_contents_, params_.link_url)) {\n    return;\n  }\n\n"
     "  TabStripModel* const tab_strip_model = browser->GetTabStripModel();\n"
     "  tabs::TabInterface* const source_tab =\n"),
    # Scrollbars are the Mac's: over the page while it scrolls, a round thumb alone, wider under the pointer, then gone.
    (THEMES + "features/native_theme_features.cc",
     "constexpr base::FeatureState kOverlayScrollbarFeatureState =\n    base::FEATURE_DISABLED_BY_DEFAULT;\n",
     "constexpr base::FeatureState kOverlayScrollbarFeatureState =\n    base::FEATURE_ENABLED_BY_DEFAULT;\n"),
    (THEMES + "features/native_theme_features.cc", '&kOverlayScrollbar, "mode", ScrollbarMode::kDevice,', '&kOverlayScrollbar, "mode", ScrollbarMode::kOverlay,'),
    (THEMES + "overlay_scrollbar_constants.h", "kOverlayScrollbarIdleThicknessScale = 0.4f;", "kOverlayScrollbarIdleThicknessScale = 0.75f;"),
    (THEMES + "overlay_scrollbar_constants.cc", "  return IsFluentOverlayScrollbarEnabled() ? base::Milliseconds(100)\n", "  return IsFluentOverlayScrollbarEnabled() ? base::Milliseconds(250)\n"),
    (THEMES + "native_theme_fluent.cc", "  return gfx::Size(kScrollbarThickness, kScrollbarButtonSideLength);\n",
     "  return gfx::Size(kScrollbarThickness, use_overlay_scrollbar() ? 0 : kScrollbarButtonSideLength);\n"),
    (THEMES + "native_theme_fluent.cc", "  return (extra_params.is_thumb_minimal_mode && state != kHovered &&\n          state != kPressed)\n",
     "  return (use_overlay_scrollbar() || extra_params.is_thumb_minimal_mode)\n"),
    (THEMES + "native_theme_fluent.cc", "  gfx::Rect track_fill_rect = rect;\n", "  if (use_overlay_scrollbar()) {\n    return;\n  }\n  gfx::Rect track_fill_rect = rect;\n"),
    # Its corners are round, as the Mac's popover's and the interface's panels'.
    (EXTENSIONS + "extension_popup.cc", "  set_use_round_corners(false);\n", "  set_use_round_corners(true);\n  set_corner_radius(12);\n"),
    # The engine's own menus (a page's right click, an extension's) look like the interface's (desktop/ui/src/Menu.svelte).
    ("ui/views/controls/menu/menu_config.cc", "  InitPlatform();\n}\n",
     "  InitPlatform();\n"
     # The interface's fonts (desktop/ui/src/app.css), or else the desktop's.
     "  font_list = context_menu_font_list = gfx::FontList(\n"
     "      {gfx::FontList::FirstAvailableOrFirst(\"SF Pro Text,Inter,Inter Variable,Segoe UI Variable Text,Segoe UI,\" +\n"
     "                                            font_list.GetPrimaryFont().GetFontName())},\n"
     "      gfx::Font::NORMAL, 13, gfx::Font::Weight::NORMAL);\n"
     "  corner_radius = auxiliary_corner_radius = 10;\n"
     # A line around it, on a desktop that composes nothing as well, where it has no shadow; then 5 px to the rows.
     "  use_outer_border = true;\n"
     "  menu_horizontal_border_size = 1;\n"
     "  nonrounded_menu_vertical_border_size = 6;\n"
     "  rounded_menu_vertical_border_size = 6;\n"
     "  minimum_text_item_height = 24;\n"
     "  item_vertical_margin = 3;\n"
     "  item_corner_radius = 5;\n"
     "  item_horizontal_border_padding = 6;\n"
     "  separator_height = 11;\n"
     "  separator_horizontal_border_padding = 14;\n"
     "  icons_in_label = true;\n}\n"),
    ("ui/views/controls/menu/menu_item_view.cc", "gfx::Insets MenuItemView::GetHighlightInsets() const {\n  if (!menu_item_background_.has_value()) {\n    return gfx::Insets();\n  }\n",
     "gfx::Insets MenuItemView::GetHighlightInsets() const {\n  if (!menu_item_background_.has_value()) {\n    return gfx::Insets::VH(0, 5);\n  }\n"),
    ("ui/color/material_ui_color_mixer.cc", "  mixer[kColorPrimaryBackground] = {kColorSysSurface};\n",
     "  if (key.contrast_mode != ColorProviderKey::ContrastMode::kHigh) {\n"
     "    const SkColor words = dark_mode ? SkColorSetRGB(0xEC, 0xEC, 0xEC) : SkColorSetRGB(0x1C, 0x1C, 0x1E);\n"
     "    mixer[kColorMenuBackground] = {dark_mode ? SkColorSetRGB(0x28, 0x28, 0x2A) : SkColorSetRGB(0xF6, 0xF6, 0xF6)};\n"
     "    mixer[kColorMenuItemBackgroundSelected] = {dark_mode ? SkColorSetRGB(0x2F, 0x6F, 0xE0) : SkColorSetRGB(0x2F, 0x7C, 0xF6)};\n"
     "    mixer[kColorMenuItemForeground] = {words};\n"
     "    mixer[kColorMenuItemForegroundSelected] = {SK_ColorWHITE};\n"
     "    mixer[kColorMenuItemForegroundSecondary] = {SkColorSetA(words, 0xA8)};\n"
     "    mixer[kColorMenuBorder] = {dark_mode ? SkColorSetRGB(0x53, 0x53, 0x55) : SkColorSetRGB(0xC5, 0xC5, 0xC5)};\n"
     "    mixer[kColorMenuItemForegroundDisabled] = {SkColorSetA(words, 0x66)};\n"
     "    mixer[kColorMenuSeparator] = {dark_mode ? SkColorSetA(SK_ColorWHITE, 0x21) : SkColorSetA(SK_ColorBLACK, 0x1A)};\n"
     "  }\n"
     "  mixer[kColorPrimaryBackground] = {kColorSysSurface};\n"),
    ("chrome/browser/ui/browser_commands.cc", '#include "chrome/browser/ui/browser_commands.h"\n',
     '#include "chrome/browser/ui/browser_commands.h"\n' + INCLUDE),
    ("chrome/browser/ui/browser_commands.cc", "                 split_tabs::SplitTabCreatedSource source) {\n",
     "                 split_tabs::SplitTabCreatedSource source) {\n"
     "  if (cra_desktop::g_split && cra_desktop::g_split(browser, nullptr, GURL())) {\n    return;\n  }\n"),
    # A page's links that open in a Peek.
    ("chrome/browser/chrome_content_browser_client.cc", '#include "chrome/browser/chrome_content_browser_client.h"\n',
     '#include "chrome/browser/chrome_content_browser_client.h"\n' + INCLUDE),
    ("chrome/browser/chrome_content_browser_client.cc", "  CreateAndAddChromeThrottlesForNavigation(registry);\n",
     "  CreateAndAddChromeThrottlesForNavigation(registry);\n"
     "  if (cra_desktop::g_navigation_throttles) {\n    cra_desktop::g_navigation_throttles(registry);\n  }\n"),
    (DELEGATE, '#include "chrome/browser/ui/browser_web_contents_delegate/browser_web_contents_delegate.h"\n',
     '#include "chrome/browser/ui/browser_web_contents_delegate/browser_web_contents_delegate.h"\n' + INCLUDE),
    (DELEGATE, "  tabs::TabInterface* const source_tab =\n      source ? tabs::TabInterface::MaybeGetFromContents(source) : nullptr;\n",
     "  if (cra_desktop::g_link_open && source && params.is_renderer_initiated &&\n"
     "      cra_desktop::g_link_open(source, params.url, params.disposition, params.user_gesture, /*keeps_opener=*/false,\n"
     "                                 params.initiator_origin, params.referrer)) {\n    return nullptr;\n  }\n\n"
     "  tabs::TabInterface* const source_tab =\n      source ? tabs::TabInterface::MaybeGetFromContents(source) : nullptr;\n"),
    (DELEGATE, "  FullscreenController* fullscreen_controller =\n      exclusive_access_manager_->fullscreen_controller();\n#if BUILDFLAG(IS_MAC)\n",
     "  if (cra_desktop::g_link_open && source && cra_desktop::g_link_open(source, target_url, disposition, user_gesture, new_contents->HasOpener(),\n"
     "                                                          std::nullopt, content::Referrer())) {\n"
     "    return nullptr;\n  }\n\n"
     "  FullscreenController* fullscreen_controller =\n      exclusive_access_manager_->fullscreen_controller();\n#if BUILDFLAG(IS_MAC)\n"),
    (DOWNLOADS, '#include "chrome/browser/download/chrome_download_manager_delegate.h"\n',
     '#include "chrome/browser/download/chrome_download_manager_delegate.h"\n' + INCLUDE),
    (DOWNLOADS, "  // Check whether download is restricted for saved tab groups.\n",
     "  if (cra_desktop::g_download_opens && content_initiated && cra_desktop::g_download_opens(web_contents, url, request_initiator)) {\n"
     "    OnCheckDownloadAllowedFailed(std::move(check_download_allowed_cb));\n    return;\n  }\n\n"
     "  // Check whether download is restricted for saved tab groups.\n"),
    (STARTUP, '#include "chrome/browser/ui/startup/startup_browser_creator_impl.h"\n',
     '#include "chrome/browser/ui/startup/startup_browser_creator_impl.h"\n#include "base/task/sequenced_task_runner.h"\n' + INCLUDE),
    (STARTUP, "  // Launchers that only need to hand a URL to an already-running browser can\n",
     "  // Links other programs open, and nothing else.\n"
     "  if (cra_desktop::g_outside_link &&\n"
     "      std::ranges::all_of(tabs, [](const StartupTab& tab) { return tab.url.SchemeIsHTTPOrHTTPS() || tab.url.SchemeIsFile() || cra_desktop::IsOwnLink(tab.url); })) {\n"
     "    if (process_startup == chrome::startup::IsProcessStartup::kYes) {\n"
     "      // They started Cra: its window opens as without them, and they go where they do while it runs.\n"
     "      for (const StartupTab& tab : tabs) {\n"
     "        base::SequencedTaskRunner::GetCurrentDefault()->PostTask(\n"
     "            FROM_HERE, base::BindOnce([](const GURL& url) { cra_desktop::g_outside_link(url); }, tab.url));\n      }\n"
     "      return OpenTabsInBrowser(browser, process_startup, {StartupTab(GURL(chrome::kChromeUINewTabURL))}, is_active_tab_overwrite);\n    }\n"
     "    if (cra_desktop::g_outside_link(tabs.front().url)) {\n"
     "      for (size_t i = 1; i < tabs.size(); ++i) {\n        cra_desktop::g_outside_link(tabs[i].url);\n      }\n"
     "      return browser ? browser : GetLastActiveBrowserWindowInterfaceWithAnyProfile();\n    }\n  }\n\n"
     "  // Launchers that only need to hand a URL to an already-running browser can\n"),
    # Links of its own (IsOwnLink): from a program, and typed or clicked.
    ("chrome/browser/ui/startup/url_util.cc", '#include "chrome/browser/ui/startup/url_util.h"\n',
     '#include "chrome/browser/ui/startup/url_util.h"\n' + INCLUDE),
    ("chrome/browser/ui/startup/url_util.cc", "      url.spec() == url::kAboutBlankURL) {\n",
     "      url.spec() == url::kAboutBlankURL ||\n      (cra_desktop::g_external_link && cra_desktop::IsOwnLink(url))) {\n"),
    (CLIENT, "  CHECK(content::BrowserThread::CurrentlyOn(content::BrowserThread::UI));\n\n  // Direct launch schemes (google-chrome:, chromium:) are not supported on\n",
     "  CHECK(content::BrowserThread::CurrentlyOn(content::BrowserThread::UI));\n\n"
     "  if (cra_desktop::g_external_link &&\n      cra_desktop::g_external_link(url, initiating_origin.has_value(), has_user_gesture)) {\n    return true;\n  }\n\n"
     "  // Direct launch schemes (google-chrome:, chromium:) are not supported on\n"),
    # A Boost's colours, which boost_tint.py has Blink draw.
    (CLIENT, "  web_prefs->data_saver_enabled = IsDataSaverEnabled(profile);\n",
     "  if (cra_desktop::g_boost_tint && web_contents) {\n    web_prefs->cra_boost_tint = cra_desktop::g_boost_tint(web_contents);\n  }\n"
     "  web_prefs->data_saver_enabled = IsDataSaverEnabled(profile);\n"),
    # The interface's own way to Library ▸ Media's files.
    (CLIENT, "  WebContents* web_contents = WebContents::FromRenderFrameHost(frame_host);\n#endif  // BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(ENABLE_EXTENSIONS_CORE) || \\\n"
     "        // !BUILDFLAG(IS_ANDROID)\n",
     "  WebContents* web_contents = WebContents::FromRenderFrameHost(frame_host);\n#endif  // BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(ENABLE_EXTENSIONS_CORE) || \\\n"
     "        // !BUILDFLAG(IS_ANDROID)\n"
     "  if (cra_desktop::g_document_factories) {\n    cra_desktop::g_document_factories(request_initiator_origin, factories);\n  }\n"),
    # As patches/cra-content-blocking.patch: a blocked frame collapses.
    (REQUESTS, '#include "extensions/browser/api/web_request/web_request_proxying_url_loader_factory.h"\n',
     '#include "extensions/browser/api/web_request/web_request_proxying_url_loader_factory.h"\n'
     '#include "chrome/browser/cra_desktop_hooks.h"  // nogncheck: Cra\'s layer\n'),
    (REQUESTS, "  redirect_url_ = GURL();\n  bool should_collapse_initiator = false;\n",
     "  redirect_url_ = GURL();\n  bool should_collapse_initiator = false;\n"
     "  if (cra_desktop::g_block_request && info_->web_request_type != WebRequestResourceType::MAIN_FRAME) {\n"
     "    const std::optional<url::Origin>* top_frame =\n"
     "        request_.trusted_params ? &request_.trusted_params->isolation_info.top_frame_origin() : nullptr;\n"
     "    if (cra_desktop::g_block_request(request_.url, info_->global_id, top_frame && top_frame->has_value() ? &top_frame->value() : nullptr)) {\n"
     "      OnRequestError(CreateURLLoaderCompletionStatus(net::ERR_BLOCKED_BY_CLIENT, info_->web_request_type == WebRequestResourceType::SUB_FRAME),\n"
     "                     state_on_error);\n      return;\n    }\n  }\n"),
    (RULES, '#include "extensions/browser/api/declarative_net_request/ruleset_manager.h"\n',
     '#include "extensions/browser/api/declarative_net_request/ruleset_manager.h"\n'
     '#include "chrome/browser/cra_desktop_hooks.h"  // nogncheck: Cra\'s layer\n'),
    # A site Cra's rules are off for, from its first request on.
    (RULES, "  // Only extensions enabled in incognito should have access to requests in an\n  // incognito context.\n",
     "  if (cra_desktop::g_rules_let &&\n"
     "      cra_desktop::g_rules_let(ruleset.extension_id, request.parent_routing_id,\n"
     "                               request.initiator && request.web_request_type != WebRequestResourceType::SUB_FRAME ? &*request.initiator : nullptr)) {\n"
     "    return false;\n  }\n\n"
     "  // Only extensions enabled in incognito should have access to requests in an\n  // incognito context.\n"),
    # The network rules' extension (blocking.cc).
    # Google's own extensions for its AI (Gemini in Chrome, AI Mode and its side panel): built in, and running in every profile for
    # Google's sites to talk to.
    ("chrome/browser/extensions/component_loader.cc",
     "  AddAimEligibilityExtension();\n  AddNewTabPageExtension();\n  AddGlicExtension();\n  AddContextualTasksExtension();\n",
     "  AddNewTabPageExtension();\n"),
    ("chrome/browser/extensions/component_extensions_allowlist/allowlist.cc", "      extension_misc::kAimEligibilityExtensionId,\n",
     "      \"nddccjlgchhhajchaphmkffkclfmcemb\",\n      \"odcdicfndfbhfiebokaibmfckicgofip\",\n      extension_misc::kAimEligibilityExtensionId,\n"),
    # Scripts before a document's own (blocking.cc), as Android's web views have them.
    (RENDERER, '#include "components/content_settings/core/common/content_settings_pattern.h"\n',
     '#include "components/content_settings/core/common/content_settings_pattern.h"\n'
     '#include "components/js_injection/renderer/js_communication.h"\n'),
    (RENDERER, "  new prerender::NoStatePrefetchRenderFrameObserver(render_frame);\n",
     "  new prerender::NoStatePrefetchRenderFrameObserver(render_frame);\n  new js_injection::JsCommunication(render_frame);\n"),
    (RENDERER, "void ChromeContentRendererClient::RunScriptsAtDocumentStart(\n    content::RenderFrame* render_frame) {\n",
     "void ChromeContentRendererClient::RunScriptsAtDocumentStart(\n    content::RenderFrame* render_frame) {\n"
     "  if (auto* scripts = js_injection::JsCommunication::Get(render_frame)) {\n"
     "    // One of them may end the frame.\n"
     "    const auto token = render_frame->GetWebFrame()->GetLocalFrameToken();\n"
     "    scripts->RunScripts(js_injection::mojom::DocumentInjectionTime::kDocumentStart);\n"
     "    blink::WebLocalFrame* left = blink::WebLocalFrame::FromFrameToken(token);\n"
     "    if (!left || content::RenderFrame::FromWebFrame(left) != render_frame) {\n      return;\n    }\n  }\n"),
    ("chrome/renderer/BUILD.gn", '    "//components/content_settings/renderer",\n',
     '    "//components/content_settings/renderer",\n    "//components/js_injection/renderer",\n'),
    # Picture in Picture's window has Arc's controls (picture_controls.cc), its size and its place.
    (PICTURE + ".h", "class ToggleMuteButton;\n", "class ToggleMuteButton;\nnamespace cra_desktop {\nclass PictureControls;\n}\n"),
    (PICTURE + ".h", "  raw_ptr<PlaybackImageButton> play_pause_controls_view_ = nullptr;\n",
     "  raw_ptr<PlaybackImageButton> play_pause_controls_view_ = nullptr;\n  raw_ptr<cra_desktop::PictureControls> cra_controls_ = nullptr;\n"),
    (PICTURE + ".cc", '#include "chrome/browser/ui/views/overlay/video_overlay_window_views.h"\n',
     '#include "chrome/browser/ui/views/overlay/video_overlay_window_views.h"\n#include "cra_desktop/picture_hook.h"\n'),
    # Its window had no name on Linux; on a desktop that lays windows out itself it has its own.
    (PICTURE + ".cc", '#include "build/build_config.h"\n',
     '#include "build/build_config.h"\n#include "chrome/browser/cra_desktop_hooks.h"\n#if BUILDFLAG(IS_LINUX)\n'
     '#include "chrome/browser/shell_integration_linux.h"\n#endif\n'),
    (PICTURE + ".cc", "  overlay_window->Init(std::move(params));\n",
     "#if BUILDFLAG(IS_LINUX)\n  params.wm_class_name = cra_desktop::g_small_windows_named ? cra_desktop::kPictureWindowName : shell_integration_linux::GetProgramClassName();\n"
     "  params.wm_class_class = shell_integration_linux::GetProgramClassClass();\n"
     "  params.wayland_app_id = cra_desktop::g_small_windows_named ? cra_desktop::kPictureWindowName : params.wm_class_class;\n#endif\n"
     "  overlay_window->Init(std::move(params));\n"),
    # So has a Little Window.
    (FRAME + "browser_native_widget_aura_linux.cc", '#include "chrome/browser/profiles/profile.h"\n',
     '#include "chrome/browser/cra_desktop_hooks.h"\n#include "chrome/browser/profiles/profile.h"\n'),
    (FRAME + "browser_native_widget_aura_linux.cc", "  return window_class;\n",
     "  if (const char* name = cra_desktop::g_window_name ? cra_desktop::g_window_name(&browser) : nullptr) {\n"
     "    window_class.wm_class_name = window_class.wayland_app_id = name;\n  }\n  return window_class;\n"),
    (PICTURE + ".cc", "      min_size_(kMinWindowSize),\n", "      min_size_(cra_desktop::g_picture_controls ? gfx::Size(224, 126) : kMinWindowSize),\n"),
    # PictureInPictureGesture.grip.
    (PICTURE + ".cc", "gfx::Insets(kOverlayBorderThickness)", "gfx::Insets(cra_desktop::g_picture_controls ? 8 : kOverlayBorderThickness)"),
    (PICTURE + ".cc", "constexpr base::TimeDelta kSeekTime = base::Seconds(10);", "constexpr base::TimeDelta kSeekTime = base::Seconds(15);"),
    (PICTURE + ".cc", "  UpdateMaxSize(work_area);\n\n  const gfx::Rect bounds = GetBounds();\n",
     "  UpdateMaxSize(work_area);\n\n  if (cra_desktop::g_picture_frame && !has_been_shown_ && !natural_size_.IsEmpty()) {\n"
     "    const gfx::Rect frame = cra_desktop::g_picture_frame(natural_size_, work_area);\n"
     "    UpdateLayerBoundsWithLetterboxing(frame.size());\n    return frame;\n  }\n\n  const gfx::Rect bounds = GetBounds();\n"),
    (PICTURE + ".cc", "      gfx::Size(work_area.width() * 0.8, work_area.height() * 0.8);\n",
     "      gfx::Size(work_area.width() * 0.8, work_area.height() * 0.8);\n  if (cra_desktop::g_picture_controls) {\n    new_max_size = work_area.size();\n  }\n"),
    (PICTURE + ".cc", "  const bool wanted_visibility =\n      !IsOverlayViewShown() && force_controls_visible_.value_or(is_visible);\n",
     "  const bool wanted_visibility =\n      !IsOverlayViewShown() && force_controls_visible_.value_or(is_visible);\n"
     "  if (cra_controls_) {\n    cra_controls_->Show(wanted_visibility, should_animate);\n  }\n"),
    (PICTURE + ".cc", "  if (!AreControlsVisible()) {\n    return false;\n  }\n",
     "  if (cra_controls_) {\n    return cra_controls_->Takes(point);\n  }\n  if (!AreControlsVisible()) {\n    return false;\n  }\n"),
    (PICTURE + ".cc", "  if (toggle_mute_button) {\n    toggle_mute_button_ =",
     """  if (cra_desktop::g_picture_controls) {
    const auto leave = [](PictureInPictureWindowManager::UiBehavior how) {
      PictureInPictureWindowManager::GetInstance()->ExitPictureInPictureViaWindowUi(how);
    };
    using How = PictureInPictureWindowManager::UiBehavior;
    auto controls = cra_desktop::g_picture_controls({
        .controller = controller_,
        .close = base::BindRepeating(&VideoOverlayWindowViews::CloseAndPauseIfAvailable, base::Unretained(this)),
        .back = base::BindRepeating(leave, How::kCloseWindowAndFocusOpener),
        .minimize = base::BindRepeating(leave, How::kCloseWindowOnly),
        .toggle = base::BindRepeating(&VideoOverlayWindowViews::TogglePlayPause, base::Unretained(this)),
        .skip = base::BindRepeating([](VideoOverlayWindowViews* overlay, base::TimeDelta by) {
          by.is_negative() ? overlay->Replay10Seconds() : overlay->Forward10Seconds();
        }, base::Unretained(this)),
        .time = base::BindRepeating([](VideoOverlayWindowViews* overlay) {
          return std::pair(overlay->position_.GetPosition(), overlay->position_.duration());
        }, base::Unretained(this)),
    });
    cra_controls_ = controls.get();
    AddChildView(&view_holder_, std::move(controls));
    for (views::View* chromes : std::initializer_list<views::View*>{controls_scrim_view_, controls_top_scrim_view_, controls_bottom_scrim_view_, title_view_}) {
      chromes->SetVisible(false);
    }
    for (views::View* chromes : controls_container_view_->children()) {
      chromes->SetVisible(false);
    }
  }

  if (toggle_mute_button) {
    toggle_mute_button_ ="""),
    (PICTURE + ".cc", "  controls_container_view_->SetSize(GetBounds().size());\n",
     "  if (cra_controls_) {\n    cra_controls_->SetBoundsRect(gfx::Rect(GetBounds().size()));\n    return;\n  }\n"
     "  controls_container_view_->SetSize(GetBounds().size());\n"),
    (PICTURE + ".cc", "  GetRootView()->layer()->SetMasksToBounds(true);\n",
     "  GetRootView()->layer()->SetMasksToBounds(true);\n#if !BUILDFLAG(IS_WIN)\n  if (cra_controls_) {\n"
     "    GetRootView()->layer()->SetRoundedCornerRadius(gfx::RoundedCornersF(6));\n"
     "    GetRootView()->layer()->SetIsFastRoundedCorner(true);\n  }\n#endif\n"),
    (PICTURE + ".cc", "  play_pause_controls_view_->SetPlaybackState(playback_state);\n",
     "  play_pause_controls_view_->SetPlaybackState(playback_state);\n  if (cra_controls_) {\n"
     "    cra_controls_->SetPlaying(playback_state == kPlaying);\n  }\n"),
    (PICTURE + ".cc", "  play_pause_controls_view_->SetPlaybackState(is_active ? kPlaying : kPaused);\n",
     "  play_pause_controls_view_->SetPlaybackState(is_active ? kPlaying : kPaused);\n  if (cra_controls_) {\n"
     "    cra_controls_->SetPlaying(is_active);\n  }\n"),
    (PICTURE + ".cc", "void VideoOverlayWindowViews::Close() {\n",
     "void VideoOverlayWindowViews::Close() {\n  if (cra_desktop::g_picture_left && has_been_shown_) {\n    cra_desktop::g_picture_left(GetBounds());\n  }\n"),
    # Tucked away at the screen's edge, its strip has every press, near its edges too: a click brings the window back.
    (PICTURE + ".cc", "    if (!bounds().Contains(point)) {\n      return HTNOWHERE;\n    }\n\n    constexpr int kResizeAreaCornerSize = 16;\n",
     "    if (!bounds().Contains(point)) {\n      return HTNOWHERE;\n    }\n    if (cra_desktop::g_picture_tucked) {\n      return HTCLIENT;\n    }\n\n"
     "    constexpr int kResizeAreaCornerSize = 16;\n"),
    # Two fingers over the window (picture_gesture.cc).
    (PICTURE + ".h", "  void OnGestureEvent(ui::GestureEvent* event) override;\n",
     "  void OnGestureEvent(ui::GestureEvent* event) override;\n  void OnScrollEvent(ui::ScrollEvent* event) override;\n"),
    (PICTURE + ".cc", "void VideoOverlayWindowViews::OnMouseEvent(ui::MouseEvent* event) {\n",
     "void VideoOverlayWindowViews::OnMouseEvent(ui::MouseEvent* event) {\n  if (cra_desktop::g_picture_event && cra_desktop::g_picture_event(this, *event)) {\n    event->SetHandled();\n    return;\n  }\n"),
    (PICTURE + ".cc", "void VideoOverlayWindowViews::OnGestureEvent(ui::GestureEvent* event) {\n",
     "void VideoOverlayWindowViews::OnScrollEvent(ui::ScrollEvent* event) {\n  if (cra_desktop::g_picture_event && cra_desktop::g_picture_event(this, *event)) {\n    event->SetHandled();\n    return;\n  }\n"
     "  views::Widget::OnScrollEvent(event);\n}\n\n"
     "void VideoOverlayWindowViews::OnGestureEvent(ui::GestureEvent* event) {\n  if (cra_desktop::g_picture_event && cra_desktop::g_picture_event(this, *event)) {\n    event->SetHandled();\n    return;\n  }\n"),
    # A window the Wayland desktop no longer shows (covered.cc).
    (TOPLEVEL, '#include "ui/ozone/platform/wayland/host/wayland_toplevel_window.h"\n',
     '#include "ui/ozone/platform/wayland/host/wayland_toplevel_window.h"\n#include "cra_desktop/covered_hook.h"\n'),
    (TOPLEVEL, "    frame_manager()->OnWindowSuspensionChanged();\n",
     "    frame_manager()->OnWindowSuspensionChanged();\n    if (cra_desktop::g_window_suspended) {\n      cra_desktop::g_window_suspended(GetWidget(), is_suspended_);\n    }\n"),
    # The page a call shares has the shell's yellow ring (TabSharing), not Chrome's blue one.
    (FRAME + "contents_container_view.cc", "    capture_contents_border_view_->SetVisible(true);\n", "    capture_contents_border_view_->SetVisible(false);\n"),
    # What the desktop's media panel calls the player on the bus (MPRIS); its name there is the product's.
    ("components/system_media_controls/linux/system_media_controls_linux.cc", '    "org.mpris.MediaPlayer2.chromium.instance%i";\n', '    "org.mpris.MediaPlayer2.yor.instance%i";\n'),
    # Tabs asleep keep their history, as Chrome discards them in place, and those out of sight may be frozen (the Mac's
    # bridge.mm turns the same two on).
    ("chrome/browser/chrome_browser_field_trials.cc", '#include "components/metrics/metrics_features.h"\n',
     '#include "components/metrics/metrics_features.h"\n#include "components/performance_manager/public/features.h"\n'
     '#include "content/public/common/content_features.h"\n'),
    ("chrome/browser/chrome_browser_field_trials.cc", "  variations::FeatureOverrides feature_overrides(*feature_list);\n",
     "  variations::FeatureOverrides feature_overrides(*feature_list);\n"
     "  feature_overrides.EnableFeature(features::kWebContentsDiscard);\n"
     "  feature_overrides.EnableFeature(performance_manager::features::kInfiniteTabsFreezing);\n"
     # ChromiumStartFeatures.extensionPriority: extensions stay quick on a busy computer (#2499).
     "  feature_overrides.EnableFeature(performance_manager::features::kExtensionServiceWorkerVoter);\n"
     "  feature_overrides.EnableFeature(performance_manager::features::kPMLoadingPageVoterV2);\n"
     "  feature_overrides.EnableFeature(performance_manager::features::kPMWithheldFromViewVoter);\n"),
    # Chromium never says that a Linux computer runs short of memory: the free memory at which it says so on Windows.
    ("components/memory_pressure/system_memory_pressure_evaluator.cc", "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_MAC)\n#include",
     "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_MAC) || BUILDFLAG(IS_LINUX)\n#include"),
    ("components/memory_pressure/system_memory_pressure_evaluator.cc", "#else\n  // Chrome OS and Chromecast evaluators",
     "#elif BUILDFLAG(IS_LINUX)\n  return std::make_unique<ThresholdMemoryPressureEvaluator>(\n      base::MiB(1000), base::MiB(400),\n"
     "      monitor->CreateVoter(MemoryPressureVoterType::kAvailableMemory));\n#else\n  // Chrome OS and Chromecast evaluators"),
    # The Linux program, then Windows' chrome.dll: both compile chrome_main.cc.
    ("chrome/BUILD.gn", '        "//chrome/browser:chrome_process_singleton",\n        "//chrome/browser:process_singleton",\n',
     '        "//chrome/browser:chrome_process_singleton",\n        "//chrome/browser:process_singleton",\n        "//cra_desktop",\n'),
    ("chrome/BUILD.gn", '      "//chrome/browser/win/isolated_browser:isolated_browser_support",\n      "//chrome/chrome_elf",\n',
     '      "//chrome/browser/win/isolated_browser:isolated_browser_support",\n      "//chrome/chrome_elf",\n      "//cra_desktop",\n'),
] + yor_name.EDITS + boost_tint.edits() + page_edits.EDITS + drag_edits.EDITS + webext_edits.EDITS + safe_browsing_edits.EDITS


def chromes(src: pathlib.Path, name: str) -> str:
    """Chrome's own file, whatever an older one of these edits made of it."""
    kept = subprocess.run(["git", "-C", str(src), "show", f"HEAD:{name}"], capture_output=True)
    if kept.returncode:
        sys.exit(f"apply-desktop.py: {name}: {kept.stderr.decode().strip()}")
    return kept.stdout.decode()


def product_strings(src: pathlib.Path, edited: dict[pathlib.Path, str]) -> dict[pathlib.Path, str]:
    """Chromium's own windows and pages say Yor, in every language (rebrand_strings.py): the files that change, on top of the edits."""
    def text(name: str) -> str:
        return edited.get(src / name) or chromes(src, name)
    names = rebrand_strings.files(text) + rebrand_strings.part_files(text)
    with tempfile.TemporaryDirectory() as folder:
        work = pathlib.Path(folder)
        for name in names:
            (work / name).parent.mkdir(parents=True, exist_ok=True)
            (work / name).write_bytes(text(name).encode())
        rebrand_strings.apply(work, rebrand_strings.grit_ids(src), rebrand_strings.rebrand_yor)
        rebrand_strings.warnings(work, rebrand_strings.grit_ids(src))
        rebrand_strings.others(work, rebrand_strings.grit_ids(src))
        return {src / name: (work / name).read_bytes().decode() for name in names}


def plan(src: pathlib.Path) -> dict[pathlib.Path, bytes]:
    """The files to write: those that differ from what they should be."""
    out: dict[pathlib.Path, str] = {}
    wrong = []
    for name, old, new in EDITS:
        path = src / name
        if not old:   # a new file of a patch's
            out[path] = new
            continue
        text = out[path] if path in out else chromes(src, name)
        if text.count(old) == 1:
            out[path] = text.replace(old, new)
        else:
            wrong.append(f"{name}: expected once: {old.strip().splitlines()[0]}")
    if wrong:
        sys.exit("apply-desktop.py: Chrome's code changed:\n  " + "\n  ".join(wrong))
    out |= product_strings(src, out)
    files = {path: text.encode() for path, text in out.items()}
    for source in sorted((HERE / "cra_desktop").iterdir()):
        folder = "chrome/browser" if source.name == "cra_desktop_hooks.h" else "cra_desktop"
        files[src / folder / source.name] = source.read_bytes()
    # The Mac's own hooks, for the patches of its that call them; null but for those cra_desktop sets.
    files[src / "chrome/browser/cra_engine_hooks.h"] = (HERE / "hooks/cra_engine_hooks.h").read_bytes()
    # The Mac bridge's own matching.
    files[src / "cra_desktop/content_blocker.h"] = (HERE.parents[1] / "Sources/CraEngine/CraContentBlocker.h").read_bytes()
    files[src / "cra_desktop/adaptive_dark_policy.h"] = (HERE / "cra/adaptive_dark_policy.h").read_bytes()
    # When Safe Browsing's lists are asked for after a launch (safe-browsing-launch-update.patch).
    files[src / "cra/CraSafeBrowsingUpdate.h"] = (HERE.parents[1] / "Sources/CraEngine/CraSafeBrowsingUpdate.h").read_bytes()
    files[src / safe_browsing_edits.HEADER] = safe_browsing_edits.header(safe_browsing_edits.key()).encode()
    # yor.exe's name and company in its version resource, and its icon, which web pages and PDFs on the disk get too.
    files[src / THEME / "BRANDING"] = (HERE / "branding/desktop/BRANDING").read_bytes()
    for name in ("chromium", "chromium_doc", "chromium_pdf"):
        files[src / THEME / f"win/{name}.ico"] = windows_icon.yor()
    for name, data in windows_icon.product_logos().items():
        files[src / "chrome/app/theme" / name] = data
    for name, data in yor_name.marks().items():
        files[src / name] = data
    return {path: data for path, data in files.items() if not path.exists() or path.read_bytes() != data}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("src", type=pathlib.Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    files = plan(args.src.resolve())
    for path, data in files.items():
        print(("would write " if args.check else "wrote ") + str(path.relative_to(args.src.resolve())))
        if not args.check:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
    return 1 if args.check and files else 0


if __name__ == "__main__":
    sys.exit(main())
