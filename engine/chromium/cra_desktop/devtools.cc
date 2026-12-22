#include "cra_desktop/devtools.h"

#include <string_view>

#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/memory/weak_ptr.h"
#include "base/strings/utf_string_conversions.h"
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

void RunInFrontend(content::WebContents* contents, std::string_view script) {
  DevToolsWindow* window = contents ? DevToolsWindow::GetInstanceForInspectedWebContents(contents) : nullptr;
  content::WebContents* frontend = window ? window->GetDevToolsWebContents().get() : nullptr;
  if (frontend && frontend->GetPrimaryMainFrame()->IsRenderFrameLive()) {
    // ExecuteJavaScript is for chrome:// alone (page_orders.cc).
    frontend->GetPrimaryMainFrame()->ExecuteJavaScriptForTests(base::UTF8ToUTF16(script), base::NullCallback(), content::ISOLATED_WORLD_ID_GLOBAL);
  }
}

}  // namespace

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
