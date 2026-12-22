#include "cra_desktop/privacy.h"

#include <string>

#include "base/json/json_writer.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/certificate_viewer.h"
#include "chrome/common/pref_names.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_entry.h"
#include "content/public/browser/ssl_status.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/shell_library.h"
#include "net/cert/x509_certificate.h"

namespace cra_desktop {

bool RunSecureDNS(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || *verb != "secureDNS") {
    return false;
  }
  PrefService* local = g_browser_process->local_state();
  const bool managed = !local->IsUserModifiablePreference(prefs::kDnsOverHttpsMode) || !local->IsUserModifiablePreference(prefs::kDnsOverHttpsTemplates);
  if (const std::string* mode = run.FindString("text"); mode && !managed) {
    const std::string* templates = run.FindString("title");
    const std::string servers = templates ? *templates : "";
    // The servers first when it turns secure, last otherwise: the network never sees "secure" without one.
    if (*mode == "secure") {
      local->SetString(prefs::kDnsOverHttpsTemplates, servers);
      local->SetString(prefs::kDnsOverHttpsMode, *mode);
    } else {
      local->SetString(prefs::kDnsOverHttpsMode, *mode);
      local->SetString(prefs::kDnsOverHttpsTemplates, servers);
    }
  }
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue()
                                                   .Set("do", "secureDNS")
                                                   .Set("on", managed)
                                                   .Set("text", local->GetString(prefs::kDnsOverHttpsMode))
                                                   .Set("title", local->GetString(prefs::kDnsOverHttpsTemplates)))
                                   .value_or("{}"));
  return true;
}

void ShowCertificate(content::WebContents* contents) {
  content::NavigationEntry* entry = contents->GetController().GetLastCommittedEntry();
  if (entry && entry->GetSSL().certificate) {
    ShowCertificateViewer(contents, contents->GetTopLevelNativeWindow(), entry->GetSSL().certificate.get(), CertificateViewerEntrypoint::kPageInfo);
  }
}

}  // namespace cra_desktop
