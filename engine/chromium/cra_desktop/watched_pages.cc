#include "cra_desktop/watched_pages.h"

#include <memory>
#include <optional>
#include <set>
#include <string>
#include <utility>

#include "base/containers/unique_ptr_adapters.h"
#include "base/functional/bind.h"
#include "base/functional/callback_helpers.h"
#include "base/json/json_reader.h"
#include "base/json/json_writer.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "base/time/time.h"
#include "base/timer/timer.h"
#include "chrome/browser/notifications/notification_display_service.h"
#include "chrome/browser/notifications/notification_display_service_factory.h"
#include "chrome/browser/notifications/notification_handler.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "content/public/browser/navigation_controller.h"
#include "content/public/browser/navigation_handle.h"
#include "content/public/browser/navigation_throttle.h"
#include "content/public/browser/navigation_throttle_registry.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_delegate.h"
#include "content/public/browser/web_contents_observer.h"
#include "cra_desktop/blocking.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/shell_library.h"
#include "ui/base/models/image_model.h"
#include "ui/base/page_transition_types.h"
#include "ui/gfx/geometry/size.h"
#include "ui/message_center/public/cpp/notification.h"
#include "ui/message_center/public/cpp/notification_delegate.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

// PageWatchPage's: the whole load and read, and a page that keeps loading is read anyway.
constexpr base::TimeDelta kTimeout = base::Seconds(45), kWhileLoading = base::Seconds(10), kAgain = base::Milliseconds(500), kLoaded = base::Milliseconds(250);

class Reader;
std::set<std::unique_ptr<Reader>, base::UniquePtrComparator>& Readers() {
  static base::NoDestructor<std::set<std::unique_ptr<Reader>, base::UniquePtrComparator>> readers;
  return *readers;
}

// One page, muted, that opens no window, asks nothing, downloads nothing and shows no dialog. Alive until it has answered.
class Reader : public content::WebContentsDelegate, public content::WebContentsObserver {
 public:
  Reader(Profile* profile, std::string script, std::string token) : script_(std::move(script)), token_(std::move(token)) {
    content::WebContents::CreateParams params(profile);
    params.initially_hidden = true;
    contents_ = content::WebContents::Create(params);
    contents_->SetDelegate(this);
    contents_->SetAudioMuted(true);
    // As the Mac's agent page: a hidden page's timers go once a second.
    awake_ = contents_->IncrementCapturerCount(gfx::Size(1280, 800), /*stay_hidden=*/false, /*stay_awake=*/false, /*is_activity=*/false);
    Observe(contents_.get());
  }
  ~Reader() override {
    Observe(nullptr);
    contents_->SetDelegate(nullptr);
  }

  // Once it is among Readers(): the throttle that keeps it off the local network looks for it there, and is made within this call.
  void Load(const GURL& url) {
    late_.Start(FROM_HERE, kTimeout, base::BindOnce(&Reader::Finish, base::Unretained(this), base::Value("")));
    contents_->GetController().LoadURL(url, content::Referrer(), ui::PAGE_TRANSITION_AUTO_TOPLEVEL, std::string());
  }

  bool Holds(content::WebContents* contents) const { return contents_.get() == contents; }

  // Sent somewhere it may not be read: the check ends there, and the shell says why.
  void Stopped(const GURL& url) { Finish(base::Value(base::DictValue().Set("stopped", url.spec()))); }

  // content::WebContentsDelegate:
  bool IsWebContentsCreationOverridden(content::RenderFrameHost*,
                                       content::SiteInstance*,
                                       content::mojom::WindowContainerType,
                                       const GURL&,
                                       const std::string&,
                                       const GURL&) override {
    return true;
  }
  void CanDownload(const GURL&, const std::string&, base::OnceCallback<void(bool)> callback) override { std::move(callback).Run(false); }

  // content::WebContentsObserver:
  void DidFinishNavigation(content::NavigationHandle* handle) override {
    if (handle->IsInPrimaryMainFrame() && handle->HasCommitted() && !handle->IsSameDocument()) {
      read_.Start(FROM_HERE, kWhileLoading, base::BindOnce(&Reader::Read, base::Unretained(this)));
    }
  }
  // As late as the Mac looks: what the page writes as it opens is there.
  void DidStopLoading() override { read_.Start(FROM_HERE, kLoaded, base::BindOnce(&Reader::Read, base::Unretained(this))); }
  void PrimaryMainFrameRenderProcessGone(base::TerminationStatus) override { Finish(base::Value("")); }

 private:
  void Read() {
    if (done_ || !contents_->GetPrimaryMainFrame()->IsRenderFrameLive()) {
      return;
    }
    contents_->GetPrimaryMainFrame()->ExecuteJavaScriptInIsolatedWorld(base::UTF8ToUTF16(script_), base::BindOnce(&Reader::DidRead, weak_.GetWeakPtr()),
                                                                       ISOLATED_WORLD_ID_CHROME_INTERNAL);
  }
  void DidRead(base::Value value) {
    if (value.is_string()) {
      Finish(std::move(value));
      return;
    }
    // The page went elsewhere under it.
    read_.Start(FROM_HERE, kAgain, base::BindOnce(&Reader::Read, base::Unretained(this)));
  }
  void Finish(base::Value value) {
    if (done_) {
      return;
    }
    done_ = true;
    Answer("", token_, std::move(value));
    // Not under a call of its own page's.
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(
                                                                            [](base::WeakPtr<Reader> reader) {
                                                                              if (reader) {
                                                                                Readers().erase(Readers().find(reader.get()));
                                                                              }
                                                                            },
                                                                            weak_.GetWeakPtr()));
  }

  const std::string script_, token_;
  std::unique_ptr<content::WebContents> contents_;
  base::ScopedClosureRunner awake_;
  base::OneShotTimer late_, read_;
  bool done_ = false;
  base::WeakPtrFactory<Reader> weak_{this};
};

Reader* ReaderOf(content::WebContents* contents) {
  for (const std::unique_ptr<Reader>& reader : Readers()) {
    if (reader->Holds(contents)) {
      return reader.get();
    }
  }
  return nullptr;
}

class WatchedThrottle : public content::NavigationThrottle {
 public:
  explicit WatchedThrottle(content::NavigationThrottleRegistry& registry) : content::NavigationThrottle(registry) {}
  ThrottleCheckResult WillStartRequest() override { return Check(); }
  ThrottleCheckResult WillRedirectRequest() override { return Check(); }
  const char* GetNameForLogging() override { return "CraWatchedThrottle"; }

 private:
  ThrottleCheckResult Check() {
    content::NavigationHandle* handle = navigation_handle();
    const std::optional<std::string> asks = base::WriteJson(base::DictValue().Set("do", "mayRead").Set("url", handle->GetURL().spec()));
    if (!handle->GetURL().SchemeIsHTTPOrHTTPS() || (asks && ShellLibrary::Get().Send("", *asks))) {
      return PROCEED;
    }
    if (Reader* reader = handle->IsInPrimaryMainFrame() ? ReaderOf(handle->GetWebContents()) : nullptr) {
      reader->Stopped(handle->GetURL());
    }
    return CANCEL_AND_IGNORE;
  }
};

void Read(const std::string& token, const GURL& url, const std::string& script, Profile* profile) {
  if (!profile || !url.SchemeIsHTTPOrHTTPS()) {
    Answer("", token, base::Value(""));
    return;
  }
  Reader* reader = Readers().insert(std::make_unique<Reader>(profile, script, token)).first->get();
  reader->Load(url);
}

void Notify(const std::string& id, const std::string& title, const std::string& body, Profile* profile) {
  if (!profile) {
    return;
  }
  const message_center::Notification notification(
      message_center::NOTIFICATION_TYPE_SIMPLE, "cra-" + id, base::UTF8ToUTF16(title), base::UTF8ToUTF16(body), ui::ImageModel(), base::UTF8ToUTF16(std::string_view("Cra")), GURL(),
      message_center::NotifierId(message_center::NotifierType::SYSTEM_COMPONENT, "cra.notify-me"), message_center::RichNotificationData(),
      base::MakeRefCounted<message_center::HandleNotificationClickDelegate>(base::BindRepeating(
          [](const std::string& id) {
            ShellLibrary::Get().Send("", base::WriteJson(base::DictValue().Set("do", "notified").Set("title", id)).value_or(""));
          },
          id)));
  NotificationDisplayServiceFactory::GetForProfile(profile)->Display(NotificationHandler::Type::TRANSIENT, notification, /*metadata=*/nullptr);
}

}  // namespace

bool RunWatchedPages(const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  if (verb != "readPage" && verb != "notify") {
    return false;
  }
  const std::string *text = run.FindString("text"), *title = run.FindString("title");
  const base::DictValue asked = (text ? base::JSONReader::ReadDict(*text, base::JSON_PARSE_RFC) : std::nullopt).value_or(base::DictValue());
  const auto of = [&](const char* name) {
    const std::string* value = asked.FindString(name);
    return value ? *value : std::string();
  };
  if (verb == "readPage") {
    WithProfile(run.FindString("profile"), base::BindOnce(&Read, title ? *title : "", GURL(of("url")), of("script")));
  } else {
    WithProfile(run.FindString("profile"), base::BindOnce(&Notify, of("id"), of("title"), of("body")));
  }
  return true;
}

void AddWatchedThrottle(content::NavigationThrottleRegistry& registry) {
  if (ReaderOf(registry.GetNavigationHandle().GetWebContents())) {
    registry.AddThrottle(std::make_unique<WatchedThrottle>(registry));
  }
}

}  // namespace cra_desktop
