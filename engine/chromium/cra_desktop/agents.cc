#include "cra_desktop/agents.h"

#include <algorithm>
#include <cstdint>
#include <map>
#include <optional>
#include <string_view>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/containers/span.h"
#include "base/environment.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/scoped_refptr.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/string_view_util.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "base/task/thread_pool.h"
#include "base/time/time.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/extensions/component_loader.h"
#include "chrome/browser/platform_util.h"
#include "chrome/browser/printing/printing_init.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_destroyer.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "chrome/browser/sessions/session_tab_helper_factory.h"
#include "components/download/public/common/download_item.h"
#include "components/download/public/common/download_url_parameters.h"
#include "components/sessions/content/session_tab_helper.h"
#include "components/zoom/zoom_controller.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/devtools_agent_host_client.h"
#include "content/public/browser/download_manager.h"
#include "content/public/browser/download_request_utils.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_delegate.h"
#include "content/public/browser/web_contents_observer.h"
#include "content/public/browser/web_contents_user_data.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/api/declarative_net_request/rules_monitor_service.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/extension_registry_observer.h"
#include "extensions/common/api/declarative_net_request.h"
#include "extensions/common/extension.h"
#include "net/traffic_annotation/network_traffic_annotation.h"
#include "skia/ext/image_operations.h"
#include "third_party/blink/public/common/page/page_zoom.h"
#include "third_party/skia/include/core/SkBitmap.h"
#include "ui/aura/client/window_parenting_client.h"
#include "ui/aura/window.h"
#include "ui/compositor/compositor.h"
#include "ui/compositor/layer.h"
#include "ui/display/types/display_constants.h"
#include "ui/gfx/codec/jpeg_codec.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/rect.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

using extensions::api::declarative_net_request::Rule;

// The Mac's hidden container.
constexpr gfx::Size kPage(1280, 800);
constexpr int64_t kMostSaved = 64 * 1024 * 1024;

// An agent's helper opened the browser, and the person has done nothing in it.
bool g_away = false;

AgentWindows& Windows() {
  static base::NoDestructor<AgentWindows> windows;
  return *windows;
}

void Tell(const std::string& id, std::string_view what, base::DictValue told = base::DictValue()) {
  told.Set("do", "agentPage");
  told.Set("id", id);
  told.Set("title", what);
  ShellLibrary::Get().Send("", base::WriteJson(told).value_or("{}"));
}

void Later(base::OnceClosure run) {
  base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, std::move(run));
}

// A page draws nothing without a window's compositor, nor with that of one put away: an agent's page that has none borrows one,
// and is as awake as it needs to be for the picture it is asked for.
void LetDraw(content::WebContents* contents) {
  aura::Window* mine = contents->GetNativeView();
  if (!mine->GetRootWindow()) {
    if (aura::Window* window = Windows().window ? Windows().window.Run() : nullptr) {
      aura::client::ParentWindowWithContext(mine, window->GetRootWindow(), gfx::Rect(kPage), display::kInvalidDisplayId);
    }
  }
  if (mine->GetRootWindow() && mine->layer() && mine->layer()->GetCompositor() && !mine->layer()->GetCompositor()->IsVisible()) {
    mine->layer()->GetCompositor()->SetVisible(true);
  }
}

// MARK: A page's DevTools

// No menu comes up on a page while it has this: an agent's right click is the page's alone.
class NoMenus : public content::WebContentsUserData<NoMenus> {
 public:
  ~NoMenus() override = default;

 private:
  explicit NoMenus(content::WebContents* contents) : content::WebContentsUserData<NoMenus>(*contents) {}
  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();
};
WEB_CONTENTS_USER_DATA_KEY_IMPL(NoMenus);

class Talk;
std::map<std::string, std::unique_ptr<Talk>>& Talks() {
  static base::NoDestructor<std::map<std::string, std::unique_ptr<Talk>>> talks;
  return *talks;
}

class Talk : public content::DevToolsAgentHostClient {
 public:
  Talk(std::string id, content::WebContents* contents) : id_(std::move(id)), contents_(contents->GetWeakPtr()) {
    host_ = content::DevToolsAgentHost::GetOrCreateFor(contents);
    if (!host_->AttachClient(this)) {
      host_ = nullptr;
    }
  }
  ~Talk() override {
    if (host_) {
      std::exchange(host_, nullptr)->DetachClient(this);
    }
  }

  bool Is(content::WebContents* contents) const { return host_ && contents_.get() == contents; }
  void set_events(bool on) { events_ = on; }

  void Send(const std::string& message) {
    if (!contents_ || !host_) {
      Refuse(message);
      return;
    }
    // The agent's cursor is drawn over the page by its zoom.
    if (const double zoom = blink::ZoomLevelToZoomFactor(zoom::ZoomController::GetZoomLevelForWebContents(contents_.get())); zoom != zoom_) {
      zoom_ = zoom;
      Tell(id_, "zoom", base::DictValue().Set("x", zoom));
    }
    if (message.find(R"("method":"Page.captureScreenshot")") != std::string::npos) {
      LetDraw(contents_.get());
    }
    host_->DispatchProtocolMessage(this, base::as_byte_span(message));
  }

  // content::DevToolsAgentHostClient:
  void DispatchProtocolMessage(content::DevToolsAgentHost* host, base::span<const uint8_t> message) override {
    const std::string_view text = base::as_string_view(message);
    if (events_ || text.starts_with(R"({"id":)")) {
      Tell(id_, "said", base::DictValue().Set("text", text));
    }
  }
  void AgentHostClosed(content::DevToolsAgentHost* host) override {
    host_ = nullptr;
    // Whatever waits for an answer is told by the page's own end. This may be inside a call of ours.
    Later(base::BindOnce([](const std::string& id) {
      if (const auto found = Talks().find(id); found != Talks().end() && !found->second->host_) {
        Talks().erase(found);
      }
    }, id_));
  }
  std::string GetTypeForMetrics() override { return "Other"; }

 private:
  void Refuse(const std::string& message) {
    const std::optional<base::DictValue> asked = base::JSONReader::ReadDict(message, base::JSON_PARSE_RFC);
    if (const std::optional<int> id = asked ? asked->FindInt("id") : std::nullopt) {
      Tell(id_, "said", base::DictValue().Set("text", base::WriteJson(base::DictValue().Set("id", *id).Set(
          "error", base::DictValue().Set("message", "no DevTools session for this page"))).value_or("{}")));
    }
  }

  const std::string id_;
  const base::WeakPtr<content::WebContents> contents_;
  scoped_refptr<content::DevToolsAgentHost> host_;
  bool events_ = false;
  double zoom_ = 0;
};

Talk& TalkTo(const std::string& id, content::WebContents* contents) {
  std::unique_ptr<Talk>& talk = Talks()[id];
  if (!talk || !talk->Is(contents)) {
    talk = std::make_unique<Talk>(id, contents);
  }
  return *talk;
}

// MARK: Pages of an agent's own

class AgentPage;
std::map<std::string, std::unique_ptr<AgentPage>>& Pages() {
  static base::NoDestructor<std::map<std::string, std::unique_ptr<AgentPage>>> pages;
  return *pages;
}
// Those whose profile still loads, and what is asked of them meanwhile.
std::map<std::string, std::vector<base::DictValue>>& Coming() {
  static base::NoDestructor<std::map<std::string, std::vector<base::DictValue>>> coming;
  return *coming;
}

class AgentPage : public content::WebContentsDelegate, public content::WebContentsObserver, public ProfileObserver, public download::DownloadItem::Observer {
 public:
  AgentPage(std::string id, std::unique_ptr<content::WebContents> contents) : id_(std::move(id)), contents_(std::move(contents)) {
    profile_.Observe(Profile::FromBrowserContext(contents_->GetBrowserContext()));
    contents_->SetDelegate(this);
    contents_->SetAudioMuted(true);
    contents_->Resize(gfx::Rect(kPage));
    // Its timers and its drawing go on though nobody sees it.
    awake_ = contents_->IncrementCapturerCount(kPage, /*stay_hidden=*/false, /*stay_awake=*/false, /*is_activity=*/false);
    CreateSessionServiceTabHelper(contents_.get());
    AddPageScripts(contents_.get());
    Observe(contents_.get());
  }
  ~AgentPage() override {
    EndDownload();
    Observe(nullptr);
    if (contents_) {
      contents_->SetDelegate(nullptr);
    }
  }

  content::WebContents* contents() { return contents_.get(); }

  std::unique_ptr<content::WebContents> Give() {
    EndDownload();
    Observe(nullptr);
    awake_.RunAndReset();
    contents_->SetDelegate(nullptr);
    return std::move(contents_);
  }

  // CraBrowser.startAgentDownload: one at a time, to the place the shell names, and no more than the Mac's.
  void Download(const GURL& url, const base::FilePath& file) {
    EndDownload();
    wanted_ = url;
    cancelled_ = false;
    std::unique_ptr<download::DownloadUrlParameters> params =
        content::DownloadRequestUtils::CreateDownloadForWebContentsMainFrame(contents_.get(), url, MISSING_TRAFFIC_ANNOTATION);
    params->set_file_path(file);
    params->set_prompt(false);
    params->set_callback(base::BindOnce(&AgentPage::DownloadBegan, weak_factory_.GetWeakPtr(), ++turn_));
    contents_->GetBrowserContext()->GetDownloadManager()->DownloadUrl(std::move(params));
  }
  void CancelDownload() {
    cancelled_ = true;
    if (item_) {
      item_->Cancel(/*user_cancel=*/false);
    }
  }

  // content::WebContentsDelegate: it opens nothing, and saves what its agent asked for alone.
  bool IsWebContentsCreationOverridden(content::RenderFrameHost* opener, content::SiteInstance* source, content::mojom::WindowContainerType type, const GURL& opener_url,
                                       const std::string& frame_name, const GURL& target_url) override {
    return true;
  }
  void CanDownload(const GURL& url, const std::string& method, base::OnceCallback<void(bool)> callback) override {
    std::move(callback).Run(!wanted_.is_empty() && url == wanted_);
  }
  bool HandleContextMenu(content::RenderFrameHost& frame, const content::ContextMenuParams& params) override { return true; }

  // content::WebContentsObserver:
  void DidFinishNavigation(content::NavigationHandle* navigation) override {
    if (navigation->IsInPrimaryMainFrame() && navigation->HasCommitted()) {
      Tell(id_, "committed", base::DictValue().Set("url", contents_->GetLastCommittedURL().spec()));
    }
  }
  void DidStartLoading() override { Tell(id_, "loading", base::DictValue().Set("on", true)); }
  void DidStopLoading() override { Tell(id_, "loading", base::DictValue().Set("on", false)); }
  void TitleWasSet(content::NavigationEntry* entry) override { Tell(id_, "named", base::DictValue().Set("text", base::UTF16ToUTF8(contents_->GetTitle()))); }

  // ProfileObserver: a page doesn't outlive its profile.
  void OnProfileWillBeDestroyed(Profile* profile) override {
    const std::string id = id_;
    Talks().erase(id);
    Tell(id, "gone");
    Pages().erase(id);
  }

  // download::DownloadItem::Observer:
  void OnDownloadUpdated(download::DownloadItem* item) override {
    if (item->GetState() == download::DownloadItem::IN_PROGRESS && (cancelled_ || item->GetReceivedBytes() > kMostSaved || item->GetTotalBytes() > kMostSaved)) {
      cancelled_ = true;
      // Says so itself, from inside.
      item->Cancel(/*user_cancel=*/false);
      return;
    }
    const auto state = item->GetState();
    TellDownload(cancelled_ || state == download::DownloadItem::CANCELLED ? "cancelled"
                 : state == download::DownloadItem::COMPLETE              ? "complete"
                 : state == download::DownloadItem::INTERRUPTED           ? "interrupted"
                                                                          : "running",
                 item);
    if (item_ && state != download::DownloadItem::IN_PROGRESS) {
      Forget();
    }
  }
  void OnDownloadDestroyed(download::DownloadItem* item) override { Forget(); }

 private:
  void DownloadBegan(int turn, download::DownloadItem* item, download::DownloadInterruptReason reason) {
    if (turn != turn_) {
      if (item) {
        item->Cancel(/*user_cancel=*/false);
      }
      return;
    }
    if (!item) {
      wanted_ = GURL();
      TellDownload(cancelled_ ? "cancelled" : "interrupted", nullptr);
      return;
    }
    item_ = item;
    item->AddObserver(this);
    OnDownloadUpdated(item);
  }
  void TellDownload(std::string_view state, download::DownloadItem* item) {
    base::DictValue told;
    told.Set("state", state);
    if (item) {
      told.Set("x", static_cast<double>(item->GetReceivedBytes()));
      told.Set("y", static_cast<double>(item->GetTotalBytes()));
      told.Set("text", item->GetSuggestedFilename());
    }
    Tell(id_, "download", std::move(told));
  }
  void Forget() {
    if (item_) {
      std::exchange(item_, nullptr)->RemoveObserver(this);
    }
    wanted_ = GURL();
  }
  void EndDownload() {
    ++turn_;
    if (download::DownloadItem* item = item_) {
      Forget();
      if (item->GetState() == download::DownloadItem::IN_PROGRESS) {
        item->Cancel(/*user_cancel=*/false);
      }
    }
    wanted_ = GURL();
  }

  const std::string id_;
  std::unique_ptr<content::WebContents> contents_;
  base::ScopedClosureRunner awake_;
  base::ScopedObservation<Profile, ProfileObserver> profile_{this};
  GURL wanted_;
  raw_ptr<download::DownloadItem> item_ = nullptr;
  int turn_ = 0;
  bool cancelled_ = false;
  base::WeakPtrFactory<AgentPage> weak_factory_{this};
};

// A session with `clean` has a profile of its own, in memory alone, made on an empty one of Yor's: one made on the person's would
// read their passwords and site settings (bridge.mm's AgentCleanProfile).
constexpr char kClean[] = "Agent Clean ";
constexpr char kCleanBase[] = "Agent Clean 00000000-0000-0000-0000-000000000000";
std::map<std::string, Profile::OTRProfileID>& Cleans() {
  static base::NoDestructor<std::map<std::string, Profile::OTRProfileID>> cleans;
  return *cleans;
}

void Open(const std::string& id, const GURL& url, const std::string& clean, Profile* profile) {
  const auto coming = Coming().find(id);
  // Closed before its profile was there.
  if (coming == Coming().end()) {
    return;
  }
  const std::vector<base::DictValue> asked = std::move(coming->second);
  Coming().erase(coming);
  if (!profile) {
    Tell(id, "gone");
    return;
  }
  if (!clean.empty()) {
    const auto own = Cleans().try_emplace(clean, Profile::OTRProfileID::CreateUniqueForDevTools()).first;
    profile = profile->GetOriginalProfile()->GetOffTheRecordProfile(own->second, /*create_if_needed=*/true);
  }
  content::WebContents::CreateParams params(profile);
  params.initially_hidden = true;
  if (aura::Window* window = Windows().window ? Windows().window.Run() : nullptr) {
    params.context = window;
  }
  std::unique_ptr<AgentPage>& page = Pages()[id];
  std::unique_ptr<content::WebContents> made = content::WebContents::Create(params);
  // For page_pdf, with chrome_devtools_session.cc's edit.
  printing::InitializePrintingForWebContents(made.get());
  page = std::make_unique<AgentPage>(id, std::move(made));
  Tell(id, "created");
  page->contents()->GetController().LoadURLWithParams(content::NavigationController::LoadURLParams(url));
  for (const base::DictValue& each : asked) {
    RunAgents(each);
  }
}

void EndClean(const std::string& folder) {
  const auto found = Cleans().find(folder);
  if (found == Cleans().end()) {
    return;
  }
  const Profile::OTRProfileID id = found->second;
  Cleans().erase(found);
  ProfileManager* profiles = g_browser_process->profile_manager();
  Profile* base = profiles ? profiles->GetProfileByPath(profiles->user_data_dir().AppendASCII(kCleanBase)) : nullptr;
  if (!base || !base->HasOffTheRecordProfile(id)) {
    return;
  }
  Profile* own = base->GetOffTheRecordProfile(id, /*create_if_needed=*/false);
  std::erase_if(Pages(), [&](const auto& page) { return page.second->contents()->GetBrowserContext() == own; });
  Later(base::BindOnce([](base::WeakPtr<Profile> profile) {
    if (profile) {
      ProfileDestroyer::DestroyOTRProfileWhenAppropriateWithTimeout(profile.get(), base::Seconds(60));
    }
  }, own->GetWeakPtr()));
}

// MARK: Headers

// An extension of Yor's own for the rules, as the block lists have theirs (blocking.cc), whose rules are left out on a site its
// ad blocking is off for: these are not.
constexpr char kHeadersId[] = "odcdicfndfbhfiebokaibmfckicgofip";
constexpr char kHeadersManifest[] = R"({
  "manifest_version": 3,
  "name": "Yor agents",
  "version": "1.0",
  "key": "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA6bhodDOHrn8P4Px8EpK1HdlzIwKwRAvPeahpY8J2QfVK+wCr5yWYAaRbKyBM74qSibGEybgMYdGQmvg6C88cPt+HJEBxkCkoemAgrRzqQN4MRawxWl9jOTbmuId5xrogvQsuR4svGWmoJcnyT7JusblzKWoaKYurRmwEyq6w2SyTu2o6j3pIULQSex3wjrA5Mr78NTqfZXgrqL9kyaAUMMeJfnAnYTLqSre5ZxFKF3RkBf2zrLsaopkot65l/JmehOpG9o5jkTrxH/xg2sqFhEsPschpHMLSOKYpLI0+keMlnUmDoc2IX7KGUd3w0K3Mgtn4zpCys8gJbKUEDYubcwIDAQAB",
  "permissions": ["declarativeNetRequest"],
  "host_permissions": ["http://*/*", "https://*/*"]
})";

class Headers;
std::map<std::string, std::unique_ptr<Headers>>& AllHeaders() {
  static base::NoDestructor<std::map<std::string, std::unique_ptr<Headers>>> all;
  return *all;
}

// One profile's rules, for as long as it runs.
class Headers : public extensions::ExtensionRegistryObserver {
 public:
  explicit Headers(Profile* profile) : profile_(profile) {
    registry_.Observe(extensions::ExtensionRegistry::Get(profile));
    extensions::ComponentLoader::Get(profile)->Add(kHeadersManifest, CraFolder().AppendASCII("blocklist"));
  }

  // One set at a time is on its way in; a later one takes the place of the one that waits, which is answered as it.
  void Take(const std::string& token, std::vector<Rule> rules) {
    tokens_.push_back(token);
    waiting_ = std::move(rules);
    Give();
  }

  // extensions::ExtensionRegistryObserver:
  void OnExtensionReady(content::BrowserContext* context, const extensions::Extension* extension) override {
    if (extension->id() == kHeadersId) {
      Give();
    }
  }
  void OnShutdown(extensions::ExtensionRegistry* registry) override {
    registry_.Reset();
    profile_ = nullptr;
  }

 private:
  void Give() {
    const extensions::Extension* extension =
        profile_ ? extensions::ExtensionRegistry::Get(profile_)->enabled_extensions().GetByID(kHeadersId) : nullptr;
    auto* service = profile_ ? extensions::declarative_net_request::RulesMonitorService::Get(profile_) : nullptr;
    if (!waiting_ || busy_ || !extension || !service) {
      return;
    }
    busy_ = true;
    // Out before the call, which can answer at once: Given would give the emptied set again, and the rules would be gone.
    std::vector<Rule> rules = *std::exchange(waiting_, std::nullopt);
    std::vector<int> before = ids_, next;
    for (const Rule& rule : rules) {
      next.push_back(rule.id);
    }
    service->UpdateSessionRules(*extension, std::move(before), std::move(rules),
                                base::BindOnce(&Headers::Given, weak_factory_.GetWeakPtr(), std::move(next), std::exchange(tokens_, {})));
  }
  void Given(std::vector<int> ids, std::vector<std::string> tokens, std::optional<std::string> error) {
    busy_ = false;
    // Refused: those before are in still.
    if (!error) {
      ids_ = std::move(ids);
    }
    for (const std::string& token : tokens) {
      base::DictValue told;
      told.Set("on", !error);
      if (error) {
        told.Set("text", *error);
      }
      Tell(token, "headers", std::move(told));
    }
    Give();
  }

  raw_ptr<Profile> profile_;
  base::ScopedObservation<extensions::ExtensionRegistry, extensions::ExtensionRegistryObserver> registry_{this};
  std::vector<std::string> tokens_;
  std::optional<std::vector<Rule>> waiting_;
  std::vector<int> ids_;
  bool busy_ = false;
  base::WeakPtrFactory<Headers> weak_factory_{this};
};

void SetHeaders(const std::string& token, const std::string& folder, const std::string& text, Profile* profile) {
  const auto refuse = [&](const std::string& why) { Tell(token, "headers", base::DictValue().Set("on", false).Set("text", why)); };
  if (!profile) {
    refuse("The profile isn't there.");
    return;
  }
  const std::optional<base::ListValue> list = base::JSONReader::ReadList(text, base::JSON_PARSE_RFC);
  if (!list) {
    refuse("The rules can't be read.");
    return;
  }
  std::vector<Rule> rules;
  for (const base::Value& value : *list) {
    base::expected<Rule, std::u16string> rule = Rule::FromValue(value);
    if (!rule.has_value()) {
      refuse(base::UTF16ToUTF8(rule.error()));
      return;
    }
    rules.push_back(std::move(*rule));
  }
  std::unique_ptr<Headers>& headers = AllHeaders()[folder];
  if (!headers) {
    if (rules.empty()) {
      Tell(token, "headers", base::DictValue().Set("on", true));
      return;
    }
    headers = std::make_unique<Headers>(profile);
  }
  headers->Take(token, std::move(rules));
}

// MARK: Pictures

// MCPPictureOrder. Off the main thread.
std::string Draw(const std::string& text) {
  const size_t end = text.find('\n');
  const std::optional<base::DictValue> order = base::JSONReader::ReadDict(text.substr(0, end), base::JSON_PARSE_RFC);
  const std::optional<std::vector<uint8_t>> bytes = end == std::string::npos ? std::nullopt : base::Base64Decode(std::string_view(text).substr(end + 1));
  if (!order || !bytes) {
    return "";
  }
  SkBitmap picture = gfx::PNGCodec::Decode(*bytes);
  if (picture.isNull()) {
    picture = gfx::JPEGCodec::Decode(*bytes);
  }
  if (picture.drawsNothing()) {
    return "";
  }
  if (const base::ListValue* crop = order->FindList("crop"); crop && crop->size() == 4) {
    const auto at = [&](size_t i, int side) { return static_cast<int>((*crop)[i].GetIfDouble().value_or(0) * side + 0.5); };
    const SkIRect part = SkIRect::MakeXYWH(at(0, picture.width()), at(1, picture.height()), std::max(1, at(2, picture.width())), std::max(1, at(3, picture.height())));
    SkBitmap kept;
    if (!picture.extractSubset(&kept, part)) {
      return "";
    }
    picture = kept;
  }
  const int width = order->FindInt("width").value_or(picture.width()), height = order->FindInt("height").value_or(picture.height());
  if (width < 1 || height < 1 || width > 32768 || height > 32768) {
    return "";
  }
  if (width != picture.width() || height != picture.height()) {
    picture = skia::ImageOperations::Resize(picture, skia::ImageOperations::RESIZE_GOOD, width, height);
  }
  const std::optional<std::vector<uint8_t>> made = order->FindBool("png").value_or(false)
                                                       ? gfx::PNGCodec::EncodeBGRASkBitmap(picture, /*discard_transparency=*/true)
                                                       : gfx::JPEGCodec::Encode(picture, order->FindInt("quality").value_or(75));
  return made ? base::Base64Encode(*made) : "";
}

}  // namespace

void StartAgents(AgentWindows windows) {
  Windows() = std::move(windows);
  // MCPAgentLaunch.environmentKey: yor-mcp opened this browser. Not one it starts again itself, as an update does.
  const std::unique_ptr<base::Environment> environment = base::Environment::Create();
  g_away = environment->GetVar("CRA_LAUNCHED_BY_AGENT").value_or("") == "1";
  environment->UnSetVar("CRA_LAUNCHED_BY_AGENT");
}

bool WindowsStartAway() {
  return g_away;
}

bool MenuComesUp(content::WebContents* contents) {
  return !contents || !NoMenus::FromWebContents(contents);
}

std::unique_ptr<content::WebContents> TakeAgentPage(const std::string& id, Profile* profile) {
  const auto found = Pages().find(id);
  if (found == Pages().end() || found->second->contents()->GetBrowserContext() != profile) {
    return nullptr;
  }
  std::unique_ptr<content::WebContents> contents = found->second->Give();
  Pages().erase(found);
  return contents;
}

bool RunAgents(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  if (verb != "agent" && verb != "agentPicture") {
    return false;
  }
  const std::string* id = run.FindString("id");
  const std::string* found = run.FindString("text");
  const std::string text = found ? *found : "";
  if (!id) {
    return true;
  }
  if (verb == "agentPicture") {
    base::ThreadPool::PostTaskAndReplyWithResult(FROM_HERE, {base::TaskPriority::USER_VISIBLE}, base::BindOnce(&Draw, text),
                                                 base::BindOnce([](const std::string& id, std::string picture) {
                                                   base::DictValue told;
                                                   if (!picture.empty()) {
                                                     told.Set("text", std::move(picture));
                                                   }
                                                   Tell(id, "picture", std::move(told));
                                                 }, *id));
    return true;
  }
  const std::string* title = run.FindString("title");
  const std::string what = title ? *title : "";
  const std::string* folder = run.FindString("profile");
  if (what == "open") {
    const GURL url(text);
    const std::string clean = folder && folder->starts_with(kClean) ? *folder : "";
    if (!url.SchemeIsHTTPOrHTTPS() && !url.IsAboutBlank()) {
      Later(base::BindOnce([](const std::string& id) { Tell(id, "gone"); }, *id));
      return true;
    }
    Coming()[*id];
    const std::string base = clean.empty() ? "" : std::string(kCleanBase);
    // Loaded if it isn't yet.
    WithProfile(clean.empty() ? folder : &base, base::BindOnce(&Open, *id, url, clean));
    return true;
  }
  if (what == "headers") {
    WithProfile(folder, base::BindOnce(&SetHeaders, *id, folder ? *folder : "Default", text));
    return true;
  }
  if (what == "endClean") {
    EndClean(text);
    return true;
  }
  if (what == "seen") {
    g_away = false;
    return true;
  }
  if (what == "reveal") {
    platform_util::ShowItemInFolder(EngineProfile(), PathFromShell(text));
    return true;
  }
  if (const auto coming = Coming().find(*id); coming != Coming().end()) {
    if (what == "close") {
      Coming().erase(coming);
    } else {
      coming->second.push_back(run.Clone());
    }
    return true;
  }
  if (what == "leave") {
    Talks().erase(*id);
    return true;
  }
  const auto own = Pages().find(*id);
  AgentPage* page = own == Pages().end() ? nullptr : own->second.get();
  if (what == "close") {
    if (page) {
      Talks().erase(*id);
      // It may be the one telling.
      Later(base::BindOnce([](const std::string& id) { Pages().erase(id); }, *id));
    }
    return true;
  }
  if (what == "back") {
    if (std::unique_ptr<content::WebContents> contents = !page && Windows().give ? Windows().give.Run(*id) : nullptr) {
      Pages()[*id] = std::make_unique<AgentPage>(*id, std::move(contents));
    }
    return true;
  }
  content::WebContents* contents = page ? page->contents() : Windows().page ? Windows().page.Run(*id) : nullptr;
  if (what == "tab") {
    base::DictValue told;
    if (contents) {
      told.Set("n", sessions::SessionTabHelper::IdForTab(contents).id());
    }
    Tell(*id, "tab", std::move(told));
    return true;
  }
  if (!contents) {
    return true;
  }
  const bool on = run.FindInt("n").value_or(0) == 1;
  if (what == "send") {
    TalkTo(*id, contents).Send(text);
  } else if (what == "events") {
    TalkTo(*id, contents).set_events(on);
  } else if (what == "menus") {
    if (on) {
      contents->RemoveUserData(NoMenus::UserDataKey());
    } else {
      NoMenus::CreateForWebContents(contents);
    }
  } else if (what == "load") {
    contents->GetController().LoadURLWithParams(content::NavigationController::LoadURLParams(GURL(text)));
  } else if (what == "reload") {
    contents->GetController().Reload(content::ReloadType::NORMAL, /*check_for_repost=*/false);
  } else if (what == "user") {
    contents->SetAudioMuted(false);
  } else if (what == "cancelDownload" && page) {
    page->CancelDownload();
  } else if (what == "download" && page) {
    const std::optional<base::DictValue> wanted = base::JSONReader::ReadDict(text, base::JSON_PARSE_RFC);
    const std::string* url = wanted ? wanted->FindString("url") : nullptr;
    const std::string* path = wanted ? wanted->FindString("path") : nullptr;
    if (url && path && GURL(*url).is_valid()) {
      page->Download(GURL(*url), PathFromShell(*path));
    } else {
      Tell(*id, "download", base::DictValue().Set("state", "interrupted"));
    }
  }
  return true;
}

}  // namespace cra_desktop
