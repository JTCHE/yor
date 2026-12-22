// What an agent the person let in does to pages (desktop/shell/Shell+Agents.swift): their DevTools protocol, spoken here and
// never on a port, the pages no window shows, and the headers an agent changes.
#ifndef CRA_DESKTOP_AGENTS_H_
#define CRA_DESKTOP_AGENTS_H_

#include <memory>
#include <string>

#include "base/functional/callback.h"
#include "base/values.h"

class Profile;
namespace aura {
class Window;
}
namespace content {
class WebContents;
}

namespace cra_desktop {

// The shell's {"do":"agent","title":…}, for the page `id`, a tab's or an agent's own:
//   open            a page of the agent's at `text`, in the profile `profile` ("Agent Clean …": an empty one, kept in memory alone)
//   close, back     it goes; or a Little Window's page is the agent's again, out of sight
//   user            its page is a tab's from now on
//   load, reload    `text`
//   send            a DevTools message, whose answer comes back as {"title":"said"}; events (`n`: 1): its events come too
//   menus           `n`: 0, no right-click menu comes up
//   leave           its DevTools are let go of
//   tab             Chrome's number for it, back as {"title":"tab","n":…}
//   download        `text`: {"url","path"}; cancelDownload
// And without a page: headers (`text`: the rules of the profile `profile`), endClean (`text`: its folder), reveal (`text`: a file), seen (the person uses the
// browser an agent opened).
// {"do":"agentPicture","id":…,"text":what to do in JSON, a line, the picture in base64} answers {"title":"picture"}.
// Answers are {"do":"agentPage","id":…,"title":…}.
bool RunAgents(const base::DictValue& run);

// An agent's page a window shows from now on; null when `id` is none, or of another profile.
std::unique_ptr<content::WebContents> TakeAgentPage(const std::string& id, Profile* profile);

// Whether a new window is put away as it opens: an agent wanted the browser, not the person.
bool WindowsStartAway();

// Whether a page's right-click menu may come up.
bool MenuComesUp(content::WebContents* contents);

// How the agents' code reaches the tabs' pages and the windows (cra_view.cc).
struct AgentWindows {
  base::RepeatingCallback<content::WebContents*(const std::string& id)> page;
  // The page leaves its window, which closes.
  base::RepeatingCallback<std::unique_ptr<content::WebContents>(const std::string& id)> give;
  // A window pages can be drawn in, one in sight if there is.
  base::RepeatingCallback<aura::Window*()> window;
};
void StartAgents(AgentWindows windows);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_AGENTS_H_
