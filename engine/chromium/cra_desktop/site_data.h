// The shell's "clearData" order: SiteDataClearing's DevTools call on a page, then the page's reload.
#ifndef CRA_DESKTOP_SITE_DATA_H_
#define CRA_DESKTOP_SITE_DATA_H_

#include <string>

namespace content {
class WebContents;
}

namespace cra_desktop {

// `plan`: {"method", "params", "hard"}, `hard` for a reload past the cache.
void ClearSiteData(content::WebContents* contents, const std::string& plan);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SITE_DATA_H_
