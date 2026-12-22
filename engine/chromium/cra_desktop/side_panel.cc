#include "cra_desktop/side_panel.h"

#include <set>
#include <utility>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/task/sequenced_task_runner.h"
#include "chrome/browser/extensions/api/side_panel/side_panel_service.h"
#include "chrome/browser/extensions/extension_tab_util.h"
#include "chrome/browser/extensions/extension_view_host.h"
#include "chrome/browser/extensions/extension_view_host_factory.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/extensions/extension_side_panel_utils.h"
#include "chrome/browser/ui/toolbar/toolbar_action_view_model.h"
#include "chrome/browser/ui/views/extensions/extension_view_views.h"
#include "components/tabs/public/tab_interface.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/extensions.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/extension_registry_observer.h"
#include "extensions/common/extension.h"
#include "ui/views/controls/native/native_view_host.h"
#include "ui/views/widget/widget.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

using Request = extensions::side_panel_util::CraSidePanelRequest;

void Tell(const std::string& window, base::DictValue told) {
  told.Set("do", "sidePanel");
  ShellLibrary::Get().Send(window, base::WriteJson(told).value_or("{}"));
}
void TellSoon(const std::string& window, base::DictValue told) {
  // Not from inside the extension system's own calls.
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&Tell, window, std::move(told)));
}

bool Take(content::WebContents* contents, const extensions::ExtensionId& id, Request request) {
  // With no page on screen the window's own blank one asks.
  tabs::TabInterface* tab = tabs::TabInterface::MaybeGetFromContents(contents);
  CraView* view = CraView::Showing(contents);
  if (!view && tab && tab->GetBrowserWindowInterface()) {
    view = CraView::ShowingFor(tab->GetBrowserWindowInterface());
  }
  if (!view) {
    return false;
  }
  content::BrowserContext* context = contents->GetBrowserContext();
  const extensions::Extension* extension = extensions::ExtensionRegistry::Get(context)->enabled_extensions().GetByID(id);
  if (!extension) {
    return true;
  }
  base::DictValue told;
  told.Set("title", request == Request::kToggle ? "toggle" : request == Request::kOpen ? "open" : "close");
  told.Set("text", id);
  told.Set("name", extension->name());
  told.Set("profile", CraView::ProfileFolder(Profile::FromBrowserContext(context)));
  if (const std::string shells = view->TabOf(contents); !shells.empty()) {
    told.Set("id", shells);
  }
  auto* service = extensions::SidePanelService::Get(context);
  if (request != Request::kClose && service) {
    const int number = extensions::ExtensionTabUtil::GetTabId(contents);
    const auto options = service->GetOptions(*extension, number);
    if (!options.path || options.path->empty() || !options.enabled.value_or(true)) {
      return true;
    }
    told.Set("url", extension->ResolveExtensionURL(*options.path).spec());
    told.Set("on", !service->GetSpecificOptionsForTab(*extension, number).path.has_value());
    if (std::string icon = view->ExtensionIcon(id); !icon.empty()) {
      told.Set("state", std::move(icon));
    }
  }
  Tell(view->window(), std::move(told));
  return true;
}

}  // namespace

void InstallSidePanels() {
  extensions::side_panel_util::SetCraSidePanelHandler(&Take);
}

// One panel's page. Its extension going away takes it at once: nothing of it may outlast that.
class SidePanels::Panel : public extensions::ExtensionRegistryObserver, public extensions::SidePanelService::Observer {
 public:
  Panel(CraView& window, const std::string& key, BrowserWindowInterface* browser, const extensions::Extension& extension, const GURL& url)
      : window_(window), key_(key), browser_(browser->GetWeakPtr()), id_(extension.id()), url_(url),
        folder_(CraView::ProfileFolder(browser->GetProfile())), window_id_(extensions::ExtensionTabUtil::GetWindowId(browser)) {
    Profile* profile = browser->GetProfile();
    registry_.Observe(extensions::ExtensionRegistry::Get(profile));
    service_.Observe(extensions::SidePanelService::Get(profile));
    host_ = extensions::ExtensionViewHostFactory::CreateSidePanelHost(extension, url, browser, /*tab_interface=*/nullptr);
    host_->SetCloseHandler(base::BindOnce(&Panel::PageCloses, base::Unretained(this)));
    view_ = window_->parent()->AddChildView(std::make_unique<ExtensionViewViews>(profile, host_.get()));
    view_->Init();
    service_.GetSource()->DispatchOnOpenedEvent(id_, window_id_, std::nullopt, url_.PathForRequestPiece());
  }
  ~Panel() override {
    if (service_.IsObserving()) {
      service_.GetSource()->DispatchOnClosedEvent(id_, window_id_, std::nullopt, url_.PathForRequestPiece());
    }
    Drop();
  }

  bool Is(const std::string& id, const std::string& folder, const GURL& url) const {
    return host_ && browser_ && id == id_ && folder == folder_ && url == url_;
  }
  ExtensionViewViews* view() const { return view_; }
  content::WebContents* contents() const { return host_ ? host_->host_contents() : nullptr; }

 private:
  void Drop() {
    if (view_) {
      ExtensionViewViews* view = std::exchange(view_, nullptr);
      view->parent()->RemoveChildViewT(view);
    }
    host_.reset();
  }
  void PageCloses(extensions::ExtensionHost* host) {
    TellSoon(window_->window(), base::DictValue().Set("title", "shut").Set("url", key_));
  }
  void Gone() { TellSoon(window_->window(), base::DictValue().Set("title", "gone").Set("text", id_).Set("profile", folder_)); }

  // extensions::ExtensionRegistryObserver:
  void OnExtensionUnloaded(content::BrowserContext* context, const extensions::Extension* extension, extensions::UnloadedExtensionReason reason) override {
    if (extension->id() == id_) {
      Drop();
      Gone();
    }
  }
  void OnShutdown(extensions::ExtensionRegistry* registry) override {
    registry_.Reset();
    Drop();
  }
  // extensions::SidePanelService::Observer:
  void OnPanelOptionsChanged(const extensions::ExtensionId& id, const extensions::api::side_panel::PanelOptions& options) override {
    // Turned off for every tab; a tab's own is asked for again with its next page.
    if (id == id_ && !options.tab_id && options.enabled && !*options.enabled) {
      Gone();
    }
  }
  void OnSidePanelServiceShutdown() override { service_.Reset(); }

  const raw_ref<CraView> window_;
  const std::string key_;
  const base::WeakPtr<BrowserWindowInterface> browser_;
  const std::string id_;
  const GURL url_;
  const std::string folder_;
  const int window_id_;
  std::unique_ptr<extensions::ExtensionViewHost> host_;
  raw_ptr<ExtensionViewViews> view_ = nullptr;
  base::ScopedObservation<extensions::ExtensionRegistry, extensions::ExtensionRegistryObserver> registry_{this};
  base::ScopedObservation<extensions::SidePanelService, extensions::SidePanelService::Observer> service_{this};
};

SidePanels::SidePanels(CraView& window) : window_(window) {}
SidePanels::~SidePanels() = default;

void SidePanels::Clear() {
  panels_.clear();
}

void SidePanels::Read(const base::DictValue& state) {
  const base::ListValue* wanted = state.FindList("sidePanels");
  const base::DictValue* on_screen = state.FindDict("sidePanel");
  const std::string* key = on_screen ? on_screen->FindString("key") : nullptr;
  if (!wanted && panels_.empty()) {
    shown_.clear();
    return;
  }
  bool had_keys = false;
  if (ExtensionViewViews* was = shown()) {
    had_keys = was->HasFocus() || was->Contains(was->GetFocusManager() ? was->GetFocusManager()->GetFocusedView() : nullptr);
  }
  std::set<std::string> kept;
  std::string opened;
  static const base::NoDestructor<base::ListValue> kNone;
  for (const base::Value& each : wanted ? *wanted : *kNone) {
    const base::DictValue* panel = each.GetIfDict();
    const std::string* at = panel ? panel->FindString("key") : nullptr;
    const std::string* id = panel ? panel->FindString("extension") : nullptr;
    const std::string* folder = panel ? panel->FindString("profile") : nullptr;
    const std::string* url = panel ? panel->FindString("url") : nullptr;
    if (!at || !id || !folder || !url) {
      continue;
    }
    if (const auto found = panels_.find(*at); found != panels_.end() && found->second->Is(*id, *folder, GURL(*url))) {
      kept.insert(*at);
      continue;
    }
    BrowserWindowInterface* browser = window_->BrowserOf(*folder);
    const extensions::Extension* extension =
        browser ? extensions::ExtensionRegistry::Get(browser->GetProfile())->enabled_extensions().GetByID(*id) : nullptr;
    if (!extension || !window_->parent()) {
      continue;
    }
    panels_.erase(*at);
    panels_[*at] = std::make_unique<Panel>(*window_, *at, browser, *extension, GURL(*url));
    kept.insert(*at);
    opened = *at;
  }
  std::erase_if(panels_, [&](const auto& panel) { return !kept.contains(panel.first); });
  shown_ = key ? *key : "";
  // A panel that opens takes the keys, unless the interface has them; one that goes gives them back to the page.
  if (ExtensionViewViews* view = shown()) {
    view->holder()->SetNativeViewCornerRadii(corners_);
    if (opened == shown_ && window_->GivesKeys()) {
      panels_[shown_]->contents()->Focus();
    }
  } else if (had_keys) {
    window_->FocusPage();
  }
}

void SidePanels::Place(std::optional<gfx::Rect> at, const gfx::RoundedCornersF& corners) {
  place_ = std::move(at);
  corners_ = corners;
  if (ExtensionViewViews* view = shown()) {
    view->holder()->SetNativeViewCornerRadii(corners_);
  }
}

ExtensionViewViews* SidePanels::shown() const {
  const auto found = panels_.find(shown_);
  return found == panels_.end() ? nullptr : found->second->view();
}

}  // namespace cra_desktop
