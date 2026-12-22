#include "cra_desktop/blocking.h"

#include <memory>
#include <numeric>
#include <optional>
#include <set>
#include <string>
#include <utility>
#include <vector>

#include "base/files/file_path.h"
#include "base/files/file_util.h"
#include "base/functional/bind.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/string_split.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "base/task/thread_pool.h"
#include "base/time/time.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/extensions/component_loader.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "chrome/common/pref_names.h"
#include "components/js_injection/browser/js_communication_host.h"
#include "components/js_injection/common/enum.mojom.h"
#include "components/prefs/pref_service.h"
#include "content/public/browser/global_routing_id.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/navigation_throttle.h"
#include "content/public/browser/navigation_throttle_registry.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_user_data.h"
#include "content/public/common/isolated_world_ids.h"
#include "cra_desktop/content_blocker.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/api/declarative_net_request/rules_monitor_service.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/extension_registry_observer.h"
#include "extensions/common/api/declarative_net_request.h"
#include "extensions/common/extension.h"
#include "url/gurl.h"
#include "url/origin.h"

namespace cra_desktop {
namespace {

using extensions::api::declarative_net_request::Rule;

// A part of Chrome, so in no list of extensions, and in incognito too. Its rules are all there is to it; the key gives
// it the id of the Mac's helper (resources/blocklist/chromium).
constexpr char kFilterId[] = "nddccjlgchhhajchaphmkffkclfmcemb";
constexpr char kManifest[] = R"({
  "manifest_version": 3,
  "name": "Cra network filters",
  "version": "1.2",
  "key": "MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAuCa0v+zNMw+fT8ArJ4vYkSzdzBNzcRcGZN0LONjLCSZ1BC3OJ9Q1qsjZ8/D4DlaPgE7lYbdSyFWtGA3FeRIvxBIx3GrpG+t+rLr26JdhRyg6X3HM60k39jv4VHs0FJm8t4wuoT9PO7xBNZtchbf/XEJG+v4+U8Fxd+t4wymAIICXUA3Gqv5/7FjVrQj+Erz3E0zTUn9+8AFuhJkPwXPLMSzHOnp7uOZd7abu1kLSfewRWG4Fgm8wSkL6LPMByuHwcFGcFKJfcz0g7QUjbPXYNJUQBPciIr3LEl7MSr9D9HyO+CT8ztXtSMNJ5cUdopBLiE/tQiE/ZN7L/rthOo33wwIDAQAB",
  "permissions": ["declarativeNetRequest"],
  "host_permissions": ["http://*/*", "https://*/*"]
})";
// DesktopNetworkRules.dynamicRuleLimit: their ids go from 1 to it.
constexpr int kMostRules = 30000;

std::vector<int> Ids(int count) {
  std::vector<int> ids(count);
  std::iota(ids.begin(), ids.end(), 1);
  return ids;
}

struct Snapshot {
  std::vector<Rule> rules;
  std::vector<Rule> exceptions;
};

std::optional<std::vector<Rule>> ReadRules(const base::ListValue* list) {
  if (!list) {
    return std::nullopt;
  }
  std::vector<Rule> rules;
  rules.reserve(list->size());
  for (const base::Value& value : *list) {
    base::expected<Rule, std::u16string> rule = Rule::FromValue(value);
    if (!rule.has_value()) {
      LOG(ERROR) << "Cra: a network rule can't be read: " << rule.error();
      return std::nullopt;
    }
    rules.push_back(std::move(*rule));
  }
  return rules;
}

std::unique_ptr<Snapshot> ReadSnapshot(const base::FilePath& file) {
  std::string text;
  if (!base::ReadFileToString(file, &text)) {
    return nullptr;
  }
  const std::optional<base::DictValue> found = base::JSONReader::ReadDict(text, base::JSON_PARSE_RFC);
  std::optional<std::vector<Rule>> rules = found ? ReadRules(found->FindList("rules")) : std::nullopt;
  std::optional<std::vector<Rule>> exceptions = found ? ReadRules(found->FindList("siteExceptions")) : std::nullopt;
  if (!rules || !exceptions) {
    return nullptr;
  }
  return std::make_unique<Snapshot>(std::move(*rules), std::move(*exceptions));
}

// What the shell has given of the lists so far.
ListsIn& TheStart() {
  static ListsIn in;
  return in;
}

// The network rules, as those of an extension of Chrome's own.
class Rules : public extensions::ExtensionRegistryObserver {
 public:
  // `answers`: tells the shell once the rules are in, as one profile does for all.
  Rules(Profile* profile, bool answers) : profile_(profile), answers_(answers) {
    registry_.Observe(extensions::ExtensionRegistry::Get(profile));
    extensions::ComponentLoader::Get(profile)->Add(kManifest, CraFolder().AppendASCII("blocklist"));
  }

  Profile* profile() { return profile_; }

  // Runs `then` once the lists are in for this profile, or have been waited for long enough. False: they are, and it is dropped.
  bool Waits(base::OnceClosure then) {
    const int left = WaitForLists({TheStart().on, TheStart().domains, in_}, static_cast<int>((base::TimeTicks::Now() - opened_).InMilliseconds()));
    if (!left) {
      return false;
    }
    held_.push_back(std::move(then));
    base::SequencedTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(&Rules::Release, base::Unretained(this)), base::Milliseconds(left));
    return true;
  }
  void Release() {
    if (!WaitForLists({TheStart().on, TheStart().domains, in_}, static_cast<int>((base::TimeTicks::Now() - opened_).InMilliseconds()))) {
      for (base::OnceClosure& each : std::exchange(held_, {})) {
        std::move(each).Run();
      }
    }
  }

  void Take(const std::string& revision, const base::FilePath& file) {
    reader_->PostTaskAndReplyWithResult(FROM_HERE, base::BindOnce(&ReadSnapshot, file),
                                        base::BindOnce(&Rules::Read, base::Unretained(this), revision));
  }

  // extensions::ExtensionRegistryObserver:
  void OnExtensionReady(content::BrowserContext* context, const extensions::Extension* extension) override {
    if (extension->id() == kFilterId) {
      Give();
    }
  }
  void OnShutdown(extensions::ExtensionRegistry* registry) override {
    registry_.Reset();
    profile_ = nullptr;
  }

 private:
  void Read(const std::string& revision, std::unique_ptr<Snapshot> snapshot) {
    if (!snapshot) {
      Answer(revision, "the rules' file can't be read");
      return;
    }
    revision_ = revision;
    waiting_ = std::move(snapshot);
    Give();
  }

  void Give() {
    const extensions::Extension* extension =
        profile_ ? extensions::ExtensionRegistry::Get(profile_)->enabled_extensions().GetByID(kFilterId) : nullptr;
    auto* service = profile_ ? extensions::declarative_net_request::RulesMonitorService::Get(profile_) : nullptr;
    if (!waiting_ || !extension || !service) {
      return;
    }
    const int before = std::exchange(exceptions_, static_cast<int>(waiting_->exceptions.size()));
    if (before || exceptions_) {
      service->UpdateSessionRules(*extension, Ids(before), std::move(waiting_->exceptions), base::BindOnce([](std::optional<std::string> error) {
        LOG_IF(ERROR, error.has_value()) << "Cra: the sites' exceptions aren't in: " << *error;
      }));
    }
    service->UpdateDynamicRules(*extension, Ids(kMostRules), std::move(waiting_->rules),
                                base::BindOnce(&Rules::Answer, base::Unretained(this), revision_));
    waiting_.reset();
  }

  void Answer(const std::string& revision, std::optional<std::string> error) {
    in_ = true;
    Release();
    if (error) {
      LOG(ERROR) << "Cra: the network rules aren't in: " << *error;
    }
    if (!answers_) {
      return;
    }
    ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "rulesTaken").Set("id", revision).Set("on", !error)).value_or(""));
  }

  raw_ptr<Profile> profile_;
  const bool answers_;
  base::ScopedObservation<extensions::ExtensionRegistry, extensions::ExtensionRegistryObserver> registry_{this};
  scoped_refptr<base::SequencedTaskRunner> reader_ =
      base::ThreadPool::CreateSequencedTaskRunner({base::MayBlock(), base::TaskPriority::USER_VISIBLE});
  // Read, and not given yet.
  std::unique_ptr<Snapshot> waiting_;
  std::string revision_;
  int exceptions_ = 0;
  // Some rules are in, or were refused; and the pages that wait for them.
  bool in_ = false;
  const base::TimeTicks opened_ = base::TimeTicks::Now();
  std::vector<base::OnceClosure> held_;
};

// One for each profile, the engine's first; never destroyed.
std::vector<Rules*>& AllRules() {
  static base::NoDestructor<std::vector<Rules*>> rules;
  return *rules;
}

void ReleasePages() {
  for (Rules* rules : AllRules()) {
    rules->Release();
  }
}

// A page's own answer is held, never the page's request.
class ListsThrottle : public content::NavigationThrottle {
 public:
  explicit ListsThrottle(content::NavigationThrottleRegistry& registry) : content::NavigationThrottle(registry) {}

  ThrottleCheckResult WillProcessResponse() override {
    content::NavigationHandle* handle = navigation_handle();
    if (!handle->IsInPrimaryMainFrame() || !handle->GetURL().SchemeIsHTTPOrHTTPS()) {
      return PROCEED;
    }
    const auto found = std::ranges::find_if(AllRules(), [&](Rules* rules) { return rules->profile() == handle->GetWebContents()->GetBrowserContext(); });
    return found != AllRules().end() && (*found)->Waits(base::BindOnce(&ListsThrottle::Goes, weak_factory_.GetWeakPtr())) ? DEFER : PROCEED;
  }
  const char* GetNameForLogging() override { return "CraListsThrottle"; }

 private:
  void Goes() { Resume(); }

  base::WeakPtrFactory<ListsThrottle> weak_factory_{this};
};

// patches/cra-prefs.patch has it, and patches/fingerprinting-protection.patch follows it.
constexpr char kFingerprinting[] = "cra.fingerprinting_protection";

// What a profile that opens later starts from.
struct Latest {
  std::string revision;
  base::FilePath file;
  std::optional<bool> https_only;
  std::optional<bool> fingerprinting;
};
Latest& TheLatest() {
  static base::NoDestructor<Latest> latest;
  return *latest;
}

// Before each document's own scripts: the lists' in the page's world, and one the page can't see.
struct Scripts {
  std::u16string page;
  std::u16string quiet;
};
Scripts& TheScripts() {
  static base::NoDestructor<Scripts> scripts;
  return *scripts;
}

class PageScripts;
std::set<PageScripts*>& ScriptedPages() {
  static base::NoDestructor<std::set<PageScripts*>> pages;
  return *pages;
}

// Of the page and not of its window: it may go to another.
class PageScripts : public content::WebContentsUserData<PageScripts> {
 public:
  ~PageScripts() override { ScriptedPages().erase(this); }

  void Follow() {
    Follow(page_, TheScripts().page, content::ISOLATED_WORLD_ID_GLOBAL);
    Follow(quiet_, TheScripts().quiet, ISOLATED_WORLD_ID_CHROME_INTERNAL);
  }

 private:
  friend class content::WebContentsUserData<PageScripts>;
  explicit PageScripts(content::WebContents* contents) : content::WebContentsUserData<PageScripts>(*contents), host_(contents) {
    ScriptedPages().insert(this);
    Follow();
  }

  struct Added {
    std::u16string script;
    std::optional<int> id;
  };
  void Follow(Added& added, const std::u16string& script, int world) {
    if (added.script == script) {
      return;
    }
    if (added.id) {
      host_.RemovePersistentJavaScript(*added.id);
    }
    added = {script, std::nullopt};
    if (!script.empty()) {
      added.id = host_.AddPersistentJavaScript(script, js_injection::mojom::DocumentInjectionTime::kDocumentStart, {"*"}, world).script_id;
    }
  }

  js_injection::JsCommunicationHost host_;
  Added page_;
  Added quiet_;
  WEB_CONTENTS_USER_DATA_KEY_DECL();
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(PageScripts);

}  // namespace

void StartBlocking(Profile* profile) {
  if (std::ranges::any_of(AllRules(), [&](Rules* rules) { return rules->profile() == profile; })) {
    return;
  }
  auto* rules = new Rules(profile, /*answers=*/AllRules().empty());
  AllRules().push_back(rules);
  if (!TheLatest().revision.empty()) {
    rules->Take(TheLatest().revision, TheLatest().file);
  }
  if (TheLatest().fingerprinting) {
    profile->GetPrefs()->SetBoolean(kFingerprinting, *TheLatest().fingerprinting);
  }
  if (TheLatest().https_only) {
    profile->GetPrefs()->SetBoolean(prefs::kHttpsOnlyModeEnabled, *TheLatest().https_only);
  }
}

bool RunBlocking(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  const std::string* found = run.FindString("text");
  const std::string text = found ? *found : "";
  const bool on = run.FindInt("n").value_or(0) != 0;
  if (*verb == "blocking") {
    cra_blocker::Enabled().store(on);
    TheStart().on = on;
    ReleasePages();
  } else if (*verb == "blockedDomains") {
    cra_blocker::Publish(cra_blocker::ParseList(text));
    TheStart().domains = true;
    ReleasePages();
  } else if (*verb == "pausedHosts") {
    // Exact hosts, not a list's lines.
    std::vector<std::string> hosts = base::SplitString(text, "\n", base::KEEP_WHITESPACE, base::SPLIT_WANT_NONEMPTY);
    cra_blocker::SetPausedHosts(cra_blocker::DomainSet(hosts.begin(), hosts.end()));
  } else if (*verb == "pageScript" || *verb == "quietScript") {
    (*verb == "pageScript" ? TheScripts().page : TheScripts().quiet) = base::UTF8ToUTF16(text);
    for (PageScripts* page : ScriptedPages()) {
      page->Follow();
    }
  } else if (*verb == "networkRules") {
    const std::string* revision = run.FindString("id");
    if (revision) {
      TheLatest().revision = *revision;
      TheLatest().file = PathFromShell(text);
      for (Rules* rules : AllRules()) {
        rules->Take(*revision, TheLatest().file);
      }
    }
  } else if (*verb == "fingerprinting") {
    TheLatest().fingerprinting = on;
    for (Rules* rules : AllRules()) {
      if (rules->profile()) {
        rules->profile()->GetPrefs()->SetBoolean(kFingerprinting, on);
      }
    }
  } else if (*verb == "httpsOnly") {
    TheLatest().https_only = on;
    for (Rules* rules : AllRules()) {
      if (rules->profile()) {
        rules->profile()->GetPrefs()->SetBoolean(prefs::kHttpsOnlyModeEnabled, on);
      }
    }
  } else {
    return false;
  }
  return true;
}

Profile* EngineProfile() {
  return AllRules().empty() ? nullptr : AllRules().front()->profile();
}

void WithProfile(const std::string* folder, base::OnceCallback<void(Profile*)> then) {
  if (!folder || *folder == "Default") {
    std::move(then).Run(EngineProfile());
    return;
  }
  if (!IsProfileFolder(*folder)) {
    std::move(then).Run(nullptr);
    return;
  }
  ProfileManager* profiles = g_browser_process->profile_manager();
  const base::FilePath path = profiles->user_data_dir().AppendASCII(*folder);
  if (Profile* open = profiles->GetProfileByPath(path)) {
    std::move(then).Run(open);
    return;
  }
  profiles->CreateProfileAsync(path, std::move(then));
}

void AddListsThrottle(content::NavigationThrottleRegistry& registry) {
  registry.AddThrottle(std::make_unique<ListsThrottle>(registry));
}

void AddPageScripts(content::WebContents* contents) {
  PageScripts::CreateForWebContents(contents);
}

bool BlocksRequest(const GURL& url, const content::GlobalRenderFrameHostId& frame, const url::Origin* top_frame) {
  if (!cra_blocker::Enabled().load(std::memory_order_relaxed)) {
    return false;
  }
  std::string page;
  if (content::RenderFrameHost* host = content::RenderFrameHost::FromID(frame)) {
    page = cra_blocker::WebHost(host->GetOutermostMainFrame()->GetLastCommittedURL().spec());
  } else if (top_frame && !top_frame->opaque()) {
    page = cra_blocker::WebHost(top_frame->GetURL().spec());
  }
  return !page.empty() && cra_blocker::ShouldBlock(cra_blocker::WebHost(url.spec()), page);
}

bool RulesLet(const std::string& extension, const content::GlobalRenderFrameHostId& frame, const url::Origin* initiator) {
  if (extension != kFilterId) {
    return false;
  }
  content::RenderFrameHost* host = content::RenderFrameHost::FromID(frame);
  if (!host) {
    return false;
  }
  content::RenderFrameHost* main = host->GetOutermostMainFrame();
  // The page itself says whose it is: its frame may still have the address before, or none.
  std::string page = host == main && initiator ? cra_blocker::WebHost(initiator->GetTupleOrPrecursorTupleIfOpaque().Serialize()) : "";
  if (page.empty()) {
    page = cra_blocker::WebHost(main->GetLastCommittedURL().spec());
  }
  return !page.empty() && cra_blocker::IsPaused(page);
}

}  // namespace cra_desktop
