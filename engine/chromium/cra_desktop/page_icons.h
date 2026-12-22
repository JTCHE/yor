// The sites' icons as the interface shows them (desktop/ui/src/Favicon.svelte), and how it hears that one came.
#ifndef CRA_DESKTOP_PAGE_ICONS_H_
#define CRA_DESKTOP_PAGE_ICONS_H_

#include <string>

#include "base/functional/callback.h"
#include "base/memory/ref_counted_memory.h"
#include "base/values.h"
#include "ui/gfx/geometry/size.h"

class GURL;
class Profile;

namespace content {
class WebContents;
}

namespace cra_desktop {

// Keeps the page's icon and tells of each that isn't the one before, a site's unread badge included:
//   {"do":"pageIcon","id":its tab,"url":the page,"title":the picture's fingerprint,"on":the page is incognito}
void WatchIcon(content::WebContents* contents);
// Tells it again: the page is another tab's now.
void TellIcon(content::WebContents* contents);

// chrome://yor/icon.png?tab=…&profile=…&page=…&size=…: what the tab's own page shows, else what Chromium keeps for the
// address in the profile's folder, else in `profile`. Null when there is none: the interface has its own drawing for that.
void IconPicture(Profile* profile, const std::string& path, base::OnceCallback<void(scoped_refptr<base::RefCountedMemory>)> done);

// An icon in any format sites use as the PNG Chromium keeps: another one is drawn at 64 pixels at most by the interface's
// renderer, as Chrome draws a page's: an SVG runs no script and loads nothing. "" when it can't be.
void DrawIcon(std::string bytes, base::OnceCallback<void(std::string png, gfx::Size size)> done);

// Chromium keeps the PNG for the page, until the page's own takes its place.
void KeepIcon(Profile* profile, const GURL& page, const GURL& icon, std::string png, const gfx::Size& size);
// {"do":"iconsTaken","text":the pages, one a line}: they have an icon now.
void TellTaken(const std::string& pages);

// The shell's orders for a site whose icon Cra never had, asked without cookies (SiteIconLoader.swift). `n` 1: the site is on
// this computer or its network, which no other may reach, by a redirect or a name either. False for another order.
//   iconPage  `id`, `text` its address; answered with {"do":"iconPage","id":…,"on":reached,"url":where it ended,"title":the page}
//   iconFetch `id`, `text` the icons' addresses, best first, one a line; `title` the page they are for: the first that can be
//             drawn is kept, then {"do":"iconFetched","id":…,"on":one was}
bool RunIcons(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_ICONS_H_
