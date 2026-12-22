#ifndef CHROME_BROWSER_CRA_DESKTOP_SHARE_H_
#define CHROME_BROWSER_CRA_DESKTOP_SHARE_H_

#include <string>

class GURL;
namespace content {
class WebContents;
}

namespace cra_desktop {

// Windows' own share panel for `url`, over the window `contents` is in. Linux has none: the shell never asks there.
void SharePage(content::WebContents* contents, const std::string& title, const GURL& url);

}  // namespace cra_desktop

#endif  // CHROME_BROWSER_CRA_DESKTOP_SHARE_H_
