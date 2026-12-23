"""What extensions, and the dialogs a page opens, need of Chrome's own files on Windows and Linux, as edits for
apply-desktop.py: (file, Chrome's text, Cra's). Chrome's text must be there exactly once."""
import mac_patches

INCLUDE = '#include "chrome/browser/cra_desktop_hooks.h"\n'
MACS = '#include "chrome/browser/cra_engine_hooks.h"\n'
VIEW = "chrome/browser/ui/views/frame/browser_view.cc"
DELEGATE = "chrome/browser/ui/browser_web_contents_delegate/browser_web_contents_delegate.cc"
DIALOGS = "chrome/browser/ui/extensions/extension_dialog_utils_views.cc"
CHOOSER = "chrome/browser/ui/views/permissions/chooser_bubble_ui.cc"
CAST = "chrome/browser/ui/views/media_router/media_router_dialog_controller_views.cc"
TOOLS = "chrome/browser/devtools/devtools_window.cc"
WINDOWS = "chrome/browser/extensions/api/tabs/windows_api.cc"
TABS = "chrome/browser/extensions/api/tabs/tabs_api.cc"
ACTION = "chrome/browser/extensions/api/extension_action/extension_action_api.cc"
POPUPS = "chrome/browser/ui/views/extensions/extension_popup"
SHARE = "chrome/browser/webshare/"
BINDERS = "chrome/browser/chrome_browser_interface_binders.cc"
TOOLBAR = "chrome/browser/ui/views/extensions/extensions_toolbar_desktop.cc"

# Three of the Mac's patches in part: a parent for the Cast dialog (where it goes is below), openPopup()'s question of whether the window is in use (its toolbar's is below), and the
# requests for a side panel, which go to cra_desktop/side_panel.cc (the rest marks pages that are tabs on the Mac).
PARTS = {"cra-extension-popup-window": ACTION, "extension-side-panels": "chrome/browser/ui/extensions/extension_side_panel_utils",
         "cra-cast-dialog": "chrome/browser/ui/views/media_router/cast_dialog_coordinator"}

EDITS = [each for name, files in PARTS.items() for each in mac_patches.hunks((mac_patches.HERE / f"{name}.patch").read_text())
         if each[0].startswith(files)] + [
    # A page's own dialogs over the page (patches/cra-page-dialogs.patch): the pane it is in, or another profile's page.
    (VIEW, "WebContentsModalDialogHost* BrowserView::GetWebContentsModalDialogHostFor(\n    content::WebContents* web_contents) {\n",
     "WebContentsModalDialogHost* BrowserView::GetWebContentsModalDialogHostFor(\n    content::WebContents* web_contents) {\n"
     "  if (WebContentsModalDialogHost* page = cra_desktop::g_dialog_host ? cra_desktop::g_dialog_host(web_contents) : nullptr) {\n"
     "    return page;\n  }\n"),
    # A shortcut of Cra's that the page has first is not an extension's (ExtensionCommands.extensionTakesBeforePage).
    (VIEW, "/*unhandled=*/false)) {\n    return content::KeyboardEventProcessingResult::HANDLED;\n  }\n",
     "/*unhandled=*/false)) {\n    return content::KeyboardEventProcessingResult::HANDLED;\n  }\n"
     "  if (cra_desktop::g_key_waits && cra_desktop::g_key_waits(browser_)) {\n    return content::KeyboardEventProcessingResult::NOT_HANDLED;\n  }\n"),
    # File pickers want the page's window to be of a size (patches/cra-file-picker-window.patch): the one it is seen in.
    (DELEGATE, "std::optional<gfx::Rect> BrowserWebContentsDelegate::GetWindowBoundsInScreen() {\n",
     "std::optional<gfx::Rect> BrowserWebContentsDelegate::GetWindowBoundsInScreen() {\n"
     "  if (BrowserWindowInterface* front = cra_desktop::g_front ? cra_desktop::g_front(&browser_.get()) : nullptr) {\n"
     "    return front->GetWindow()->GetBounds();\n  }\n"),
    # A page that asks to come forward (patches/page-activate.patch): its tab is selected, then its window comes, by Chrome.
    (DELEGATE, "  browser_->GetTabStripModel()->ActivateTabAt(index);\n  window_->Activate();\n",
     "  browser_->GetTabStripModel()->ActivateTabAt(index);\n"
     "  if (cra::g_page_activation) {\n    cra::g_page_activation(contents, /*by_page=*/true);\n  }\n  window_->Activate();\n"),
    (DELEGATE, '#include "base/check_deref.h"\n', '#include "base/check_deref.h"\n' + MACS),
    # An extension's dialog for a page of another profile (patches/cra-extension-dialogs-parent.patch).
    (DIALOGS, '#include "ui/views/widget/widget.h"\n\nnamespace {\n',
     '#include "ui/views/widget/widget.h"\n' + INCLUDE + "\nnamespace {\n\n"
     "gfx::NativeWindow InSight(gfx::NativeWindow parent) {\n"
     "  return parent && cra_desktop::g_window_in_sight ? cra_desktop::g_window_in_sight(parent) : parent;\n}\n"),
    (DIALOGS, "  constrained_window::ShowBrowserModal(std::move(dialog_model), parent);\n",
     "  constrained_window::ShowBrowserModal(std::move(dialog_model), InSight(parent));\n"),
    (DIALOGS, "  ExtensionsContainerViews* const container =\n      parent ? GetExtensionsContainerViews(parent) : nullptr;\n",
     "  parent = InSight(parent);\n"
     "  ExtensionsContainerViews* const container =\n      parent ? GetExtensionsContainerViews(parent) : nullptr;\n"),
    # An extension's own page in a tab is given its devices as any page is (patches/cra-extension-page-chooser.patch): the
    # button Chrome would hang the chooser from is never shown.
    (CHOOSER, '#include "ui/views/bubble/bubble_frame_view.h"\n', INCLUDE + '#include "ui/views/bubble/bubble_frame_view.h"\n'),
    (CHOOSER, "  if (origin.scheme() == extensions::kExtensionScheme) {\n",
     "  if (origin.scheme() == extensions::kExtensionScheme &&\n"
     "      !(contents && cra_desktop::g_is_page && cra_desktop::g_is_page(contents))) {\n"),
    # And over the middle of its page's top, not from the site's button in an address bar nobody sees.
    (CHOOSER, "  SetArrow(configuration.bubble_arrow);\n}\n",
     "  SetArrow(configuration.bubble_arrow);\n\n  tabs::TabInterface* tab = browser->GetActiveTabInterface();\n"
     "  content::WebContents* page = tab ? tab->GetContents() : nullptr;\n"
     "  if (page && cra_desktop::g_is_page && cra_desktop::g_is_page(page)) {\n"
     "    gfx::Rect top = page->GetContainerBounds();\n    top.set_height(0);\n"
     "    SetAnchor(views::BubbleAnchor());\n    SetAnchorRect(top);\n"
     "    set_parent_window(page->GetTopLevelNativeWindow());\n    SetArrow(views::BubbleBorder::TOP_CENTER);\n  }\n}\n"),
    # chrome.tabs.update({active: true}) of the tab its strip is on already, which another profile's page may hide
    # (patches/extension-tab-activate.patch).
    (TABS, '#include "chrome/browser/extensions/api/tabs/tabs_api.h"\n', '#include "chrome/browser/extensions/api/tabs/tabs_api.h"\n' + MACS),
    (TABS, "    CHECK_EQ(tab_index, tab_list.GetActiveIndex(), base::NotFatalUntil::M161);\n  }\n",
     "    CHECK_EQ(tab_index, tab_list.GetActiveIndex(), base::NotFatalUntil::M161);\n  }\n"
     "  if (cra::g_page_activation) {\n"
     "    cra::g_page_activation(tab_list.GetTab(tab_index)->GetContents(), /*by_page=*/false);\n  }\n"),
    # chrome.windows.update({focused: true}) doesn't bring the browser over the program in use
    # (patches/extension-window-focus.patch); an extension's own pop-up window, which is Chrome's, still comes.
    (WINDOWS, '#include "chrome/browser/extensions/api/tabs/windows_api.h"\n', '#include "chrome/browser/extensions/api/tabs/windows_api.h"\n' + MACS),
    (WINDOWS, '#include "components/sessions/core/session_id.h"\n',
     '#include "components/sessions/core/session_id.h"\n#include "components/tabs/public/tab_interface.h"\n'),
    (WINDOWS, "    if (*params.update_info.focused) {\n      browser_window->Activate();\n",
     "    tabs::TabInterface* cra_tab = browser->GetActiveTabInterface();\n"
     "    if (*params.update_info.focused && cra::g_page_activation && cra_tab &&\n"
     "        cra::g_page_activation(cra_tab->GetContents(), /*by_page=*/false)) {\n"
     "      // Its tab is selected in its own window.\n"
     "    } else if (*params.update_info.focused) {\n      browser_window->Activate();\n"),
    # chrome.action.openPopup() on a page of another profile (patches/cra-extension-popup-window.patch, whose other part is above).
    # The Cast dialog on the page's top edge, in the middle of it, and for a page's own PresentationRequest too
    # (patches/cra-cast-dialog.patch): Chrome centres it on a toolbar that isn't there, in the window's corner.
    (CAST, '#include "ui/views/bubble/bubble_anchor.h"\n', '#include "ui/views/bubble/bubble_anchor.h"\n' + INCLUDE),
    (CAST, "bool MediaRouterDialogControllerViews::ShowMediaRouterDialogForPresentation(\n    std::unique_ptr<StartPresentationContext> context) {\n",
     "bool MediaRouterDialogControllerViews::ShowMediaRouterDialogForPresentation(\n    std::unique_ptr<StartPresentationContext> context) {\n"
     "  if (cra_desktop::g_is_page && cra_desktop::g_is_page(initiator())) {\n"
     "    return MediaRouterDialogController::ShowMediaRouterDialogForPresentation(\n        std::move(context));\n  }\n"),
    (CAST, "      browser ? BrowserView::GetBrowserViewForBrowser(browser) : nullptr;\n  if (browser_view) {\n    // Show the Cast dialog anchored",
     "      browser ? BrowserView::GetBrowserViewForBrowser(browser) : nullptr;\n  gfx::NativeView cra_parent = gfx::NativeView();\n"
     "  if (cra_desktop::g_is_page && cra_desktop::g_is_page(initiator())) {\n    cra_parent = initiator()->GetTopLevelNativeWindow();\n    browser_view = nullptr;\n  }\n"
     "  if (browser_view) {\n    // Show the Cast dialog anchored"),
    (CAST, "        activation_location, std::move(callback));\n  }\n}\n", "        activation_location, std::move(callback), cra_parent);\n  }\n}\n"),
    # Developer tools (cra_desktop/devtools.cc): Arc's handle beside the page; and a page of another profile, whose own window is
    # out of sight, has them in a window of theirs, not docked where nobody sees.
    (TOOLS, '#include "base/win/windows_h_disallowed.h"\n', INCLUDE + '\n#include "base/win/windows_h_disallowed.h"\n'),
    (TOOLS, "    if (!devtools_ui_controller || !devtools_ui_controller->CanDockDevtools()) {\n",
     "    if (!devtools_ui_controller || !devtools_ui_controller->CanDockDevtools() ||\n"
     "        (cra_desktop::g_front && cra_desktop::g_front(browser))) {\n"),
    # Their keys are Chrome's own, which a window out of sight doesn't run.
    (VIEW, "  if (browser_widget_->HandleKeyboardEvent(event)) {\n    return true;\n  }\n",
     "  if (cra_desktop::g_front && cra_desktop::g_front(browser_)) {\n"
     "    const auto key = accelerator_table_.find(ui::GetAcceleratorFromNativeWebKeyboardEvent(event));\n"
     "    if (key != accelerator_table_.end() &&\n"
     "        (key->second == IDC_DEV_TOOLS || key->second == IDC_DEV_TOOLS_CONSOLE || key->second == IDC_DEV_TOOLS_INSPECT ||\n"
     "         key->second == IDC_DEV_TOOLS_TOGGLE)) {\n      return chrome::ExecuteCommand(browser_, key->second);\n    }\n  }\n"
     "  if (browser_widget_->HandleKeyboardEvent(event)) {\n    return true;\n  }\n"),
    (TOOLS, "void DevToolsWindow::LoadCompleted() {\n",
     "void DevToolsWindow::LoadCompleted() {\n  if (cra_desktop::g_devtools_shown && can_dock_) {\n    cra_desktop::g_devtools_shown(main_web_contents_);\n  }\n"),
    # navigator.share on Linux, which Chrome leaves out there: Cra asks what to do with the text or the link
    # (cra_desktop/page_asks.cc). A page that asks whether it can share files is told no.
    ("chrome/renderer/chrome_content_renderer_client.cc",
     "#if BUILDFLAG(IS_ANDROID) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_WIN) || \\\n    BUILDFLAG(IS_MAC)\n  blink::WebRuntimeFeatures::EnableWebShare(true);\n",
     "#if BUILDFLAG(IS_ANDROID) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_WIN) || \\\n    BUILDFLAG(IS_MAC) || BUILDFLAG(IS_LINUX)\n  blink::WebRuntimeFeatures::EnableWebShare(true);\n"),
    (BINDERS, "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_MAC) || \\\n    BUILDFLAG(IS_ANDROID)\n"
     "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_MAC)\n#include \"chrome/browser/webshare/share_service_impl.h\"\n",
     "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_MAC) || \\\n    BUILDFLAG(IS_ANDROID) || BUILDFLAG(IS_LINUX)\n"
     "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_MAC) || \\\n    BUILDFLAG(IS_LINUX)\n#include \"chrome/browser/webshare/share_service_impl.h\"\n"),
    (BINDERS, "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_MAC)\n  map->Add<blink::mojom::ShareService>(&ShareServiceImpl::Create);\n",
     "#if BUILDFLAG(IS_WIN) || BUILDFLAG(IS_CHROMEOS) || BUILDFLAG(IS_MAC) || \\\n    BUILDFLAG(IS_LINUX)\n  map->Add<blink::mojom::ShareService>(&ShareServiceImpl::Create);\n"),
    (SHARE + "BUILD.gn", 'if (is_win || is_chromeos || is_mac) {\n  source_set("webshare") {\n', 'if (is_win || is_chromeos || is_mac || is_linux) {\n  source_set("webshare") {\n'),
    (SHARE + "share_service_impl.cc", '#include "content/public/browser/visibility.h"\n', '#include "content/public/browser/visibility.h"\n#include "cra_desktop/share_hook.h"\n'),
    (SHARE + "share_service_impl.cc", "#if !BUILDFLAG(IS_WIN) && !BUILDFLAG(IS_CHROMEOS) && !BUILDFLAG(IS_MAC)\n  NOTREACHED();\n",
     "#if !BUILDFLAG(IS_WIN) && !BUILDFLAG(IS_CHROMEOS) && !BUILDFLAG(IS_MAC) && \\\n    !BUILDFLAG(IS_LINUX)\n  NOTREACHED();\n"),
    (SHARE + "share_service_impl.cc", "#else\n  NOTREACHED();\n#endif\n}\n",
     "#else\n  if (!files.empty() || !cra_desktop::g_page_share) {\n"
     "    std::move(callback).Run(blink::mojom::ShareError::PERMISSION_DENIED);\n    return;\n  }\n"
     "  cra_desktop::g_page_share(\n      web_contents, title, text, share_url,\n      base::BindOnce(\n"
     "          [](ShareCallback callback, bool shared) {\n"
     "            std::move(callback).Run(shared ? blink::mojom::ShareError::OK\n                                           : blink::mojom::ShareError::CANCELED);\n"
     "          },\n          std::move(callback)));\n#endif\n}\n"),
    ("third_party/blink/renderer/modules/webshare/navigator_share.cc", "  if (data.hasUrl()) {\n    url = window.CompleteURL(data.url());\n",
     "#if BUILDFLAG(IS_LINUX)\n  if (HasFiles(data)) {\n    if (exception_state) {\n      exception_state->ThrowTypeError(\"Files can't be shared here\");\n    }\n"
     "    return false;\n  }\n#endif\n\n  if (data.hasUrl()) {\n    url = window.CompleteURL(data.url());\n"),
    # The page a call shares has Arc's ring, 2 px of yellow (TabSharing.swift), not Chrome's 5 of blue.
    ("chrome/browser/ui/views/frame/contents_capture_border_view.h", "  static constexpr int kContentsBorderThickness = 5;\n", "  static constexpr int kContentsBorderThickness = 2;\n"),
    ("chrome/browser/ui/views/frame/contents_capture_border_view.cc", "  layer()->SetOpacity(0.50f);\n", "  layer()->SetOpacity(1.0f);\n"),
    ("chrome/browser/ui/color/material_chrome_color_mixer.cc", "  mixer[kColorCapturedTabContentsBorder] = {ui::kColorSysPrimary};\n",
     "  mixer[kColorCapturedTabContentsBorder] = {SkColorSetRGB(0xFF, 0xCC, 0x00)};\n"),
    # A tab strip nobody sees doesn't animate (patches/cra-page-host-tab-strip.patch): a tab's animation could outlive the tab, and
    # the next one in its place freed it.
    ("chrome/browser/ui/views/tabs/tab_container.cc",
     "    std::unique_ptr<gfx::AnimationDelegate> delegate) {\n  bounds_animator_.SetAnimationDuration(\n",
     "    std::unique_ptr<gfx::AnimationDelegate> delegate) {\n"
     "  if ((!IsDrawn() || !GetWidget() || !GetWidget()->IsVisible()) &&\n      !bounds_animator_.IsAnimating(view)) {\n"
     "    view->SetBoundsRect(target);\n    PreferredSizeChanged();\n    if (delegate) {\n      delegate->AnimationEnded(nullptr);\n    }\n    return;\n  }\n"
     "  bounds_animator_.SetAnimationDuration(\n"),
    ("chrome/browser/ui/views/tabs/tab_slot_animation_delegate.cc", "  CHECK_EQ(slot_view_, observed_view);\n  slot_view_ = nullptr;\n",
     "  CHECK_EQ(slot_view_, observed_view);\n  slot_view_ = nullptr;\n  view_observation_.Reset();\n"),
    # The window round an extension's popup (cra_desktop/popup_frame.cc): Arc's title bar over the page, or a popover's arrow.
    (POPUPS + ".h", '#include "base/scoped_observation.h"\n', '#include "base/scoped_observation.h"\n#include "cra_desktop/popup_hook.h"\n'),
    (POPUPS + ".h", "  void AddedToWidget() override;\n",
     "  void AddedToWidget() override;\n  void OnBoundsChanged(const gfx::Rect& previous_bounds) override;\n  gfx::Rect GetBubbleBounds() override;\n"),
    (POPUPS + ".h", "  // Returns the most recently constructed popup. For testing only.\n",
     "  // A press beside it: closes it, unless it is inspected or asks something.\n  void CloseForPress();\n\n"
     "  // Returns the most recently constructed popup. For testing only.\n"),
    (POPUPS + ".h", "  raw_ptr<BrowserWindowInterface> browser_;\n",
     "  std::unique_ptr<cra_desktop::PopupFrame> cra_frame_;\n  raw_ptr<BrowserWindowInterface> browser_;\n"),
    (POPUPS + ".cc", "  gfx::Size sz = views::View::CalculatePreferredSize(available_size);\n  sz.SetToMax(kMinSize);\n  sz.SetToMin(kMaxSize);\n",
     "  gfx::Size sz = views::View::CalculatePreferredSize(available_size);\n"
     "  const gfx::Insets round = cra_frame_ ? cra_frame_->insets() : gfx::Insets();\n"
     "  sz.SetToMax(kMinSize + round.size());\n  sz.SetToMin(kMaxSize + round.size());\n"),
    (POPUPS + ".cc", "  const gfx::RoundedCornersF& radii = GetBubbleFrameView()->GetRoundedCorners();\n",
     "  if (cra_frame_) {\n    cra_frame_->Added();\n"
     "    extension_view_->holder()->SetNativeViewCornerRadii(cra_frame_->page_corners());\n"
     "    SetBorder(views::CreateEmptyBorder(cra_frame_->insets()));\n    return;\n  }\n\n"
     "  const gfx::RoundedCornersF& radii = GetBubbleFrameView()->GetRoundedCorners();\n"),
    (POPUPS + ".cc", "views::View* ExtensionPopup::GetInitiallyFocusedView() {\n",
     "void ExtensionPopup::OnBoundsChanged(const gfx::Rect& previous_bounds) {\n"
     "  BubbleDialogDelegateView::OnBoundsChanged(previous_bounds);\n  if (cra_frame_) {\n    cra_frame_->Layout();\n  }\n}\n\n"
     "gfx::Rect ExtensionPopup::GetBubbleBounds() {\n  const gfx::Rect bounds = BubbleDialogDelegateView::GetBubbleBounds();\n"
     "  return cra_frame_ ? cra_frame_->Place(bounds) : bounds;\n}\n\n"
     "void ExtensionPopup::CloseForPress() {\n  CloseUnlessBlockedByInspectionOrJSDialog();\n}\n\n"
     "views::View* ExtensionPopup::GetInitiallyFocusedView() {\n"),
    # Chrome works out the room of a bubble in a corner alone: one that points from its middle has about as much. And it is the
    # larger side's: beside a button of the sidebar on the left, a wide popup was as narrow as the sidebar, and cut. Place() and
    # Added() (popup_frame.cc) move it to where it is whole.
    (POPUPS + ".cc", "          GetAnchor(), arrow(), adjust_if_offscreen(),\n",
     "          GetAnchor(),\n          arrow() == views::BubbleBorder::TOP_CENTER ? views::BubbleBorder::TOP_RIGHT : arrow(),\n          adjust_if_offscreen() || cra_frame_,\n"),
    (POPUPS + ".cc", "  max_size.SetToMax(kMinSize);\n\n  return max_size;\n",
     "  if (cra_frame_) {\n    max_size.Enlarge(-cra_frame_->insets().width(), -cra_frame_->insets().height());\n  }\n"
     "  max_size.SetToMax(kMinSize);\n\n  return max_size;\n"),
    (POPUPS + ".cc", "  // Set the default value before initializing |extension_view_| to use\n",
     "  if (cra_desktop::g_popup_frame) {\n    cra_frame_ = cra_desktop::g_popup_frame(browser_, host_->extension_id(), this);\n  }\n\n"
     "  // Set the default value before initializing |extension_view_| to use\n"),
    (POPUPS + ".cc", "  // Don't close if the extension page is under inspection in a DevTools window.\n  if (DevToolsWindow::GetInstanceForInspectedWebContents(\n          host_->host_contents())) {\n    return;\n  }\n",
     "  // Don't close if the extension page is under inspection in a DevTools window.\n  if (DevToolsWindow::GetInstanceForInspectedWebContents(\n          host_->host_contents())) {\n    return;\n  }\n\n"
     "  if (cra_frame_) {\n    cra_frame_->LostFocus();\n  }\n"),
    (TOOLBAR, '#include "base/containers/span.h"\n', MACS + '#include "base/containers/span.h"\n'),
    (TOOLBAR, "  return !popped_out_action_ && browser_->GetWindow()->IsActive();\n",
     "  if (popped_out_action_) {\n    return false;\n  }\n"
     "  tabs::TabInterface* tab = browser_->GetActiveTabInterface();\n"
     "  return browser_->GetWindow()->IsActive() ||\n"
     "         (cra::g_page_window_active && tab && cra::g_page_window_active(tab->GetContents()) == 1);\n"),
]
