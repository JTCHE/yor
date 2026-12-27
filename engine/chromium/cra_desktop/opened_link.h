#ifndef CRA_DESKTOP_OPENED_LINK_H_
#define CRA_DESKTOP_OPENED_LINK_H_

#include <optional>

#include "content/public/browser/navigation_controller.h"
#include "content/public/common/referrer.h"
#include "url/gurl.h"
#include "url/origin.h"

namespace content {
class RenderFrameHost;
class WebContents;
}  // namespace content

namespace cra_desktop {

// Before the shell is asked to open `url`, a link in `source`'s page: what the link gives the page waits for its load
// (NoteLink of the Mac's bridge.mm). `click`: a click carries its activation over to a page of the same site.
void NoteLink(content::WebContents* source, const GURL& url, bool click, const std::optional<url::Origin>& frame, const content::Referrer& referrer);

// The link is Chrome's to open after all.
void DropLink();

// The load of `params.url` a link waits for, once, within a few seconds of the click: it goes as the link's own would.
void TakeLink(content::WebContents* contents, content::NavigationController::LoadURLParams& params);

// The page Chrome just made for a link (DidOpenRequestedURL): the frame the link is in and its referrer, which
// AddNewContents no longer has when it asks g_link_open.
void NoteMadeForLink(const GURL& url, content::RenderFrameHost* frame, const content::Referrer& referrer);

// g_link_open's NoteLink: with the above where Chrome no longer has `frame`.
void NoteOpenedLink(content::WebContents* source, const GURL& url, bool click, const std::optional<url::Origin>& frame, const content::Referrer& referrer);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_OPENED_LINK_H_
