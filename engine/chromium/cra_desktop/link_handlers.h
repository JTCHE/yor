// The sites a profile lets open a kind of link (navigator.registerProtocolHandler), as chrome://settings/handlers lists them.
#ifndef CRA_DESKTOP_LINK_HANDLERS_H_
#define CRA_DESKTOP_LINK_HANDLERS_H_

#include "base/values.h"

namespace cra_desktop {

// The shell's orders "linkHandlers", which has every loaded profile's told, and "removeLinkHandler" (`text`: the profile's
// folder, `title`: the scheme, a space and the site's address, `n` 1: one turned down), which tells them again. False for any other order.
bool RunLinkHandlers(const base::DictValue& run);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_LINK_HANDLERS_H_
