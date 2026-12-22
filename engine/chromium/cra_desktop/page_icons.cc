#include "cra_desktop/page_icons.h"

#include <algorithm>
#include <cstdint>
#include <memory>
#include <optional>
#include <set>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/containers/unique_ptr_adapters.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/hash/hash.h"
#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/strcat.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/string_split.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/cancelable_task_tracker.h"
#include "base/time/time.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/favicon/favicon_service_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "components/favicon/content/content_favicon_driver.h"
#include "components/favicon/core/favicon_driver_observer.h"
#include "components/favicon/core/favicon_service.h"
#include "components/favicon_base/favicon_types.h"
#include "components/keyed_service/core/service_access_type.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/storage_partition.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_observer.h"
#include "content/public/browser/web_contents_user_data.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/interface_ui.h"
#include "cra_desktop/shell_library.h"
#include "net/base/url_util.h"
#include "net/http/http_response_headers.h"
#include "net/traffic_annotation/network_traffic_annotation.h"
#include "services/network/public/cpp/resource_request.h"
#include "services/network/public/cpp/shared_url_loader_factory.h"
#include "services/network/public/cpp/simple_url_loader.h"
#include "services/network/public/mojom/fetch_api.mojom.h"
#include "services/network/public/mojom/url_loader_factory.mojom.h"
#include "services/network/public/mojom/url_response_head.mojom.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/image/image.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/gfx/image/image_skia_rep.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

void Answer(base::DictValue answer) {
  ShellLibrary::Get().Send("", base::WriteJson(answer).value_or(""));
}

std::string TextFrom(const base::DictValue& run, const char* key) {
  const std::string* found = run.FindString(key);
  return found ? *found : std::string();
}

std::string Png(const SkBitmap& bitmap) {
  const std::optional<std::vector<uint8_t>> bytes =
      bitmap.drawsNothing() ? std::nullopt : gfx::PNGCodec::EncodeBGRASkBitmap(bitmap, /*discard_transparency=*/false);
  return bytes ? std::string(bytes->begin(), bytes->end()) : std::string();
}

// MARK: The pages' own

class IconWatch : public content::WebContentsUserData<IconWatch>, public content::WebContentsObserver, public favicon::FaviconDriverObserver {
 public:
  ~IconWatch() override { All().erase(this); }

  static std::set<IconWatch*>& All() {
    static base::NoDestructor<std::set<IconWatch*>> watches;
    return *watches;
  }

  const std::string& png() const { return png_; }
  content::WebContents* contents() { return &GetWebContents(); }

  void Tell() {
    const std::string id = png_.empty() ? "" : CraView::TabAnywhere(contents());
    if (!id.empty()) {
      Answer(base::DictValue()
                 .Set("do", "pageIcon")
                 .Set("id", id)
                 .Set("url", contents()->GetLastCommittedURL().spec())
                 .Set("title", base::NumberToString(base::PersistentHash(png_)))
                 .Set("on", contents()->GetBrowserContext()->IsOffTheRecord()));
    }
  }

  // favicon::FaviconDriverObserver:
  void OnFaviconUpdated(favicon::FaviconDriver*, NotificationIconType type, const GURL& icon, bool, const gfx::Image& image) override {
    // A page that took its icon away keeps the one it had, as on the Mac.
    if (type != NON_TOUCH_16_DIP || icon.is_empty() || image.IsEmpty()) {
      return;
    }
    std::string png = Png(image.AsImageSkia().GetRepresentation(2.0f).GetBitmap());
    if (!png.empty() && png != png_) {
      png_ = std::move(png);
      Tell();
    }
  }

  // content::WebContentsObserver:
  void DidFinishNavigation(content::NavigationHandle* navigation) override {
    if (!navigation->IsInPrimaryMainFrame() || !navigation->HasCommitted()) {
      return;
    }
    // On the same host the icon stays until the new page's comes (FaviconKey.key(after:goingTo:)).
    if (const std::string host(contents()->GetLastCommittedURL().host()); host != host_) {
      host_ = host;
      png_.clear();
    }
  }
  void WebContentsDestroyed() override { driver_.Reset(); }

 private:
  explicit IconWatch(content::WebContents* contents)
      : content::WebContentsUserData<IconWatch>(*contents), content::WebContentsObserver(contents), host_(contents->GetLastCommittedURL().host()) {
    All().insert(this);
    if (favicon::ContentFaviconDriver* driver = favicon::ContentFaviconDriver::FromWebContents(contents)) {
      driver_.Observe(driver);
      // One that came before the page was a tab's.
      if (driver->FaviconIsValid()) {
        png_ = Png(driver->GetFavicon().AsImageSkia().GetRepresentation(2.0f).GetBitmap());
      }
    }
  }

  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  std::string host_;
  std::string png_;
  base::ScopedObservation<favicon::FaviconDriver, favicon::FaviconDriverObserver> driver_{this};
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(IconWatch);

// MARK: Chromium's

using PictureCallback = base::OnceCallback<void(scoped_refptr<base::RefCountedMemory>)>;

base::CancelableTaskTracker& Tracker() {
  static base::NoDestructor<base::CancelableTaskTracker> tracker;
  return *tracker;
}

favicon::FaviconService* Icons(Profile* profile) {
  return profile ? FaviconServiceFactory::GetForProfile(profile, ServiceAccessType::EXPLICIT_ACCESS) : nullptr;
}

// The first of the profiles' that has one for the page, or for its host.
void Find(std::vector<base::WeakPtr<Profile>> profiles, const GURL& page, int size, PictureCallback done) {
  favicon::FaviconService* service = nullptr;
  while (!service && !profiles.empty()) {
    service = Icons(profiles.front().get());
    profiles.erase(profiles.begin());
  }
  if (!service) {
    std::move(done).Run(nullptr);
    return;
  }
  service->GetRawFaviconForPageURL(page, {favicon_base::IconType::kFavicon}, size, /*fallback_to_host=*/true,
                                   base::BindOnce(
                                       [](std::vector<base::WeakPtr<Profile>> rest, const GURL& page, int size, PictureCallback done,
                                          const favicon_base::FaviconRawBitmapResult& found) {
                                         if (found.is_valid()) {
                                           std::move(done).Run(found.bitmap_data);
                                         } else {
                                           Find(std::move(rest), page, size, std::move(done));
                                         }
                                       },
                                       std::move(profiles), page, size, std::move(done)),
                                   &Tracker());
}

// MARK: A site never opened

constexpr net::NetworkTrafficAnnotationTag kTraffic = net::DefineNetworkTrafficAnnotation("cra_site_icon", R"(
    semantics {
      sender: "Cra"
      description: "The icon of a site in the sidebar or among the command bar's rows that Cra has none for: its home page, then the icon that names."
      trigger: "Such a row is on screen, once a launch for each site, never in an incognito window."
      data: "None: no cookies."
      destination: WEBSITE
    }
    policy {
      cookies_allowed: NO
      setting: "Remove the tab."
      policy_exception_justification: "Not implemented."
    })");

constexpr size_t kPageMost = 512 * 1024, kIconMost = 1024 * 1024;

// Alive until they answer. On the main thread.
std::set<std::unique_ptr<network::SimpleURLLoader>, base::UniquePtrComparator>& InFlight() {
  static base::NoDestructor<std::set<std::unique_ptr<network::SimpleURLLoader>, base::UniquePtrComparator>> loaders;
  return *loaders;
}

// `done` has the status, 0 when nothing answered, where it ended and at most `most` bytes of what is there.
void Get(const GURL& url, bool local, size_t most, base::OnceCallback<void(int status, const GURL& ended, std::string body)> done) {
  Profile* profile = EngineProfile();
  if (!profile || !url.SchemeIsHTTPOrHTTPS()) {
    std::move(done).Run(0, url, "");
    return;
  }
  auto request = std::make_unique<network::ResourceRequest>();
  request->url = url;
  request->credentials_mode = network::mojom::CredentialsMode::kOmit;
  std::unique_ptr<network::SimpleURLLoader> owned = network::SimpleURLLoader::Create(std::move(request), kTraffic);
  network::SimpleURLLoader* loader = owned.get();
  loader->SetAllowHttpErrorResults(true);
  // A longer page's head is still at its start.
  loader->SetAllowPartialResults(true);
  loader->SetTimeoutDuration(base::Seconds(10));
  if (!local) {
    // By the address it connects to, at each redirect too (SiteIcon.mayConnect).
    loader->SetURLLoaderFactoryOptions(network::mojom::kURLLoadOptionBlockLocalRequest);
  }
  InFlight().insert(std::move(owned));
  loader->DownloadToString(profile->GetDefaultStoragePartition()->GetURLLoaderFactoryForBrowserProcess().get(),
                           base::BindOnce(
                               [](network::SimpleURLLoader* loader, const GURL& asked, decltype(done) done, std::optional<std::string> body) {
                                 const network::mojom::URLResponseHead* head = loader->ResponseInfo();
                                 const int status = head && head->headers ? head->headers->response_code() : 0;
                                 const GURL ended = loader->GetFinalURL().is_valid() ? loader->GetFinalURL() : asked;
                                 InFlight().erase(InFlight().find(loader));
                                 std::move(done).Run(body ? status : 0, ended, std::move(body).value_or(""));
                               },
                               loader, url, std::move(done)),
                           most);
}

struct Wanted {
  std::string id;
  GURL page;
  bool local;
  std::vector<GURL> icons;
};

void FetchIcon(Wanted wanted) {
  if (wanted.icons.empty()) {
    Answer(base::DictValue().Set("do", "iconFetched").Set("id", wanted.id).Set("on", false));
    return;
  }
  const GURL icon = wanted.icons.front();
  wanted.icons.erase(wanted.icons.begin());
  const bool local = wanted.local;
  Get(icon, local, kIconMost,
      base::BindOnce(
          [](Wanted wanted, const GURL& icon, int status, const GURL&, std::string body) {
            if (status < 200 || status >= 300 || body.size() >= kIconMost) {
              FetchIcon(std::move(wanted));
              return;
            }
            DrawIcon(std::move(body), base::BindOnce(
                                          [](Wanted wanted, const GURL& icon, std::string png, gfx::Size size) {
                                            if (png.empty()) {
                                              FetchIcon(std::move(wanted));
                                              return;
                                            }
                                            KeepIcon(EngineProfile(), wanted.page, icon, std::move(png), size);
                                            TellTaken(wanted.page.spec());
                                            Answer(base::DictValue().Set("do", "iconFetched").Set("id", wanted.id).Set("on", true));
                                          },
                                          std::move(wanted), icon));
          },
          std::move(wanted), icon));
}

}  // namespace

void WatchIcon(content::WebContents* contents) {
  IconWatch::CreateForWebContents(contents);
}

void TellIcon(content::WebContents* contents) {
  if (IconWatch* watch = IconWatch::FromWebContents(contents)) {
    watch->Tell();
  }
}

void IconPicture(Profile* profile, const std::string& path, PictureCallback done) {
  const GURL asked(base::StrCat({kInterfaceURL, path}));
  std::string tab, folder, address, pixels;
  net::GetValueForKeyInQuery(asked, "tab", &tab);
  net::GetValueForKeyInQuery(asked, "profile", &folder);
  net::GetValueForKeyInQuery(asked, "page", &address);
  net::GetValueForKeyInQuery(asked, "size", &pixels);
  if (!tab.empty()) {
    for (IconWatch* watch : IconWatch::All()) {
      if (!watch->png().empty() && CraView::TabAnywhere(watch->contents()) == tab) {
        std::move(done).Run(base::MakeRefCounted<base::RefCountedString>(watch->png()));
        return;
      }
    }
  }
  const GURL page(address);
  int size = 0;
  if (!page.is_valid() || !base::StringToInt(pixels, &size) || size < 16 || size > 128) {
    std::move(done).Run(nullptr);
    return;
  }
  std::vector<base::WeakPtr<Profile>> profiles;
  if (IsProfileFolder(folder)) {
    // One that isn't loaded yet tells the shell once it is, and its rows ask again.
    ProfileManager* manager = g_browser_process->profile_manager();
    if (Profile* open = manager->GetProfileByPath(manager->user_data_dir().AppendASCII(folder))) {
      profiles.push_back(open->GetWeakPtr());
    }
  }
  if (profile) {
    profiles.push_back(profile->GetWeakPtr());
  }
  Find(std::move(profiles), page, size, std::move(done));
}

void DrawIcon(std::string bytes, base::OnceCallback<void(std::string, gfx::Size)> done) {
  if (const auto [width, height] = PngSize(bytes); width > 0 && width <= 1024 && height > 0 && height <= 1024) {
    std::move(done).Run(std::move(bytes), gfx::Size(width, height));
    return;
  }
  content::WebContents* drawer = CraView::AnyInterface();
  if (!drawer || bytes.empty() || bytes.size() > kIconMost) {
    std::move(done).Run("", gfx::Size());
    return;
  }
  const GURL picture(base::StrCat({"data:", PictureType(bytes), ";base64,", base::Base64Encode(bytes)}));
  drawer->DownloadImage(picture, /*is_favicon=*/false, /*preferred_size=*/gfx::Size(64, 64), /*max_bitmap_size=*/64, /*bypass_cache=*/false,
                           base::BindOnce(
                               [](decltype(done) done, int, int, const GURL&, const std::vector<SkBitmap>& drawn, const std::vector<gfx::Size>&) {
                                 const auto widest = std::ranges::max_element(drawn, {}, &SkBitmap::width);
                                 std::string png = widest == drawn.end() ? std::string() : Png(*widest);
                                 const gfx::Size size = png.empty() ? gfx::Size() : gfx::Size(widest->width(), widest->height());
                                 std::move(done).Run(std::move(png), size);
                               },
                               std::move(done)));
}

void KeepIcon(Profile* profile, const GURL& page, const GURL& icon, std::string png, const gfx::Size& size) {
  if (favicon::FaviconService* service = Icons(profile)) {
    service->MergeFavicon(page, icon, favicon_base::IconType::kFavicon, base::MakeRefCounted<base::RefCountedString>(std::move(png)), size);
  }
}

void TellTaken(const std::string& pages) {
  Answer(base::DictValue().Set("do", "iconsTaken").Set("text", pages));
}

bool RunIcons(const base::DictValue& run) {
  const std::string verb = TextFrom(run, "do"), id = TextFrom(run, "id"), text = TextFrom(run, "text");
  const bool local = run.FindInt("n").value_or(0) == 1;
  if (verb == "iconPage") {
    Get(GURL(text), local, kPageMost, base::BindOnce(
                                          [](const std::string& id, int status, const GURL& ended, std::string body) {
                                            // An error's page names no icon, though the site may have one. JSON is UTF-8.
                                            std::string page = status >= 200 && status < 300 ? base::UTF16ToUTF8(base::UTF8ToUTF16(body)) : std::string();
                                            Answer(base::DictValue().Set("do", "iconPage").Set("id", id).Set("on", status > 0).Set("url", ended.spec()).Set("title", std::move(page)));
                                          },
                                          id));
    return true;
  }
  if (verb == "iconFetch") {
    Wanted wanted{id, GURL(TextFrom(run, "title")), local, {}};
    for (const std::string& icon : base::SplitString(text, "\n", base::TRIM_WHITESPACE, base::SPLIT_WANT_NONEMPTY)) {
      wanted.icons.emplace_back(icon);
    }
    FetchIcon(std::move(wanted));
    return true;
  }
  return false;
}

}  // namespace cra_desktop
