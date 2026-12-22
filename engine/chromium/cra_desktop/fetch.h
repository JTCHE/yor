// A live folder plugin's GET as the person, with their profile's cookies: the Mac's cra/fetch.mm, restricted.
#ifndef CRA_DESKTOP_FETCH_H_
#define CRA_DESKTOP_FETCH_H_

#include "base/values.h"

namespace cra_desktop {

// The shell's {"do":"fetch","id":…,"text":its address,"title":its headers in JSON,"profile":a Chromium folder, Default's
// without}. Redirects aren't followed. The answer: {"do":"fetched","id":…,"n":the status, 0 when it failed,"url":where it
// ended or is sent on to,"title":the text}. False for another order.
bool RunFetch(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_FETCH_H_
