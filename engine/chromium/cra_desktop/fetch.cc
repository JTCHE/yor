#include "cra_desktop/fetch.h"

#include <memory>
#include <optional>
#include <set>
#include <string>
#include <utility>

#include "base/containers/unique_ptr_adapters.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/strings/string_util.h"
#include "base/strings/utf_string_conversions.h"
#include "base/time/time.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "content/public/browser/storage_partition.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/shell_library.h"
#include "net/base/load_flags.h"
#include "net/cookies/site_for_cookies.h"
#include "net/http/http_response_headers.h"
#include "net/http/http_util.h"
#include "net/traffic_annotation/network_traffic_annotation.h"
#include "services/network/public/cpp/resource_request.h"
#include "services/network/public/cpp/shared_url_loader_factory.h"
#include "services/network/public/cpp/simple_url_loader.h"
#include "services/network/public/mojom/fetch_api.mojom.h"
#include "services/network/public/mojom/url_response_head.mojom.h"
#include "url/gurl.h"
#include "url/origin.h"

namespace cra_desktop {
namespace {

constexpr net::NetworkTrafficAnnotationTag kTraffic = net::DefineNetworkTrafficAnnotation("cra_fetch", R"(
    semantics {
      sender: "Cra"
      description: "A page Cra reads for the user with their own session, as a tab of theirs would: a live folder's list (GitHub pull requests and issues, Notion pages)."
      trigger: "A live folder the user made refreshes."
      data: "The user's cookies for the site, and for a POST what the list asks for (a Notion workspace's id)."
      destination: WEBSITE
    }
    policy {
      cookies_allowed: YES
      cookies_store: "user"
      setting: "Remove the live folder."
      policy_exception_justification: "Not implemented."
    })");

constexpr size_t kMost = 4 * 1024 * 1024;

// Alive until they answer. On the main thread.
std::set<std::unique_ptr<network::SimpleURLLoader>, base::UniquePtrComparator>& InFlight() {
  static base::NoDestructor<std::set<std::unique_ptr<network::SimpleURLLoader>, base::UniquePtrComparator>> loaders;
  return *loaders;
}

void Answer(const std::string& id, int status, const std::string& url, std::string text) {
  if (!base::IsStringUTF8AllowingNoncharacters(text)) {
    // JSON is UTF-8: what isn't becomes U+FFFD.
    text = base::UTF16ToUTF8(base::UTF8ToUTF16(text));
  }
  ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "fetched").Set("id", id).Set("n", status).Set("url", url).Set("title", std::move(text)))
                                   .value_or("{}"));
}

// A POST of `json` when there is one, else a GET.
void Fetch(const std::string& id, const GURL& url, const base::DictValue& headers, const std::optional<std::string>& json, Profile* profile) {
  if (!profile) {
    Answer(id, 0, url.spec(), "");
    return;
  }
  auto request = std::make_unique<network::ResourceRequest>();
  request->url = url;
  request->method = json ? "POST" : "GET";
  // Sent like the site's own page: its stored cookies, the site as its own first party.
  request->site_for_cookies = net::SiteForCookies::FromUrl(url);
  request->request_initiator = url::Origin::Create(url);
  request->credentials_mode = network::mojom::CredentialsMode::kInclude;
  request->load_flags = net::LOAD_BYPASS_CACHE;
  request->redirect_mode = network::mojom::RedirectMode::kManual;
  for (const auto [name, value] : headers) {
    if (value.is_string() && net::HttpUtil::IsValidHeaderName(name) && net::HttpUtil::IsValidHeaderValue(value.GetString())) {
      request->headers.SetHeader(name, value.GetString());
    }
  }
  std::unique_ptr<network::SimpleURLLoader> owned = network::SimpleURLLoader::Create(std::move(request), kTraffic);
  network::SimpleURLLoader* loader = owned.get();
  // A 4xx or 5xx is an answer: a plugin reads GitHub's 401, 403 and 429 to ask for a sign-in or wait.
  loader->SetAllowHttpErrorResults(true);
  loader->SetTimeoutDuration(base::Seconds(20));
  if (json) {
    loader->AttachStringForUpload(*json, "application/json");
  }
  InFlight().insert(std::move(owned));
  loader->DownloadToString(profile->GetDefaultStoragePartition()->GetURLLoaderFactoryForBrowserProcess().get(),
                           base::BindOnce(
                               [](network::SimpleURLLoader* loader, const std::string& id, const GURL& asked, std::optional<std::string> body) {
                                 const network::mojom::URLResponseHead* head = loader->ResponseInfo();
                                 const int code = head && head->headers ? head->headers->response_code() : 0;
                                 const bool redirect = code >= 300 && code < 400;
                                 GURL ended = loader->GetFinalURL().is_valid() ? loader->GetFinalURL() : asked;
                                 if (redirect) {
                                   if (std::optional<std::string> location = head->headers->GetNormalizedHeader("Location")) {
                                     if (GURL next = ended.Resolve(*location); next.is_valid()) {
                                       ended = next;
                                     }
                                   }
                                 }
                                 InFlight().erase(InFlight().find(loader));
                                 Answer(id, body || redirect ? code : 0, ended.spec(), std::move(body).value_or(""));
                               },
                               loader, id, url),
                           kMost);
}

}  // namespace

bool RunFetch(const base::DictValue& run) {
  if (*run.FindString("do") != "fetch") {
    return false;
  }
  const std::string* id = run.FindString("id");
  const std::string* text = run.FindString("text");
  if (!id || !text) {
    return true;
  }
  const GURL url(*text);
  const std::string* title = run.FindString("title");
  base::DictValue headers = (title ? base::JSONReader::ReadDict(*title, base::JSON_PARSE_RFC) : std::nullopt).value_or(base::DictValue());
  const std::string* posted = run.FindString("json");
  const std::optional<std::string> json = posted ? std::make_optional(*posted) : std::nullopt;
  const std::string* folder = run.FindString("profile");
  if (!url.SchemeIsHTTPOrHTTPS() || (folder && !IsProfileFolder(*folder))) {
    Answer(*id, 0, *text, "");
    return true;
  }
  if (!folder || *folder == "Default") {
    Fetch(*id, url, headers, json, EngineProfile());
    return true;
  }
  // Loaded if it isn't yet.
  ProfileManager* profiles = g_browser_process->profile_manager();
  const base::FilePath path = profiles->user_data_dir().AppendASCII(*folder);
  if (Profile* open = profiles->GetProfileByPath(path)) {
    Fetch(*id, url, headers, json, open);
    return true;
  }
  profiles->CreateProfileAsync(path, base::BindOnce(
                                         [](const std::string& id, const GURL& url, const base::DictValue& headers, const std::optional<std::string>& json,
                                            Profile* profile) { Fetch(id, url, headers, json, profile); },
                                         *id, url, std::move(headers), json));
  return true;
}

}  // namespace cra_desktop
