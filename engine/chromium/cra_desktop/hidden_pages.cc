#include "cra_desktop/hidden_pages.h"

#include <map>
#include <memory>
#include <optional>
#include <set>
#include <string>
#include <string_view>
#include <utility>

#include "base/containers/span.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/functional/callback.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/memory/scoped_refptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/string_view_util.h"
#include "base/task/sequenced_task_runner.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/devtools_agent_host_client.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_delegate.h"
#include "content/public/browser/web_contents_observer.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/shell_library.h"
#include "ui/base/idle/idle.h"
#include "ui/gfx/geometry/rect.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

void Tell(base::DictValue told) {
  told.Set("do", "hiddenPage");
  ShellLibrary::Get().Send("", base::WriteJson(told).value_or("{}"));
}

class HiddenPage;
// By the shell's id. On the main thread.
std::map<std::string, std::unique_ptr<HiddenPage>>& Pages() {
  static base::NoDestructor<std::map<std::string, std::unique_ptr<HiddenPage>>> pages;
  return *pages;
}
// Those whose profile is still loading.
std::set<std::string>& Coming() {
  static base::NoDestructor<std::set<std::string>> coming;
  return *coming;
}

class HiddenPage : public content::WebContentsDelegate,
                   public content::WebContentsObserver,
                   public content::DevToolsAgentHostClient,
                   public ProfileObserver {
 public:
  HiddenPage(std::string id, Profile* profile) : id_(std::move(id)) {
    watched_.Observe(profile);
    content::WebContents::CreateParams params(profile);
    params.initially_hidden = true;
    contents_ = content::WebContents::Create(params);
    contents_->Resize(gfx::Rect(0, 0, 800, 600));
    contents_->SetDelegate(this);
    contents_->SetAudioMuted(true);
    Observe(contents_.get());
    host_ = content::DevToolsAgentHost::GetOrCreateFor(contents_.get());
    attached_ = host_->AttachClient(this);
  }
  ~HiddenPage() override {
    Observe(nullptr);
    if (attached_) {
      host_->DetachClient(this);
    }
    contents_->SetDelegate(nullptr);
  }

  void Load(const GURL& url, bool watches) {
    if (watches) {
      Send(R"({"id":0,"method":"Network.enable"})");
    }
    contents_->GetController().LoadURLWithParams(content::NavigationController::LoadURLParams(url));
  }

  void Send(const std::string& message) {
    if (attached_) {
      host_->DispatchProtocolMessage(this, base::as_byte_span(message));
    }
  }

  // content::DevToolsAgentHostClient:
  void DispatchProtocolMessage(content::DevToolsAgentHost* host, base::span<const uint8_t> message) override {
    const std::string_view text = base::as_string_view(message);
    const std::optional<base::DictValue> said = base::JSONReader::ReadDict(text, base::JSON_PARSE_RFC);
    if (!said) {
      return;
    }
    const std::string* method = said->FindString("method");
    if (method ? *method == "Network.requestWillBeSent" || *method == "Network.requestWillBeSentExtraInfo" : said->FindInt("id").value_or(0) > 0) {
      Say("said", text);
    }
  }
  void AgentHostClosed(content::DevToolsAgentHost* host) override {
    attached_ = false;
    Say("gone");
  }

  // content::WebContentsObserver:
  void DidFinishNavigation(content::NavigationHandle* navigation) override {
    if (navigation->IsInPrimaryMainFrame() && navigation->HasCommitted() && !navigation->IsSameDocument()) {
      Say("committed", navigation->GetURL().spec());
    }
  }
  void DidStopLoading() override { Say("loaded"); }
  void PrimaryMainFrameRenderProcessGone(base::TerminationStatus status) override { Say("gone"); }

  // content::WebContentsDelegate: it opens and saves nothing.
  bool IsWebContentsCreationOverridden(content::RenderFrameHost* opener, content::SiteInstance* source, content::mojom::WindowContainerType type, const GURL& opener_url,
                                       const std::string& frame_name, const GURL& target_url) override {
    return true;
  }
  void CanDownload(const GURL& url, const std::string& method, base::OnceCallback<void(bool)> callback) override { std::move(callback).Run(false); }

  // ProfileObserver:
  void OnProfileWillBeDestroyed(Profile* profile) override {
    // Its page doesn't outlive it.
    const std::string id = id_;
    Pages().erase(id);
  }

 private:
  void Say(std::string_view what, std::string_view text = "") {
    Tell(base::DictValue().Set("id", id_).Set("title", what).Set("text", text));
  }

  const std::string id_;
  std::unique_ptr<content::WebContents> contents_;
  scoped_refptr<content::DevToolsAgentHost> host_;
  bool attached_ = false;
  base::ScopedObservation<Profile, ProfileObserver> watched_{this};
};

void Open(const std::string& id, const GURL& url, bool watches, Profile* profile) {
  // Closed before its profile was there.
  if (!Coming().erase(id)) {
    return;
  }
  if (!profile) {
    Tell(base::DictValue().Set("id", id).Set("title", "gone"));
    return;
  }
  auto page = std::make_unique<HiddenPage>(id, profile);
  HiddenPage* opened = page.get();
  Pages().insert_or_assign(id, std::move(page));
  opened->Load(url, watches);
}

}  // namespace

bool RunHiddenPage(const base::DictValue& run) {
  if (*run.FindString("do") != "hiddenPage") {
    return false;
  }
  const std::string* what = run.FindString("title");
  if (!what) {
    return true;
  }
  if (*what == "idle") {
    Tell(base::DictValue().Set("title", "idle").Set("n", ui::CalculateIdleTime()));
    return true;
  }
  const std::string* id = run.FindString("id");
  const std::string* text = run.FindString("text");
  if (!id) {
    return true;
  }
  const auto page = Pages().find(*id);
  if (*what == "close") {
    Coming().erase(*id);
    if (page != Pages().end()) {
      // It may be the one telling.
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce([](const std::string& id) { Pages().erase(id); }, *id));
    }
  } else if (*what == "send" && text) {
    if (page != Pages().end()) {
      page->second->Send(*text);
    }
  } else if (*what == "open" && text) {
    const GURL url(*text);
    const std::string* folder = run.FindString("profile");
    const bool watches = run.FindInt("n") == 1;
    if (!url.SchemeIsHTTPOrHTTPS() || (folder && !IsProfileFolder(*folder))) {
      Tell(base::DictValue().Set("id", *id).Set("title", "gone"));
      return true;
    }
    Coming().insert(*id);
    if (!folder || *folder == "Default") {
      Open(*id, url, watches, EngineProfile());
      return true;
    }
    // Loaded if it isn't yet.
    ProfileManager* profiles = g_browser_process->profile_manager();
    const base::FilePath path = profiles->user_data_dir().AppendASCII(*folder);
    if (Profile* open = profiles->GetProfileByPath(path)) {
      Open(*id, url, watches, open);
      return true;
    }
    profiles->CreateProfileAsync(path, base::BindOnce([](const std::string& id, const GURL& url, bool watches, Profile* profile) { Open(id, url, watches, profile); }, *id, url, watches));
  }
  return true;
}

}  // namespace cra_desktop
