// The developer bar's Network button (DevToolsToggle.swift).
#ifndef CRA_DESKTOP_DEVTOOLS_H_
#define CRA_DESKTOP_DEVTOOLS_H_

namespace content {
class WebContents;
}

namespace cra_desktop {

// DevTools open on their Network panel, turn to it from another, and close when it is the one they show.
void ToggleNetworkPanel(content::WebContents* contents);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_DEVTOOLS_H_
