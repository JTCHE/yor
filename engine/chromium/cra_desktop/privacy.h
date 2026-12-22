// Chromium's secure DNS and a page's certificate, for Cra's settings and Site Control Center.
#ifndef CRA_DESKTOP_PRIVACY_H_
#define CRA_DESKTOP_PRIVACY_H_

#include "base/values.h"

namespace content {
class WebContents;
}

namespace cra_desktop {

// The shell's order "secureDNS": sets it to the mode `text` and the servers `title`, if there are, then says what it is. False
// for any other order.
bool RunSecureDNS(const base::DictValue& run);

// Chromium's viewer of the certificate `contents` came with, over the page.
void ShowCertificate(content::WebContents* contents);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_PRIVACY_H_
