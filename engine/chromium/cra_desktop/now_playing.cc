#include "cra_desktop/now_playing.h"

#include <optional>
#include <set>
#include <utility>
#include <vector>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/memory/ref_counted.h"
#include "base/memory/weak_ptr.h"
#include "base/task/single_thread_task_runner.h"
#include "base/time/time.h"
#include "chrome/common/chrome_isolated_world_ids.h"
#include "content/public/browser/media_session.h"
#include "content/public/browser/render_frame_host.h"
#include "content/public/browser/web_contents.h"
#include "content/public/browser/web_contents_user_data.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/media_artwork.h"
#include "cra_desktop/page_orders.h"
#include "cra_desktop/shell_library.h"
#include "mojo/public/cpp/bindings/receiver.h"
#include "services/media_session/public/mojom/media_session.mojom.h"

namespace cra_desktop {
namespace {

using Action = media_session::mojom::MediaSessionAction;
using media_session::mojom::CameraState;
using media_session::mojom::MicrophoneState;

struct ActionName {
  Action action;
  const char* name;
};
constexpr ActionName kActions[] = {
    {Action::kPlay, "play"},
    {Action::kPause, "pause"},
    {Action::kPreviousTrack, "previoustrack"},
    {Action::kNextTrack, "nexttrack"},
    {Action::kSeekBackward, "seekbackward"},
    {Action::kSeekForward, "seekforward"},
    {Action::kToggleMicrophone, "togglemicrophone"},
    {Action::kToggleCamera, "togglecamera"},
};

class MediaWatch : public content::WebContentsUserData<MediaWatch>, public media_session::mojom::MediaSessionObserver {
 public:
  ~MediaWatch() override = default;

  bool Routes(Action action) const { return actions_.contains(action); }
  // Something plays through the session (or under another tab's sound).
  bool Playing() const { return state_ == "active" || state_ == "ducking"; }

  // media_session::mojom::MediaSessionObserver:
  void MediaSessionInfoChanged(media_session::mojom::MediaSessionInfoPtr info) override {
    if (!info) {
      return;
    }
    if (info->microphone_state != microphone_ || info->camera_state != camera_) {
      microphone_ = info->microphone_state;
      camera_ = info->camera_state;
      TellControls();
    }
    using State = media_session::mojom::MediaSessionInfo::SessionState;
    const State now = info->state;
    const char* state = now == State::kActive ? "active" : now == State::kDucking ? "ducking" : now == State::kSuspended ? "suspended" : "inactive";
    // Chrome sends it all again for a title.
    if (state != state_ || info->is_controllable != controllable_) {
      state_ = state;
      controllable_ = info->is_controllable;
      TellSession();
    }
  }
  void MediaSessionMetadataChanged(const std::optional<media_session::MediaMetadata>&) override {}
  void MediaSessionActionsChanged(const std::vector<Action>& actions) override {
    std::set<Action> now(actions.begin(), actions.end());
    if (now != actions_) {
      actions_ = std::move(now);
      TellControls();
    }
  }
  void MediaSessionImagesChanged(
      const base::flat_map<media_session::mojom::MediaSessionImageType, std::vector<media_session::MediaImage>>&) override {}
  void MediaSessionPositionChanged(const std::optional<media_session::MediaPosition>&) override {}

  void TellSession() {
    Tell(base::DictValue().Set("do", "pageMedia").Set("state", state_).Set("on", controllable_));
  }
  void TellControls() {
    base::DictValue told;
    told.Set("do", "pageControls");
    std::string takes;
    for (const ActionName& known : kActions) {
      if (Routes(known.action)) {
        takes += (takes.empty() ? "" : " ") + std::string(known.name);
      }
    }
    told.Set("text", takes);
    if (microphone_ != MicrophoneState::kUnknown) {
      told.Set("title", microphone_ == MicrophoneState::kUnmuted ? "on" : "off");
    }
    if (camera_ != CameraState::kUnknown) {
      told.Set("name", camera_ == CameraState::kTurnedOn ? "on" : "off");
    }
    Tell(std::move(told));
  }

 private:
  explicit MediaWatch(content::WebContents* contents) : content::WebContentsUserData<MediaWatch>(*contents) {
    content::MediaSession::Get(contents)->AddObserver(receiver_.BindNewPipeAndPassRemote());
  }

  void Tell(base::DictValue told) {
    if (const std::string id = CraView::TabAnywhere(&GetWebContents()); !id.empty()) {
      told.Set("id", id);
      ShellLibrary::Get().Send("", base::WriteJson(told).value_or(""));
    }
  }

  friend WebContentsUserData;
  WEB_CONTENTS_USER_DATA_KEY_DECL();

  std::string state_ = "inactive";
  bool controllable_ = false;
  std::set<Action> actions_;
  MicrophoneState microphone_ = MicrophoneState::kUnknown;
  CameraState camera_ = CameraState::kUnknown;
  mojo::Receiver<media_session::mojom::MediaSessionObserver> receiver_{this};
};

WEB_CONTENTS_USER_DATA_KEY_IMPL(MediaWatch);

// In Chrome's own world, so that a page's version of pause() and paused doesn't count: what plays, open shadow roots
// included; how many paused, and how many play on.
constexpr char16_t kPauseScript[] = uR"JS((() => {
  let paused = 0, resisted = 0;
  const visit = root => {
    for (const el of root.querySelectorAll('*')) {
      if (el instanceof HTMLMediaElement && !el.paused && !el.ended) {
        el.pause();
        if (el.paused) paused++; else resisted++;
      }
      if (el.shadowRoot) visit(el.shadowRoot);
    }
  };
  visit(document);
  return [paused, resisted];
})())JS";

// How long the frames have to answer (a hung page never does), and how long the page's own pause handler has before them.
constexpr base::TimeDelta kFramesWait = base::Milliseconds(1500);
constexpr base::TimeDelta kHandlerTime = base::Milliseconds(300);

// Answers once: every frame has, or time is up.
class PauseRun : public base::RefCounted<PauseRun> {
 public:
  PauseRun(std::string id, std::string token, bool session) : id_(std::move(id)), token_(std::move(token)), session_(session) {}

  void Asked(int frames) { left_ = frames; }
  void Answered(base::Value counts) {
    if (const base::ListValue* list = counts.GetIfList(); list && list->size() == 2) {
      paused_ += (*list)[0].GetIfInt().value_or(0);
      resisted_ += (*list)[1].GetIfInt().value_or(0);
    }
    if (--left_ <= 0) {
      Finish();
    }
  }
  void Finish() {
    if (!std::exchange(done_, true)) {
      Answer(id_, token_, base::Value(base::DictValue().Set("session", session_).Set("paused", paused_).Set("resisted", resisted_)));
    }
  }

 private:
  friend class base::RefCounted<PauseRun>;
  ~PauseRun() = default;

  const std::string id_, token_;
  const bool session_;
  bool done_ = false;
  int left_ = 0, paused_ = 0, resisted_ = 0;
};

void PauseFrames(base::WeakPtr<content::WebContents> contents, scoped_refptr<PauseRun> run) {
  std::vector<content::RenderFrameHost*> frames;
  if (contents) {
    contents->GetPrimaryMainFrame()->ForEachRenderFrameHost([&](content::RenderFrameHost* frame) {
      if (frame->IsRenderFrameLive() && frame->GetLifecycleState() == content::RenderFrameHost::LifecycleState::kActive) {
        frames.push_back(frame);
      }
    });
  }
  if (frames.empty()) {
    run->Finish();
    return;
  }
  run->Asked(static_cast<int>(frames.size()));
  base::SingleThreadTaskRunner::GetCurrentDefault()->PostDelayedTask(FROM_HERE, base::BindOnce(&PauseRun::Finish, run), kFramesWait);
  for (content::RenderFrameHost* frame : frames) {
    frame->ExecuteJavaScriptInIsolatedWorld(std::u16string(kPauseScript), base::BindOnce(&PauseRun::Answered, run),
                                            ISOLATED_WORLD_ID_CHROME_INTERNAL);
  }
}

// The session first, as Chrome's media controls pause it: the page's own handler when it has one, which keeps its buttons in
// step, else the session's players, those of other sites' frames too. Then what still plays: silent videos, and players the
// session doesn't have.
void Pause(content::WebContents* contents, const std::string& id, const std::string& token) {
  MediaWatch* watch = MediaWatch::FromWebContents(contents);
  const bool session = watch && watch->Playing();
  if (!session && contents->GetCurrentlyPlayingVideoCount() == 0 && !contents->IsCurrentlyAudible()) {
    Answer(id, token, base::Value(base::DictValue().Set("playing", false)));
    return;
  }
  const bool handled = session && watch->Routes(Action::kPause);
  if (session) {
    content::MediaSession::Get(contents)->Suspend(content::MediaSession::SuspendType::kUI);
  }
  base::SingleThreadTaskRunner::GetCurrentDefault()->PostDelayedTask(
      FROM_HERE, base::BindOnce(&PauseFrames, contents->GetWeakPtr(), base::MakeRefCounted<PauseRun>(id, token, session)),
      handled ? kHandlerTime : base::TimeDelta());
}

}  // namespace

void WatchMedia(content::WebContents* contents) {
  MediaWatch::CreateForWebContents(contents);
}

void TellMedia(content::WebContents* contents) {
  if (MediaWatch* watch = MediaWatch::FromWebContents(contents)) {
    watch->TellSession();
    watch->TellControls();
  }
}

bool RunPlayer(content::WebContents* contents, const std::string& id, const base::DictValue& run) {
  const std::string& verb = *run.FindString("do");
  const std::string* text = run.FindString("text");
  const std::string* token = run.FindString("title");
  if (verb == "mediaControls") {
    if (MediaWatch* watch = MediaWatch::FromWebContents(contents)) {
      watch->TellControls();
    }
  } else if (verb == "mediaAction" && text) {
    MediaWatch* watch = MediaWatch::FromWebContents(contents);
    bool handled = false;
    for (const ActionName& known : kActions) {
      if (*text == known.name && watch && watch->Routes(known.action)) {
        // Play and pause as Chrome's media controls do them: the page's own handler when it has one, else its players. The action alone
        // goes to a page without one for nothing.
        content::MediaSession* session = content::MediaSession::Get(contents);
        if (known.action == Action::kPause) {
          session->Suspend(content::MediaSession::SuspendType::kUI);
        } else if (known.action == Action::kPlay) {
          session->Resume(content::MediaSession::SuspendType::kUI);
        } else {
          session->DidReceiveAction(known.action);
        }
        handled = true;
      }
    }
    if (token) {
      Answer(id, *token, base::Value(handled));
    }
  } else if (verb == "mediaArtwork" && text && token) {
    LoadArtwork(contents, *text, base::BindOnce([](std::string id, std::string token, std::string picture) { Answer(id, token, base::Value(std::move(picture))); }, id, *token));
  } else if (verb == "pauseMedia" && token) {
    Pause(contents, id, *token);
  } else {
    return false;
  }
  return true;
}

}  // namespace cra_desktop
