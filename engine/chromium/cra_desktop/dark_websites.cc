#include "cra_desktop/dark_websites.h"

#include <optional>
#include <string>
#include <utility>

#include "base/feature_list.h"
#include "base/json/json_reader.h"
#include "base/no_destructor.h"
#include "chrome/browser/cra_desktop_hooks.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/adaptive_dark_policy.h"
#include "cra_desktop/cra_view.h"
#include "third_party/blink/public/common/features.h"
#include "third_party/blink/public/common/web_preferences/web_preferences.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

using cra::adaptive_dark::Policy;

Policy& Current() {
  static base::NoDestructor<Policy> policy;
  return *policy;
}

bool Adapts(content::WebContents* contents) {
  if (!contents) {
    return false;
  }
  const GURL& committed = contents->GetLastCommittedURL();
  const GURL& url = committed.is_valid() ? committed : contents->GetVisibleURL();
  return cra::adaptive_dark::Adapts(Current(), url.scheme(), url.host());
}

}  // namespace

bool RunDarkWebsites(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || *verb != "darkWebsites") {
    return false;
  }
  const std::string* text = run.FindString("text");
  const std::optional<base::DictValue> told = text ? base::JSONReader::ReadDict(*text, base::JSON_PARSE_RFC) : std::nullopt;
  if (!told) {
    return true;
  }
  Policy policy;
  policy.dark = told->FindBool("dark").value_or(false);
  policy.everywhere = told->FindBool("everywhere").value_or(false);
  if (const base::DictValue* sites = told->FindDict("sites")) {
    for (const auto [host, dark] : *sites) {
      if (dark.is_bool() && cra::adaptive_dark::TakesSite(policy, host)) {
        policy.sites.emplace(host, dark.GetBool());
      }
    }
  }
  if (const base::ListValue* light = told->FindList("light")) {
    for (const base::Value& host : *light) {
      if (host.is_string() && cra::adaptive_dark::TakesLightSubdomainHost(policy, host.GetString())) {
        policy.light_subdomain_hosts.push_back(host.GetString());
      }
    }
  }
  Current() = std::move(policy);
  // Null until then, and Chrome answers alone.
  cra::g_adaptive_dark_web_content = &Adapts;
  for (content::WebContents* contents : CraView::OpenPages()) {
    // chrome://flags' own switch darkens every page, as in Chrome.
    const bool dark = Adapts(contents) || base::FeatureList::IsEnabled(blink::features::kForceWebContentsDarkMode);
    if (contents->GetOrCreateWebPreferences().force_dark_mode_enabled != dark) {
      contents->OnWebPreferencesChanged();
    }
  }
  return true;
}

}  // namespace cra_desktop
