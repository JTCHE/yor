#include "cra_desktop/devtools.h"

#include <string_view>

#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/memory/weak_ptr.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "chrome/browser/devtools/devtools_toggle_action.h"
#include "chrome/browser/devtools/devtools_window.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/common/isolated_world_ids.h"

namespace cra_desktop {
namespace {

// Chrome has no action for this panel; the frontend's own API does (devtools_compatibility.js).
constexpr std::string_view kShow = "DevToolsAPI.showPanel('network')";
constexpr std::string_view kToggle =
    "document.querySelector('.main-tabbed-pane')?.shadowRoot?.querySelector('.tabbed-pane-header-tab.selected')?.id === 'tab-network'"
    " ? InspectorFrontendHost.closeWindow() : DevToolsAPI.showPanel('network')";

// Arc's handle (DevToolsHandle: 10 px, 9 of them the page's, over the frontend's own 1 px line, with a 6 px dot): the frontend's
// split draws it, whose own dragging goes on, and the page has what is left. Hidden with the split's own handle.
constexpr std::string_view kHandle = R"JS(import('./ui/legacy/legacy.js').then(({ InspectorView }) => {
  const split = InspectorView.InspectorView.instance().ownerSplit(), root = split?.element.shadowRoot;
  if (!root || root.querySelector('[data-handle]')) return;
  const style = document.createElement('style');
  style.dataset.handle = '';
  const on = '.shadow-split-widget:has(> .shadow-split-widget-resizer:not(.hidden))', side = (way, first, pad) =>
    `${on}.${way} > .shadow-split-widget-main${first ? ':first-child' : ':not(:first-child)'} { padding-${pad}: 9px; box-sizing: border-box; }`;
  const edges = (to, on) => `linear-gradient(to ${to}, ${on ? '#191919 0 1px, #222 1px, #1e1e1e 9px, #161616 9px' : '#d3d3d3 0 .5px, #f0f0f0 .5px 1px, #fafafa 1px, #fefefe 9px, #f5f5f5 9px 9.5px, #d7d7d7 9.5px'})`;
  const drawn = (dark) => { const h = dark ? ':host-context(.theme-with-dark-background) ' : ''; return `
    ${h}.hbox:has(> .shadow-split-widget-main:first-child) > .shadow-split-widget-resizer { background: ${edges('right', dark)}; }
    ${h}.hbox:not(:has(> .shadow-split-widget-main:first-child)) > .shadow-split-widget-resizer { background: ${edges('left', dark)}; }
    ${h}.vbox:has(> .shadow-split-widget-main:first-child) > .shadow-split-widget-resizer { background: ${edges('bottom', dark)}; }
    ${h}.vbox:not(:has(> .shadow-split-widget-main:first-child)) > .shadow-split-widget-resizer { background: ${edges('top', dark)}; }
    ${h}.shadow-split-widget-resizer::after { background: ${dark ? 'rgb(255 255 255 / .1)' : 'rgb(0 0 0 / .1)'}; }`; };
  style.textContent = `${side('hbox', true, 'right')} ${side('hbox', false, 'left')} ${side('vbox', true, 'bottom')} ${side('vbox', false, 'top')}
    .shadow-split-widget.hbox > .shadow-split-widget-resizer { width: 10px !important; margin-inline: -1px !important; transform: none !important; }
    .shadow-split-widget.vbox > .shadow-split-widget-resizer { height: 10px !important; margin-block: -1px !important; transform: none !important; }
    .shadow-split-widget-resizer::after { content: ''; position: absolute; left: calc(50% - 3px); top: calc(50% - 3px); width: 6px; height: 6px; border-radius: 50%; }
    ${drawn(false)} ${drawn(true)}`;
  root.append(style);
  split.doResize();
}))JS";

void RunInFrontend(content::WebContents* contents, std::string_view script) {
  DevToolsWindow* window = contents ? DevToolsWindow::GetInstanceForInspectedWebContents(contents) : nullptr;
  content::WebContents* frontend = window ? window->GetDevToolsWebContents().get() : nullptr;
  if (frontend && frontend->GetPrimaryMainFrame()->IsRenderFrameLive()) {
    // ExecuteJavaScript is for chrome:// alone (page_orders.cc).
    frontend->GetPrimaryMainFrame()->ExecuteJavaScriptForTests(base::UTF8ToUTF16(script), base::NullCallback(), content::ISOLATED_WORLD_ID_GLOBAL);
  }
}

}  // namespace

void InstallDevToolsHandle() {
  g_devtools_shown = [](content::WebContents* frontend) {
    if (frontend && frontend->GetPrimaryMainFrame()->IsRenderFrameLive()) {
      frontend->GetPrimaryMainFrame()->ExecuteJavaScriptForTests(base::UTF8ToUTF16(kHandle), base::NullCallback(), content::ISOLATED_WORLD_ID_GLOBAL);
    }
  };
}

void ToggleNetworkPanel(content::WebContents* contents) {
  if (!contents) {
    return;
  }
  if (DevToolsWindow::GetInstanceForInspectedWebContents(contents)) {
    RunInFrontend(contents, kToggle);
    return;
  }
  DevToolsWindow::OpenDevToolsWindow(contents, DevToolsToggleAction::Show(), DevToolsOpenedByAction::kUnknown);
  // None where the profile or its administrator doesn't let there be any.
  if (DevToolsWindow* window = DevToolsWindow::GetInstanceForInspectedWebContents(contents)) {
    window->SetLoadCompletedCallback(base::BindOnce(
        [](base::WeakPtr<content::WebContents> page) { RunInFrontend(page.get(), kShow); }, contents->GetWeakPtr()));
  }
}

}  // namespace cra_desktop
