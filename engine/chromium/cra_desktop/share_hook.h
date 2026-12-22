// Cra's hook into chrome/browser/webshare/share_service_impl.cc, which has no panel to open on Linux.
#ifndef CRA_DESKTOP_SHARE_HOOK_H_
#define CRA_DESKTOP_SHARE_HOOK_H_

#include <string>

#include "base/functional/callback.h"

class GURL;
namespace content {
class WebContents;
}

namespace cra_desktop {

// A page shares a text or a link (navigator.share). `done` always runs, once: whether the person did.
inline void (*g_page_share)(content::WebContents* contents, const std::string& title, const std::string& text, const GURL& url,
                            base::OnceCallback<void(bool shared)> done) = nullptr;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SHARE_HOOK_H_
