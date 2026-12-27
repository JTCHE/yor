#include "cra_desktop/easel_live.h"

#include <map>
#include <memory>
#include <optional>
#include <set>
#include <string>
#include <string_view>
#include <utility>

#include "base/base64.h"
#include "base/containers/span.h"
#include "base/files/file_path.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/string_split.h"
#include "base/task/sequenced_task_runner.h"
#include "base/time/time.h"
#include "base/timer/timer.h"
#include "chrome/browser/browser_process.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/profiles/profile_manager.h"
#include "chrome/browser/profiles/profile_observer.h"
#include "content/public/browser/devtools_agent_host.h"
#include "content/public/browser/devtools_agent_host_client.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_entry.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_delegate.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/decisions.h"
#include "cra_desktop/shell_library.h"
#include "ui/aura/client/window_parenting_client.h"
#include "ui/aura/window.h"
#include "ui/display/types/display_constants.h"
#include "ui/gfx/geometry/rect.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

// EaselLivePage.interval, its first tries and giveUp.
constexpr base::TimeDelta kInterval = base::Seconds(1), kFirst = base::Milliseconds(250), kGiveUp = base::Seconds(30);

base::RepeatingCallback<aura::Window*()>& Seen() {
  static base::NoDestructor<base::RepeatingCallback<aura::Window*()>> seen;
  return *seen;
}

void Tell(const std::string& id, const std::string& what, const std::string& url = "") {
  base::DictValue told;
  told.Set("do", "easelLive");
  told.Set("id", id);
  told.Set("title", what);
  if (!url.empty()) {
    told.Set("url", url);
  }
  ShellLibrary::Get().Send("", base::WriteJson(told).value_or("{}"));
}

struct Order {
  GURL url;
  double left = 0, top = 0;  // how far the page is scrolled
  int width = 0, height = 0;
  base::DictValue clip;  // the captured part, in the page
  double x = 0, y = 0;   // and in the viewport
};

std::optional<Order> Read(const std::string& text) {
  const std::optional<base::DictValue> told = base::JSONReader::ReadDict(text, base::JSON_PARSE_RFC);
  const std::string* url = told ? told->FindString("url") : nullptr;
  const base::DictValue* viewport = told ? told->FindDict("viewport") : nullptr;
  const base::DictValue* area = told ? told->FindDict("area") : nullptr;
  if (!url || !viewport || !area) {
    return std::nullopt;
  }
  const auto number = [](const base::DictValue* from, std::string_view name) { return from->FindDouble(name).value_or(0); };
  const double width = number(viewport, "width"), height = number(viewport, "height"), wide = number(area, "width"), high = number(area, "height");
  Order order{.url = GURL(*url), .left = number(viewport, "x"), .top = number(viewport, "y"), .x = number(area, "x"), .y = number(area, "y")};
  // An easel comes from anywhere: a shared one's sizes too.
  const auto fits = [](double side) { return side >= 1 && side <= 10000; };
  if (!order.url.SchemeIsHTTPOrHTTPS() || !fits(width) || !fits(height) || !fits(wide) || !fits(high)) {
    return std::nullopt;
  }
  order.width = static_cast<int>(width);
  order.height = static_cast<int>(height);
  order.clip = base::DictValue().Set("x", order.left + order.x).Set("y", order.top + order.y).Set("width", wide).Set("height", high).Set("scale", 1);
  return order;
}

// The items scrolled out of view, which wait.
std::set<std::string>& Unseen() {
  static base::NoDestructor<std::set<std::string>> unseen;
  return *unseen;
}

// By the item's id, below.
void Forget(const std::string& id);

// Its delegate gives it none of what a tab has: no window of its own, no dialog, no download.
class LivePage : public content::WebContentsDelegate, public content::DevToolsAgentHostClient, public ProfileObserver {
 public:
  LivePage(std::string id, Order order, Profile* profile) : id_(std::move(id)), order_(std::move(order)) {
    profile_.Observe(profile);
    content::WebContents::CreateParams params(profile);
    params.initially_hidden = true;
    if (aura::Window* window = Seen() ? Seen().Run() : nullptr) {
      params.context = window;
    }
    contents_ = content::WebContents::Create(params);
    contents_->SetDelegate(this);
    contents_->SetAudioMuted(true);
    contents_->Resize(gfx::Rect(0, 0, order_.width, order_.height));
    // As the Mac's agent page: a hidden page's timers go once a second.
    awake_ = contents_->IncrementCapturerCount(gfx::Size(order_.width, order_.height), /*stay_hidden=*/false, /*stay_awake=*/false, /*is_activity=*/false);
    contents_->GetController().LoadURLWithParams(content::NavigationController::LoadURLParams(order_.url));
    timer_.Start(FROM_HERE, kFirst, base::BindRepeating(&LivePage::Tick, base::Unretained(this)));
  }

  ~LivePage() override {
    if (host_) {
      std::exchange(host_, nullptr)->DetachClient(this);
    }
    contents_->SetDelegate(nullptr);
  }

  scoped_refptr<base::RefCountedMemory> picture() const { return picture_; }

  void Click(double x, double y) {
    if (!prepared_) {
      return;
    }
    x += order_.x;
    y += order_.y;
    const std::string at = base::NumberToString(x) + "," + base::NumberToString(y);
    Ask("Runtime.evaluate",
        base::DictValue()
            .Set("expression", "(() => { const a = document.elementFromPoint(" + at + ")?.closest('a[href]'); return a ? a.href : ''; })()")
            .Set("returnByValue", true),
        base::BindOnce(&LivePage::Clicked, base::Unretained(this), x, y));
  }

  // content::WebContentsDelegate:
  void CanDownload(const GURL& url, const std::string& request_method, base::OnceCallback<void(bool)> callback) override { std::move(callback).Run(false); }

  // content::DevToolsAgentHostClient:
  void DispatchProtocolMessage(content::DevToolsAgentHost* host, base::span<const uint8_t> message) override {
    std::optional<base::DictValue> answer = base::JSONReader::ReadDict(base::as_string_view(message), base::JSON_PARSE_RFC);
    const std::optional<int> id = answer ? answer->FindInt("id") : std::nullopt;
    const auto asked = id ? asked_.find(*id) : asked_.end();
    if (asked == asked_.end()) {
      return;
    }
    Then then = std::move(asked->second);
    asked_.erase(asked);
    if (then) {
      base::DictValue* result = answer->FindDict("result");
      std::move(then).Run(result ? std::move(*result) : base::DictValue());
    }
  }
  void AgentHostClosed(content::DevToolsAgentHost* host) override {
    host_ = nullptr;
    FailSoon();
  }
  std::string GetTypeForMetrics() override { return "Other"; }

  // ProfileObserver: a page can't outlive its profile.
  void OnProfileWillBeDestroyed(Profile* profile) override {
    const std::string id = id_;
    Forget(id);
  }

 private:
  using Then = base::OnceCallback<void(base::DictValue)>;

  // Answers come to this object while it is attached, so it is there for them.
  void Ask(const std::string& method, base::DictValue params, Then then = Then()) {
    if (!host_) {
      return;
    }
    asked_[++last_] = std::move(then);
    const std::string message =
        base::WriteJson(base::DictValue().Set("id", last_).Set("method", method).Set("params", std::move(params))).value_or("{}");
    host_->DispatchProtocolMessage(this, base::as_byte_span(message));
  }

  void Tick() {
    if (!prepared_) {
      if (base::TimeTicks::Now() - started_ > kGiveUp) {
        FailSoon();
        return;
      }
      const content::NavigationEntry* entry = contents_->GetController().GetLastCommittedEntry();
      if (!entry || entry->IsInitialEntry() || contents_->IsLoading()) {
        return;
      }
      Prepare();
    }
    if (Unseen().contains(id_)) {
      return;
    }
    // A covered or minimised window shows nobody the picture: none is taken until it can be seen.
    aura::Window* window = Seen() ? Seen().Run() : nullptr;
    if (!window || shooting_) {
      return;
    }
    // The window it was in may have closed.
    if (aura::Window* mine = contents_->GetNativeView(); !mine->GetRootWindow()) {
      aura::client::ParentWindowWithContext(mine, window->GetRootWindow(), gfx::Rect(0, 0, order_.width, order_.height), display::kInvalidDisplayId);
    }
    shooting_ = true;
    Ask("Page.captureScreenshot",
        base::DictValue().Set("format", "jpeg").Set("quality", 92).Set("optimizeForSpeed", true).Set("clip", order_.clip.Clone()),
        base::BindOnce(&LivePage::Shot, base::Unretained(this)));
  }

  // The captured viewport and scroll position. Arc's live card doesn't scroll (its EaselWebCardView disables wheel and arrow keys).
  void Prepare() {
    prepared_ = true;
    host_ = content::DevToolsAgentHost::GetOrCreateFor(contents_.get());
    if (!host_ || !host_->AttachClient(this)) {
      host_ = nullptr;
      FailSoon();
      return;
    }
    Ask("Emulation.setDeviceMetricsOverride", base::DictValue().Set("width", order_.width).Set("height", order_.height).Set("deviceScaleFactor", 2).Set("mobile", false));
    Ask("Runtime.evaluate",
        base::DictValue().Set("expression", "window.scrollTo(" + base::NumberToString(order_.left) + ", " + base::NumberToString(order_.top) + R"();
addEventListener('wheel', e => e.preventDefault(), {passive: false, capture: true});
addEventListener('keydown', e => { if ([32, 33, 34, 35, 36, 37, 38, 39, 40].includes(e.keyCode)) e.preventDefault(); }, true);)"));
    timer_.Start(FROM_HERE, kInterval, base::BindRepeating(&LivePage::Tick, base::Unretained(this)));
  }

  void Shot(base::DictValue result) {
    shooting_ = false;
    std::string* data = result.FindString("data");
    // The same picture again isn't drawn.
    std::string bytes;
    if (!data || *data == shown_ || !base::Base64Decode(*data, &bytes)) {
      return;
    }
    shown_ = std::move(*data);
    picture_ = base::MakeRefCounted<base::RefCountedString>(std::move(bytes));
    Tell(id_, "shot");
  }

  void Clicked(double x, double y, base::DictValue result) {
    const base::DictValue* value = result.FindDict("result");
    const std::string* link = value ? value->FindString("value") : nullptr;
    if (const GURL url(link ? *link : ""); url.SchemeIsHTTPOrHTTPS()) {
      Tell(id_, "opens", url.spec());
      return;
    }
    for (const char* type : {"mousePressed", "mouseReleased"}) {
      Ask("Input.dispatchMouseEvent", base::DictValue().Set("type", type).Set("x", x).Set("y", y).Set("button", "left").Set("clickCount", 1));
    }
  }

  // Never inside a call of its own: this ends it.
  void FailSoon() {
    timer_.Stop();
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
                                                                            [](base::WeakPtr<LivePage> page) {
                                                                              if (page) {
                                                                                const std::string id = page->id_;
                                                                                Forget(id);
                                                                                Tell(id, "failed");
                                                                              }
                                                                            },
                                                                            weak_factory_.GetWeakPtr()));
  }

  const std::string id_;
  const Order order_;
  const base::TimeTicks started_ = base::TimeTicks::Now();
  base::ScopedObservation<Profile, ProfileObserver> profile_{this};
  std::unique_ptr<content::WebContents> contents_;
  base::ScopedClosureRunner awake_;
  scoped_refptr<content::DevToolsAgentHost> host_;
  std::map<int, Then> asked_;
  int last_ = 0;
  bool prepared_ = false;
  bool shooting_ = false;
  std::string shown_;  // the last picture, as it came
  scoped_refptr<base::RefCountedMemory> picture_;
  base::RepeatingTimer timer_;
  base::WeakPtrFactory<LivePage> weak_factory_{this};
};

std::map<std::string, std::unique_ptr<LivePage>>& Pages() {
  static base::NoDestructor<std::map<std::string, std::unique_ptr<LivePage>>> pages;
  return *pages;
}

void Forget(const std::string& id) {
  Pages().erase(id);
}

// Those asked for whose profile still loads, each by its latest order: one ended meanwhile isn't made.
std::map<std::string, int>& Awaited() {
  static base::NoDestructor<std::map<std::string, int>> awaited;
  return *awaited;
}

void Make(const std::string& id, int turn, Order order, Profile* profile) {
  const auto awaited = Awaited().find(id);
  if (awaited == Awaited().end() || awaited->second != turn) {
    return;
  }
  Awaited().erase(awaited);
  if (!profile) {
    Tell(id, "failed");
    return;
  }
  Pages().insert_or_assign(id, std::make_unique<LivePage>(id, std::move(order), profile));
}

}  // namespace

bool RunEaselLive(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  if (!verb.starts_with("easelLive")) {
    return false;
  }
  const std::string* id = run.FindString("id");
  const std::string* text = run.FindString("text");
  if (!id) {
    return true;
  }
  if (verb == "easelLiveEnd") {
    Awaited().erase(*id);
    Pages().erase(*id);
    Unseen().erase(*id);
  } else if (verb == "easelLiveSeen" && text) {
    if (*text == "1") {
      Unseen().erase(*id);
    } else {
      Unseen().insert(*id);
    }
  } else if (verb == "easelLiveClick" && text) {
    const auto page = Pages().find(*id);
    const std::optional<std::pair<std::string_view, std::string_view>> at = base::SplitStringOnce(*text, ' ');
    double x = 0, y = 0;
    if (page != Pages().end() && at && base::StringToDouble(at->first, &x) && base::StringToDouble(at->second, &y)) {
      page->second->Click(x, y);
    }
  } else if (verb == "easelLive" && text) {
    static int turns = 0;
    const int turn = ++turns;
    Awaited()[*id] = turn;
    std::optional<Order> order = Read(*text);
    const std::string* folder = run.FindString("profile");
    if (!order || (folder && !IsProfileFolder(*folder))) {
      // Not inside the shell's own call.
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&Make, *id, turn, Order(), nullptr));
      return true;
    }
    if (!folder || *folder == "Default") {
      Make(*id, turn, std::move(*order), EngineProfile());
      return true;
    }
    // Loaded if it isn't yet.
    ProfileManager* profiles = g_browser_process->profile_manager();
    const base::FilePath path = profiles->user_data_dir().AppendASCII(*folder);
    if (Profile* open = profiles->GetProfileByPath(path)) {
      Make(*id, turn, std::move(*order), open);
      return true;
    }
    profiles->CreateProfileAsync(path, base::BindOnce(&Make, *id, turn, std::move(*order)));
  }
  return true;
}

scoped_refptr<base::RefCountedMemory> EaselLivePicture(const std::string& id) {
  const auto page = Pages().find(id);
  return page == Pages().end() ? nullptr : page->second->picture();
}

void SetEaselLiveWindow(base::RepeatingCallback<aura::Window*()> window) {
  Seen() = std::move(window);
}

}  // namespace cra_desktop
