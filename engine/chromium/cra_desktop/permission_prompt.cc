#include "cra_desktop/permission_prompt.h"

#include <map>
#include <optional>
#include <variant>
#include <vector>

#include "base/auto_reset.h"
#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/task/sequenced_task_runner.h"
#include "base/values.h"
#include "components/permissions/permission_request.h"
#include "components/permissions/permission_uma_constants.h"
#include "components/permissions/request_type.h"
#include "components/permissions/resolvers/permission_prompt_options.h"
#include "cra_desktop/shell_library.h"
#include "ui/gfx/geometry/rect.h"
#include "url/gurl.h"

namespace cra_desktop {
namespace {

using permissions::RequestType;

// The requests a prompt is answering, while its Accept or Deny runs.
const permissions::PermissionPrompt::Delegate* g_answering = nullptr;

// Chrome's request types as CraCore's PermissionPrompt bits: 1 camera, 2 microphone, 4 location, 8 notifications, 16 a
// type with no bit, and from 1 << 5 Chrome's other types.
int KindOf(RequestType type) {
  switch (type) {
    case RequestType::kCameraStream:
    case RequestType::kCameraPanTiltZoom:
      return 1;
    case RequestType::kMicStream:
      return 2;
    case RequestType::kGeolocation:
      return 4;
    case RequestType::kNotifications:
      return 8;
    case RequestType::kClipboard:
      return 1 << 5;
    case RequestType::kWindowManagement:
      return 1 << 6;
    case RequestType::kLocalNetwork:
      return 1 << 7;
    case RequestType::kLoopbackNetwork:
      return 1 << 8;
    case RequestType::kStorageAccess:
      return 1 << 9;
    // 1 << 10 was Top-Level Storage Access, which Chrome 159 dropped.
    case RequestType::kLocalFonts:
      return 1 << 11;
    case RequestType::kIdleDetection:
      return 1 << 12;
    case RequestType::kMidiSysex:
      return 1 << 13;
    case RequestType::kMultipleDownloads:
      return 1 << 14;
    case RequestType::kKeyboardLock:
      return 1 << 15;
    case RequestType::kPointerLock:
      return 1 << 16;
    case RequestType::kRegisterProtocolHandler:
      return 1 << 18;
    case RequestType::kArSession:
      return 1 << 19;
    case RequestType::kVrSession:
      return 1 << 20;
    case RequestType::kHandTracking:
      return 1 << 21;
    case RequestType::kSensors:
      return 1 << 22;
    case RequestType::kDiskQuota:
      return 1 << 23;
    case RequestType::kIdentityProvider:
      return 1 << 24;
    case RequestType::kCapturedSurfaceControl:
      return 1 << 25;
    case RequestType::kWebAppInstallation:
      return 1 << 26;
    case RequestType::kFileSystemAccess:
      return 1 << 27;
    case RequestType::kAmbientLogin:
      return 1 << 28;
    default:
      return 16;
  }
}

class Prompt;
std::map<int, Prompt*>& Prompts() {
  static base::NoDestructor<std::map<int, Prompt*>> prompts;
  return *prompts;
}

void Tell(base::DictValue command) {
  ShellLibrary::Get().Send("", base::WriteJson(command).value_or("{}"));
}

class Prompt : public permissions::PermissionPrompt {
 public:
  Prompt(Delegate* delegate, const std::string& tab) : delegate_(delegate->GetWeakPtr()) {
    if (g_answering == delegate) {
      // Answering ran Chrome's next step, which shows the same requests, already answered, again: answering them twice
      // stops the browser (the Mac's prompt says more, GitHub #111). They finish on the next turn.
      base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
          FROM_HERE, base::BindOnce(
                         [](base::WeakPtr<Prompt> me) {
                           if (me && me->delegate_) {
                             me->delegate_->FinalizeCurrentRequests();
                           }
                         },
                         weak_factory_.GetWeakPtr()));
      return;
    }
    int kinds = 0;
    for (const auto& request : delegate->Requests()) {
      kinds |= KindOf(request->request_type());
    }
    static int last = 0;
    n_ = ++last;
    Prompts()[n_] = this;
    Tell(base::DictValue()
             .Set("do", "permissionAsked")
             .Set("id", tab)
             .Set("n", n_)
             .Set("url", delegate->GetRequestingOrigin().spec())
             .Set("x", kinds));
  }

  // Chrome dropped the request before an answer (the page went, or a newer request took its place).
  ~Prompt() override {
    if (n_ && Prompts().erase(n_)) {
      Tell(base::DictValue().Set("do", "permissionWithdrawn").Set("n", n_));
    }
  }

  void Answer(bool allow) {
    Prompts().erase(n_);
    // Accepting or denying finishes the request, which can delete this prompt: nothing of it after.
    base::WeakPtr<Delegate> requests = delegate_;
    if (!requests) {
      return;
    }
    base::AutoReset<const Delegate*> answering(&g_answering, requests.get());
    if (allow) {
      requests->Accept(std::monostate());
    } else {
      requests->Deny(std::monostate());
    }
  }

  bool UpdateAnchor() override { return true; }
  TabSwitchingBehavior GetTabSwitchingBehavior() override { return kKeepPromptAlive; }
  permissions::PermissionPromptDisposition GetPromptDisposition() const override {
    return permissions::PermissionPromptDisposition::ANCHORED_BUBBLE;
  }
  bool IsAskPrompt() const override { return true; }
  std::optional<gfx::Rect> GetViewBoundsInScreen() const override { return std::nullopt; }
  std::vector<permissions::ElementAnchoredBubbleVariant> GetPromptVariants() const override { return {}; }
  std::optional<permissions::feature_params::PermissionElementPromptPosition> GetPromptPosition() const override {
    return std::nullopt;
  }

 private:
  base::WeakPtr<Delegate> delegate_;
  int n_ = 0;  // 0: asks nobody
  base::WeakPtrFactory<Prompt> weak_factory_{this};
};

}  // namespace

std::unique_ptr<permissions::PermissionPrompt> MakePermissionPrompt(permissions::PermissionPrompt::Delegate* delegate,
                                                                    const std::string& tab) {
  return std::make_unique<Prompt>(delegate, tab);
}

void AnswerPermission(int n, bool allow) {
  if (const auto found = Prompts().find(n); found != Prompts().end()) {
    found->second->Answer(allow);
  }
}

}  // namespace cra_desktop
