#include "cra_desktop/web_apps.h"

#include <map>
#include <memory>
#include <optional>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_writer.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/web_applications/app_browser_controller.h"
#include "chrome/browser/web_applications/mojom/user_display_mode.mojom.h"
#include "chrome/browser/web_applications/web_app_command_scheduler.h"
#include "chrome/browser/web_applications/web_app_filter.h"
#include "chrome/browser/web_applications/web_app_install_info.h"
#include "chrome/browser/web_applications/web_app_install_params.h"
#include "chrome/browser/web_applications/web_app_provider.h"
#include "chrome/browser/web_applications/web_app_registrar.h"
#include "components/tabs/public/tab_interface.h"
#include "components/webapps/browser/install_result_code.h"
#include "components/webapps/browser/installable/installable_metrics.h"
#include "components/webapps/browser/uninstall_result_code.h"
#include "components/webapps/common/web_app_id.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/navigation_throttle.h"
#include "content/public/browser/navigation_throttle_registry.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/shell_library.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/base/page_transition_types.h"
#include "ui/gfx/codec/png_codec.h"

namespace cra_desktop {
namespace {

// One install, from the shell's question to its end. Chrome's install callback, run exactly once, owns it.
struct Pending {
  std::string id;
  std::string ready;  // the numbers the shell waits with, "" once answered
  std::string done;
  std::unique_ptr<web_app::WebAppInstallInfo> info;
  web_app::WebAppInstallationAcceptanceCallback accept;
};

std::map<content::WebContents*, Pending*>& Installs() {
  static base::NoDestructor<std::map<content::WebContents*, Pending*>> installs;
  return *installs;
}

web_app::WebAppProvider* ProviderFor(Profile* profile) {
  return profile ? web_app::WebAppProvider::GetForWebApps(profile) : nullptr;
}

std::string LargestIcon(const web_app::WebAppInstallInfo& info) {
  const SkBitmap* largest = nullptr;
  for (const auto& [size, bitmap] : info.icon_bitmaps.any) {
    if (!largest || bitmap.width() > largest->width()) {
      largest = &bitmap;
    }
  }
  const std::optional<std::vector<uint8_t>> png =
      largest ? gfx::PNGCodec::EncodeBGRASkBitmap(*largest, /*discard_transparency=*/false) : std::nullopt;
  return png ? base::Base64Encode(*png) : "";
}

// Chrome ends the install, which answers.
void Decline(Pending* pending) {
  if (pending->accept) {
    std::move(pending->accept).Run(false, std::move(pending->info), base::DoNothing());
  }
}

void Prepare(content::WebContents* contents, const std::string& id, const std::string& token) {
  Profile* profile = Profile::FromBrowserContext(contents->GetBrowserContext());
  web_app::WebAppProvider* provider = ProviderFor(profile);
  if (!provider || profile->IsOffTheRecord()) {
    Answer(id, token, base::Value(""));
    return;
  }
  if (const auto found = Installs().find(contents); found != Installs().end()) {
    Pending* earlier = found->second;
    Installs().erase(found);
    Decline(earlier);
  }
  auto* pending = new Pending{.id = id, .ready = token};
  Installs()[contents] = pending;
  provider->scheduler().FetchManifestAndInstall(
      webapps::WebappInstallSource::MENU_BROWSER_TAB, contents->GetWeakPtr(),
      base::BindOnce(
          [](Pending* pending, base::WeakPtr<web_app::WebAppScreenshotFetcher>, content::WebContents*,
             std::unique_ptr<web_app::WebAppInstallInfo> info, web_app::WebAppInstallationAcceptanceCallback accept) {
            base::DictValue read;
            read.Set("name", base::UTF16ToUTF8(info->title.value()));
            read.Set("start", info->start_url().spec());
            read.Set("scope", info->scope.spec());
            read.Set("manifest", !info->is_diy_app);
            read.Set("icon", LargestIcon(*info));
            pending->info = std::move(info);
            pending->accept = std::move(accept);
            Answer(pending->id, std::exchange(pending->ready, ""), base::Value(std::move(read)));
          },
          pending),
      base::BindOnce(
          [](Pending* pending, const webapps::AppId& app, webapps::InstallResultCode code) {
            std::erase_if(Installs(), [&](const auto& each) { return each.second == pending; });
            if (!pending->ready.empty()) {
              Answer(pending->id, pending->ready, base::Value(""));
            }
            if (!pending->done.empty()) {
              Answer(pending->id, pending->done, base::Value(webapps::IsSuccess(code) ? app : std::string()));
            }
            delete pending;
          },
          pending),
      web_app::FallbackBehavior::kUseFallbackInfoWhenNotInstallable);
}

void Finish(content::WebContents* contents, const std::string& id, const std::string& name, const std::string& token) {
  const auto found = Installs().find(contents);
  if (found == Installs().end() || !found->second->accept || !found->second->info) {
    Answer(id, token, base::Value(""));
    return;
  }
  Pending* pending = found->second;
  pending->done = token;
  if (name.empty()) {
    Decline(pending);
    return;
  }
  pending->info->title = base::UTF8ToUTF16(name);
  // Always a window of its own: that is what installing a site is for here, and Gmail's manifest asks for a tab.
  pending->info->user_display_mode = web_app::mojom::UserDisplayMode::kStandalone;
  // Chrome's own flow moves the tab into the new window; Cra keeps its tab, and the shell opens the app.
  std::move(pending->accept).Run(true, std::move(pending->info), base::DoNothing());
}

void List(const std::string& token, Profile* profile) {
  web_app::WebAppProvider* provider = ProviderFor(profile);
  if (!provider) {
    Answer("", token, base::Value(base::ListValue()));
    return;
  }
  provider->on_registry_ready().Post(FROM_HERE, base::BindOnce(
                                                    [](const std::string& token, base::WeakPtr<Profile> profile) {
                                                      base::ListValue apps;
                                                      web_app::WebAppProvider* provider = ProviderFor(profile.get());
                                                      if (provider) {
                                                        const web_app::WebAppRegistrar& registrar = provider->registrar_unsafe();
                                                        for (const webapps::AppId& app : registrar.GetAppIds(web_app::WebAppFilter::InstalledInChrome())) {
                                                          apps.Append(base::DictValue()
                                                                          .Set("id", app)
                                                                          .Set("name", registrar.GetAppShortName(app))
                                                                          .Set("start", registrar.GetAppStartUrl(app).spec())
                                                                          .Set("scope", registrar.GetAppScope(app).spec()));
                                                        }
                                                      }
                                                      Answer("", token, base::Value(std::move(apps)));
                                                    },
                                                    token, profile->GetWeakPtr()));
}

void Launch(const std::string& app, Profile* profile) {
  web_app::WebAppProvider* provider = ProviderFor(profile);
  if (provider && provider->registrar_unsafe().AppMatches(app, web_app::WebAppFilter::InstalledInChrome())) {
    provider->scheduler().LaunchApp(app, std::nullopt, base::DoNothing());
  }
}

void Remove(const std::string& app, const std::string& token, Profile* profile) {
  web_app::WebAppProvider* provider = ProviderFor(profile);
  if (!provider || app.empty()) {
    Answer("", token, base::Value(""));
    return;
  }
  provider->scheduler().RemoveUserUninstallableManagements(
      app, webapps::WebappUninstallSource::kAppMenu,
      base::BindOnce([](const std::string& token,
                        webapps::UninstallResultCode code) { Answer("", token, base::Value(webapps::UninstallSucceeded(code) ? "removed" : "")); },
                     token));
}

// The app `contents` is a page of, in an app's own window (not a tab of Cra's, not a pop-up).
const web_app::AppBrowserController* AppWindowOf(content::WebContents* contents) {
  tabs::TabInterface* tab = tabs::TabInterface::MaybeGetFromContents(contents);
  BrowserWindowInterface* window = tab ? tab->GetBrowserWindowInterface() : nullptr;
  return window && web_app::AppBrowserController::IsWebApp(window) ? web_app::AppBrowserController::From(window) : nullptr;
}

// Only a click's own link: a redirect, a sign-in the page starts by itself or a form keeps the app working in its window.
class WebAppThrottle : public content::NavigationThrottle {
 public:
  explicit WebAppThrottle(content::NavigationThrottleRegistry& registry) : content::NavigationThrottle(registry) {}

  ThrottleCheckResult WillStartRequest() override {
    content::NavigationHandle* handle = navigation_handle();
    content::WebContents* contents = handle->GetWebContents();
    const ui::PageTransition transition = handle->GetPageTransition();
    if (!handle->IsInPrimaryMainFrame() || !handle->IsRendererInitiated() || !handle->HasUserGesture() || handle->IsPost() ||
        contents->GetController().IsInitialNavigation() || !ui::PageTransitionCoreTypeIs(transition, ui::PAGE_TRANSITION_LINK) ||
        (transition & ui::PAGE_TRANSITION_FORWARD_BACK) || !handle->GetURL().SchemeIsHTTPOrHTTPS()) {
      return PROCEED;
    }
    const web_app::AppBrowserController* app = AppWindowOf(contents);
    web_app::WebAppProvider* provider = ProviderFor(Profile::FromBrowserContext(contents->GetBrowserContext()));
    if (!app || !provider) {
      return PROCEED;
    }
    const std::optional<std::string> link = base::WriteJson(base::DictValue()
                                                                .Set("do", "appLink")
                                                                .Set("url", handle->GetURL().spec())
                                                                .Set("text", provider->registrar_unsafe().GetAppScope(app->app_id()).spec()));
    return link && ShellLibrary::Get().Send("", *link) ? CANCEL_AND_IGNORE : PROCEED;
  }
  const char* GetNameForLogging() override { return "CraWebAppThrottle"; }
};

}  // namespace

bool RunWebAppOrder(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* token = run.FindString("title");
  if ((verb != "prepareApp" && verb != "finishApp") || !token) {
    return false;
  }
  if (verb == "prepareApp") {
    Prepare(contents, id, *token);
  } else {
    const std::string* name = run.FindString("text");
    Finish(contents, id, name ? *name : "", *token);
  }
  return true;
}

bool RunWebApps(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  const std::string* title = run.FindString("title");
  const std::string app = text ? *text : "", token = title ? *title : "";
  if (verb == "apps") {
    WithProfile(run.FindString("profile"), base::BindOnce(&List, token));
  } else if (verb == "launchApp") {
    WithProfile(run.FindString("profile"), base::BindOnce(&Launch, app));
  } else if (verb == "removeApp") {
    WithProfile(run.FindString("profile"), base::BindOnce(&Remove, app, token));
  } else {
    return false;
  }
  return true;
}

void AddWebAppThrottle(content::NavigationThrottleRegistry& registry) {
  if (AppWindowOf(registry.GetNavigationHandle().GetWebContents())) {
    registry.AddThrottle(std::make_unique<WebAppThrottle>(registry));
  }
}

}  // namespace cra_desktop
