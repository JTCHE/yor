#include "cra_desktop/extensions.h"

#include <optional>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "base/values.h"
#include "chrome/browser/extensions/extension_context_menu_model.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/extensions/extensions_container.h"
#include "chrome/browser/ui/tabs/tab_strip_model.h"
#include "chrome/browser/ui/toolbar/toolbar_action_view_model.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/extension_registrar.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/uninstall_reason.h"
#include "extensions/common/extension.h"
#include "extensions/common/manifest_handlers/options_page_info.h"
#include "ui/base/models/image_model.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/size.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/gfx/image/image_skia_rep.h"

namespace cra_desktop {
namespace {

// Chrome's own button: the 16 px icon in its middle and the badge over its foot. Drawn twice as fine.
constexpr gfx::Size kButton(28, 28);

std::string Picture(const ui::ImageModel& icon) {
  return icon.IsEmpty() || !icon.IsImage() ? "" : PictureOf(icon.GetImage().AsImageSkia());
}

}  // namespace

std::string PictureOf(const gfx::ImageSkia& image) {
  if (image.isNull()) {
    return "";
  }
  const std::optional<std::vector<uint8_t>> png =
      gfx::PNGCodec::EncodeBGRASkBitmap(image.GetRepresentation(2.0f).GetBitmap(), /*discard_transparency=*/false);
  return png ? base::Base64Encode(*png) : "";
}

Extensions::Extensions(BrowserWindowInterface* browser) : browser_(browser), model_(ToolbarActionsModel::Get(browser->GetProfile())) {
  if (model_) {
    observation_.Observe(model_);
  }
  Changed();
}

Extensions::~Extensions() = default;

ToolbarActionViewModel* Extensions::Action(const std::string& id) {
  ExtensionsContainer* container = ExtensionsContainer::From(*browser_);
  return container && model_ && model_->HasAction(id) ? container->GetActionForId(id) : nullptr;
}

bool Extensions::Run(const std::string& verb, const std::string* id) {
  using Menu = extensions::ExtensionContextMenuModel;
  if (verb != "runExtension" && verb != "extensionOptions" && verb != "removeExtension") {
    return false;
  }
  ToolbarActionViewModel* action = id ? Action(*id) : nullptr;
  if (!action) {
    return true;
  }
  if (verb == "removeExtension") {
    // Cra has asked (DesktopDialog.removeExtension).
    std::u16string error;
    if (!extensions::ExtensionRegistrar::Get(browser_->GetProfile())->UninstallExtension(*id, extensions::UNINSTALL_REASON_USER_INITIATED, &error)) {
      LOG(WARNING) << "Cra: extension not removed: " << error;
    }
  } else if (verb == "runExtension") {
    clicked_ = true;
    action->ExecuteUserAction(ToolbarActionViewModel::InvocationSource::kToolbarButton);
  } else if (auto* menu = static_cast<Menu*>(action->GetContextMenu(Menu::ContextMenuSource::kMenuItem))) {
    if (menu->IsCommandIdVisible(Menu::OPTIONS) && menu->IsCommandIdEnabled(Menu::OPTIONS)) {
      menu->ExecuteCommand(Menu::OPTIONS, 0);
    }
  }
  return true;
}

bool Extensions::TakeClicked() {
  return std::exchange(clicked_, false);
}

void Extensions::Changed() {
  if (!telling_) {
    telling_ = true;
    base::SequencedTaskRunner::GetCurrentDefault()->PostTask(FROM_HERE, base::BindOnce(&Extensions::Tell, weak_factory_.GetWeakPtr()));
  }
}

void Extensions::Show() {
  told_.clear();
  Changed();
}

void Extensions::Tell() {
  telling_ = false;
  CraView* view = CraView::ShowingFor(browser_);
  if (!view || !view->ShowsPagesOf(browser_)) {
    return;
  }
  if (!model_ || !model_->actions_initialized()) {
    return;
  }
  content::WebContents* page = browser_->GetTabStripModel()->GetActiveWebContents();
  const auto* registry = extensions::ExtensionRegistry::Get(browser_->GetProfile());
  base::ListValue rows;
  for (const std::string& id : model_->action_ids()) {
    ToolbarActionViewModel* action = Action(id);
    const extensions::Extension* extension = registry->enabled_extensions().GetByID(id);
    if (!action || !extension) {
      continue;
    }
    if (!icons_.contains(id)) {
      icons_[id] = action->RegisterIconUpdateObserver(base::BindRepeating(&Extensions::Changed, weak_factory_.GetWeakPtr()));
    }
    base::DictValue row;
    row.Set("id", id);
    row.Set("name", extension->name());
    row.Set("options", extensions::OptionsPageInfo::HasOptionsPage(extension));
    row.Set("fromWebStore", extension->from_webstore());
    if (std::string icon = Picture(action->GetIcon(page, kButton)); !icon.empty()) {
      row.Set("icon", std::move(icon));
    }
    rows.Append(std::move(row));
  }
  std::string json = base::WriteJson(base::DictValue().Set("do", "extensions").Set("extensions", std::move(rows))).value_or("");
  if (json != told_) {
    told_ = json;
    ShellLibrary::Get().Send(view->window(), json);
  }
}

void Extensions::OnToolbarActionAdded(const ToolbarActionsModel::ActionId& id) {
  Changed();
}
void Extensions::OnToolbarActionRemoved(const ToolbarActionsModel::ActionId& id) {
  icons_.erase(id);
  Changed();
}
void Extensions::OnToolbarActionUpdated(const ToolbarActionsModel::ActionId& id) {
  Changed();
}
void Extensions::OnToolbarModelInitialized() {
  Changed();
}
void Extensions::OnToolbarActionsModelShutdown() {
  observation_.Reset();
  icons_.clear();
  model_ = nullptr;
}

}  // namespace cra_desktop
