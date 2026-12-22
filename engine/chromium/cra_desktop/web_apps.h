// Sites installed as apps: Chrome's web apps, each with its own window and an entry in the system's menu of programs. Any site
// installs: the page's manifest when it has one, else its title, address and icon. The Mac's cra/web_apps.mm.
#ifndef CRA_DESKTOP_WEB_APPS_H_
#define CRA_DESKTOP_WEB_APPS_H_

#include <string>

#include "base/values.h"

namespace content {
class NavigationThrottleRegistry;
class WebContents;
}  // namespace content

namespace cra_desktop {

// The shell's {"do":"prepareApp","title":its number}: reads what installing the page would make, answered as {"name","start",
// "scope","manifest","icon": a PNG in base64} in JSON, or nothing when it can't be installed. {"do":"finishApp","text":the name,
// "" to give up,"title":its number} installs it, answered with the app's id, or nothing. False for another order.
bool RunWebAppOrder(content::WebContents* contents, const std::string& id, const base::DictValue& run);

// {"do":"apps"}: a profile's, answered as [{"id","name","start","scope"}]; {"do":"launchApp","text":the app};
// {"do":"removeApp","text":the app}, answered with "removed". "profile": a Chromium folder, Default's without. False for another order.
bool RunWebApps(const base::DictValue& run);

// A link clicked in an app's window: the shell is asked with {"do":"appLink","url","text":the app's scope}, and opens it in Cra or not.
void AddWebAppThrottle(content::NavigationThrottleRegistry& registry);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_WEB_APPS_H_
