// Ad and tracker blocking (Settings ▸ Privacy). The shell keeps the lists (Sources/Cra/Services/BlockLists.swift); this
// has the engine follow them: the listed domains, the network rules, and scripts before each document's own.
#ifndef CRA_DESKTOP_BLOCKING_H_
#define CRA_DESKTOP_BLOCKING_H_

#include <string>

#include "base/functional/callback_forward.h"
#include "base/values.h"

class GURL;
class Profile;
namespace content {
struct GlobalRenderFrameHostId;
class NavigationThrottleRegistry;
class WebContents;
}
namespace url {
class Origin;
}

namespace cra_desktop {

// For each profile as it opens; the first is the engine's. Again on the same one does nothing.
void StartBlocking(Profile* profile);

// The first profile, which orders for the engine itself are for; null before it and once it is gone.
Profile* EngineProfile();
// The profile of a Chromium folder, Default's without, loaded if it isn't yet; null for a name that is none.
void WithProfile(const std::string* folder, base::OnceCallback<void(Profile*)> then);

// The shell's {"do":…} for the engine itself. False when it is another's.
bool RunBlocking(const base::DictValue& run);

// The first pages of a launch wait for the lists to be in (WaitForLists), once their answer has come.
void AddListsThrottle(content::NavigationThrottleRegistry& registry);

// The page gets the scripts in every document, and new ones as they change. Again on the same page does nothing.
void AddPageScripts(content::WebContents* contents);

// Whether the request is a third party's of its page, to a listed domain. `top_frame`: for a frame's navigation, which
// has no frame yet.
bool BlocksRequest(const GURL& url, const content::GlobalRenderFrameHostId& frame, const url::Origin* top_frame);

// Whether `extension` is Cra's network rules and the page a site's they are off for. The rules' own exceptions
// (DesktopNetworkRules.siteExceptions) are in only once the browser knows of the new page, which its first scripts may
// ask before.
bool RulesLet(const std::string& extension, const content::GlobalRenderFrameHostId& frame, const url::Origin* initiator);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_BLOCKING_H_
