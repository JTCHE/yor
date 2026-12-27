#include "cra_desktop/opened_link.h"

#include <utility>

#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/time/time.h"
#include "chrome/browser/history/history_tab_helper.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "net/base/registry_controlled_domains/registry_controlled_domain.h"
#include "third_party/blink/public/mojom/navigation/was_activated_option.mojom.h"
#include "ui/base/page_transition_types.h"
#include "ui/base/window_open_disposition.h"

namespace cra_desktop {

namespace {

// Chromium keeps visited links apart by link, page and frame, so without `source` and `frame` a link Cra opened itself
// never turned the visited colour (GitHub #2609). `activates`: a page a click on a link of the same site opened counts as
// activated by that click, so its video may start with sound (GitHub #2103).
struct OpenedLink {
  GURL url;
  base::TimeTicks at;
  bool activates = false;
  base::WeakPtr<content::WebContents> source;
  std::optional<url::Origin> frame;
  content::Referrer referrer;
};

OpenedLink& Pending() {
  static base::NoDestructor<OpenedLink> link;
  return *link;
}

OpenedLink& Made() {
  static base::NoDestructor<OpenedLink> link;
  return *link;
}

// NavigationRequest's ShouldPropagateUserActivation: a click carries over to the same host or the same site.
bool ClickCarriesOver(const url::Origin& from, const GURL& to) {
  using net::registry_controlled_domains::INCLUDE_PRIVATE_REGISTRIES;
  return (from.scheme() == "http" || from.scheme() == "https") && to.SchemeIsHTTPOrHTTPS() &&
         (from.host() == to.host() || net::registry_controlled_domains::SameDomainOrHost(to, from, INCLUDE_PRIVATE_REGISTRIES));
}

}  // namespace

void NoteLink(content::WebContents* source, const GURL& url, bool click, const std::optional<url::Origin>& frame, const content::Referrer& referrer) {
  OpenedLink link;
  link.url = url;
  link.at = base::TimeTicks::Now();
  link.activates = click && ClickCarriesOver(source->GetPrimaryMainFrame()->GetLastCommittedOrigin(), url);
  link.source = source->GetWeakPtr();
  link.frame = frame;
  link.referrer = referrer;
  Pending() = std::move(link);
}

void DropLink() {
  Pending() = OpenedLink();
}

void TakeLink(content::WebContents* contents, content::NavigationController::LoadURLParams& params) {
  if (!Pending().url.is_valid() || Pending().url != params.url) {
    return;
  }
  const OpenedLink link = std::exchange(Pending(), OpenedLink());
  if (base::TimeTicks::Now() - link.at >= base::Seconds(5)) {
    return;
  }
  if (link.activates) {
    params.has_user_gesture = true;
    params.was_activated = blink::mojom::WasActivatedOption::kYes;
  }
  // A page of another profile learns nothing of the page it came from, as in Chrome.
  content::WebContents* source = link.source.get();
  if (!source || source->GetBrowserContext() != contents->GetBrowserContext() || !params.url.SchemeIsHTTPOrHTTPS()) {
    return;
  }
  params.transition_type = ui::PAGE_TRANSITION_LINK;
  params.initiator_origin = link.frame;
  params.referrer = link.referrer;
  // The page the link is in, for the visit's key: Chrome's history hears of it from a new tab Chrome opens.
  HistoryTabHelper* history = HistoryTabHelper::FromWebContents(source);
  if (history && source != contents && contents->GetController().IsInitialNavigation()) {
    static_cast<content::WebContentsObserver*>(history)->DidOpenRequestedURL(
        contents, source->GetPrimaryMainFrame(), params.url, link.referrer, WindowOpenDisposition::kNewForegroundTab, ui::PAGE_TRANSITION_LINK,
        /*started_from_context_menu=*/false, /*renderer_initiated=*/true);
  }
}

void NoteMadeForLink(const GURL& url, content::RenderFrameHost* frame, const content::Referrer& referrer) {
  OpenedLink link;
  link.url = url;
  link.frame = frame->GetLastCommittedOrigin();
  link.referrer = referrer;
  Made() = std::move(link);
}

void NoteOpenedLink(content::WebContents* source, const GURL& url, bool click, const std::optional<url::Origin>& frame, const content::Referrer& referrer) {
  const OpenedLink made = std::exchange(Made(), OpenedLink());
  if (!frame && made.url == url) {
    NoteLink(source, url, click, made.frame, made.referrer);
  } else {
    NoteLink(source, url, click, frame, referrer);
  }
}

}  // namespace cra_desktop
