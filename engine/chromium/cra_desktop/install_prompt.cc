#include "cra_desktop/install_prompt.h"

#include <map>
#include <string>
#include <utility>

#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/location.h"
#include "base/memory/weak_ptr.h"
#include "base/no_destructor.h"
#include "base/scoped_observation.h"
#include "base/strings/string_split.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "chrome/browser/extensions/extension_install_prompt_show_params.h"
#include "chrome/browser/profiles/profile.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/extensions.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/extension_registry_observer.h"
#include "extensions/browser/install_prompt_data.h"
#include "extensions/browser/install_prompt_permissions.h"
#include "extensions/browser/ui_util.h"
#include "extensions/common/extension.h"
#include "ui/gfx/image/image.h"
#include "ui/gfx/image/image_skia.h"

namespace cra_desktop {
namespace {

using extensions::InstallPromptData;

// Chrome's prompt types as ExtensionInstallAsk.Kind's names; one it doesn't know stays Chrome's.
const char* TypeName(InstallPromptData::PromptType type) {
  switch (type) {
    case InstallPromptData::INSTALL_PROMPT:
      return "install";
    case InstallPromptData::RE_ENABLE_PROMPT:
      return "reEnable";
    case InstallPromptData::PERMISSIONS_PROMPT:
      return "permissions";
    case InstallPromptData::EXTERNAL_INSTALL_PROMPT:
      return "external";
    case InstallPromptData::REMOTE_INSTALL_PROMPT:
      return "remote";
    case InstallPromptData::REPAIR_PROMPT:
      return "repair";
    default:
      return "other";
  }
}

// DesktopInstallAsk.
base::DictValue Described(const InstallPromptData& prompt) {
  const extensions::InstallPromptPermissions permissions = prompt.GetPermissions();
  base::ListValue lines;
  for (size_t i = 0; i < permissions.permissions.size(); ++i) {
    base::ListValue details;
    if (i < permissions.details.size()) {
      for (const std::u16string& detail : base::SplitString(permissions.details[i], u"\n", base::TRIM_WHITESPACE, base::SPLIT_WANT_NONEMPTY)) {
        details.Append(base::UTF16ToUTF8(detail));
      }
    }
    lines.Append(base::DictValue().Set("line", base::UTF16ToUTF8(permissions.permissions[i])).Set("details", std::move(details)));
  }
  // What the sheet doesn't draw.
  base::ListValue extras;
  if (prompt.ShouldWithheldPermissionsOnDialogAccept()) {
    extras.Append("siteAccess");
  }
  if (prompt.has_webstore_data()) {
    extras.Append("storeData");
  }
  if (prompt.requires_parent_permission()) {
    extras.Append("parentApproval");
  }
  return base::DictValue()
      .Set("type", TypeName(prompt.type()))
      .Set("name", base::UTF16ToUTF8(extensions::ui_util::GetFixupExtensionNameForUIDisplay(prompt.extension()->name())))
      .Set("permissions", std::move(lines))
      .Set("extras", std::move(extras))
      .Set("icon", PictureOf(prompt.icon().AsImageSkia()));
}

class InstallAsk;
std::map<int, InstallAsk*>& Asks() {
  static base::NoDestructor<std::map<int, InstallAsk*>> asks;
  return *asks;
}

// What Chrome's dialog holds while the sheet is up. It deletes itself once `done` has run.
class InstallAsk : public extensions::ExtensionRegistryObserver {
 public:
  InstallAsk(int n,
             const std::string& window,
             std::unique_ptr<ExtensionInstallPromptShowParams> show_params,
             ExtensionInstallPrompt::DoneCallback done,
             std::unique_ptr<InstallPromptData> prompt)
      : n_(n), window_(window), show_params_(std::move(show_params)), done_(std::move(done)), prompt_(std::move(prompt)) {
    Asks()[n_] = this;
    registry_observation_.Observe(extensions::ExtensionRegistry::Get(show_params_->profile()));
  }

  void Answer(bool accepted) {
    // Observed no more first: accepting installs the extension, which the registry then reports.
    registry_observation_.Reset();
    Asks().erase(n_);
    if (accepted) {
      prompt_->OnDialogAccepted();
    } else {
      prompt_->OnDialogCanceled();
    }
    ExtensionInstallPrompt::DoneCallback done = std::move(done_);
    delete this;
    std::move(done).Run(ExtensionInstallPrompt::DoneCallbackPayload(
        accepted ? ExtensionInstallPrompt::Result::ACCEPTED : ExtensionInstallPrompt::Result::USER_CANCELED));
  }

 private:
  ~InstallAsk() override = default;

  // Chrome's dialog closes for these, and cancels as it goes.
  void OnExtensionUninstalled(content::BrowserContext* browser_context,
                              const extensions::Extension* extension,
                              extensions::UninstallReason reason) override {
    if (extension->id() == prompt_->extension()->id()) {
      Withdraw();
    }
  }
  void OnShutdown(extensions::ExtensionRegistry* registry) override { Withdraw(); }

  void Withdraw() {
    registry_observation_.Reset();
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(
        FROM_HERE, base::BindOnce(
                       [](base::WeakPtr<InstallAsk> me) {
                         if (me) {
                           ShellLibrary::Get().Send(
                               me->window_, base::WriteJson(base::DictValue().Set("do", "installWithdrawn").Set("n", me->n_)).value_or("{}"));
                           me->Answer(false);
                         }
                       },
                       weak_factory_.GetWeakPtr()));
  }

  const int n_;
  const std::string window_;
  std::unique_ptr<ExtensionInstallPromptShowParams> show_params_;
  ExtensionInstallPrompt::DoneCallback done_;
  std::unique_ptr<InstallPromptData> prompt_;
  base::ScopedObservation<extensions::ExtensionRegistry, extensions::ExtensionRegistryObserver> registry_observation_{this};
  base::WeakPtrFactory<InstallAsk> weak_factory_{this};
};

}  // namespace

bool TakeInstallPrompt(std::unique_ptr<ExtensionInstallPromptShowParams>& show_params,
                       ExtensionInstallPrompt::DoneCallback& done,
                       std::unique_ptr<InstallPromptData>& prompt) {
  content::WebContents* contents = show_params->GetParentWebContents();
  const std::string window = contents ? CraView::WindowOf(contents) : "";
  if (window.empty() || !prompt->extension() || !show_params->profile()) {
    return false;
  }
  static int last = 0;
  const int n = ++last;
  // The shell's orders run on a later turn, so no answer comes before the prompt is held.
  if (!ShellLibrary::Get().Send(
          window, base::WriteJson(base::DictValue().Set("do", "installAsked").Set("n", n).Set("install", Described(*prompt))).value_or("{}"))) {
    return false;
  }
  new InstallAsk(n, window, std::move(show_params), std::move(done), std::move(prompt));
  return true;
}

bool RunInstallAnswer(const base::DictValue& run) {
  const std::string* verb = run.FindString("do");
  if (!verb || *verb != "answerInstall") {
    return false;
  }
  const std::string* answer = run.FindString("text");
  if (const auto found = Asks().find(run.FindInt("n").value_or(0)); found != Asks().end()) {
    found->second->Answer(answer && *answer == "add");
  }
  return true;
}

}  // namespace cra_desktop
