// What the shell does to a page through scripts, and a Boost's colours on it.
#ifndef CRA_DESKTOP_PAGE_ORDERS_H_
#define CRA_DESKTOP_PAGE_ORDERS_H_

#include <string>

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// The shell's {"do":…} for the page of the tab `id`; false for another order.
//   evaluate      `text` in Cra's own world. With a `title`, its answer goes back as
//                 {"do":"evaluated","id":…,"title":…,"text":a string's own words, or anything else in JSON}, with no `text`
//                 when it failed. A promise isn't waited for.
//   evaluateInPage  `text` in the page's own world
//   boostTint     Boost.Colorize's six numbers, "" for none
bool RunOnPage(content::WebContents* contents, const std::string& id, const base::DictValue& run);

// {"do":"evaluated"} as above: `token` is the order's `title`.
void Answer(const std::string& id, const std::string& token, base::Value value);

// What Chrome gives the page's renderer (patches/cra-boost-tint.patch), "" for none.
std::string BoostTint(content::WebContents* contents);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PAGE_ORDERS_H_
