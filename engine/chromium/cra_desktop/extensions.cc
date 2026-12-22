#include "cra_desktop/extensions.h"

#include <optional>
#include <utility>
#include <vector>

#include "base/base64.h"
#include "base/functional/bind.h"
#include "base/json/json_writer.h"
#include "base/logging.h"
#include "base/strings/string_number_conversions.h"
#include "base/strings/utf_string_conversions.h"
#include "base/task/sequenced_task_runner.h"
#include "base/values.h"
#include "chrome/browser/extensions/extension_context_menu_model.h"
#include "chrome/browser/extensions/menu_manager.h"
#include "extensions/browser/permissions/site_permissions_helper.h"
#include "chrome/browser/profiles/profile.h"
#include "chrome/browser/ui/browser_window/public/browser_window_interface.h"
#include "chrome/browser/ui/extensions/extensions_container.h"
#include "chrome/browser/ui/tabs/tab_strip_model.h"
#include "chrome/browser/ui/toolbar/toolbar_action_view_model.h"
#include "components/url_formatter/url_formatter.h"
#include "content/public/browser/context_menu_params.h"
#include "content/public/browser/web_contents.h"
#include "cra_desktop/cra_view.h"
#include "cra_desktop/shell_library.h"
#include "extensions/browser/extension_registrar.h"
#include "extensions/browser/extension_registry.h"
#include "extensions/browser/permissions_manager.h"
#include "extensions/browser/uninstall_reason.h"
#include "extensions/common/api/extension_action/action_info.h"
#include "extensions/common/extension.h"
#include "extensions/common/manifest_handlers/options_page_info.h"
#include "ui/base/models/image_model.h"
#include "ui/gfx/codec/png_codec.h"
#include "ui/gfx/geometry/size.h"
#include "ui/gfx/image/image_skia.h"
#include "ui/gfx/image/image_skia_rep.h"
#include "url/gurl.h"
#include "url/origin.h"

namespace cra_desktop {
namespace {

// Chrome's own button: the 16 px icon in its middle and the badge over its foot. Drawn twice as fine.
using extensions::MenuItem;

constexpr gfx::Size kButton(28, 28);

std::string Picture(const ui::ImageModel& icon) {
  return icon.IsEmpty() || !icon.IsImage() ? "" : PictureOf(icon.GetImage().AsImageSkia());
}

// The extension's own rows in its menu (chrome.contextMenus for its button), as Chrome's ContextMenuMatcher picks them.
std::string ItemID(const MenuItem* item) {
  return item->id().string_uid.empty() ? base::NumberToString(item->id().uid) : "s" + item->id().string_uid;
}
bool FitsAction(const extensions::Extension& extension, const MenuItem* item) {
  const MenuItem::ContextList contexts = item->contexts();
  if (contexts.Contains(MenuItem::ALL)) {
    return true;
  }
  const extensions::ActionInfo* action = extensions::ActionInfo::GetExtensionActionInfo(&extension);
  return action && contexts.Contains(action->type == extensions::ActionInfo::Type::kAction    ? MenuItem::ACTION
                           : action->type == extensions::ActionInfo::Type::kBrowser ? MenuItem::BROWSER_ACTION
                                                                                    : MenuItem::PAGE_ACTION);
}
base::ListValue Rows(const MenuItem::OwnedList& items, const extensions::Extension* top) {
  base::ListValue rows;
  for (const std::unique_ptr<MenuItem>& item : items) {
    if (!item->visible() || (top && !FitsAction(*top, item.get()))) {
      continue;
    }
    base::DictValue row;
    if (item->type() != MenuItem::SEPARATOR) {
      row.Set("id", ItemID(item.get()));
      row.Set("title", item->title());
      if (!item->enabled()) {
        row.Set("off", true);
      }
      if (item->checked()) {
        row.Set("on", true);
      }
      if (!item->children().empty()) {
        row.Set("under", Rows(item->children(), nullptr));
      }
    }
    rows.Append(std::move(row));
  }
  return rows;
}
MenuItem* Find(const MenuItem::OwnedList& items, const std::string& id) {
  for (const std::unique_ptr<MenuItem>& item : items) {
    if (ItemID(item.get()) == id) {
      return item.get();
    }
    if (MenuItem* under = Find(item->children(), id)) {
      return under;
    }
  }
  return nullptr;
}
const MenuItem::OwnedList* ItemsOf(content::WebContents* page, const extensions::Extension& extension) {
  return extensions::MenuManager::Get(page->GetBrowserContext())->MenuItems(MenuItem::ExtensionKey(extension.id()));
}
void RunItem(content::WebContents* page, const extensions::Extension& extension, const std::string& id) {
  const MenuItem::OwnedList* items = ItemsOf(page, extension);
  MenuItem* item = items ? Find(*items, id) : nullptr;
  if (item && item->enabled()) {
    extensions::MenuManager::Get(page->GetBrowserContext())->ExecuteCommand(page->GetBrowserContext(), page, nullptr, content::ContextMenuParams(), item->id());
  }
}

// Its site access on the page, as Chrome's menu for it says (ExtensionContextMenuModel::CreatePageAccessItems).
using Access = extensions::PermissionsManager::UserSiteAccess;
constexpr std::pair<Access, const char*> kAccesses[] = {{Access::kOnClick, "onClick"}, {Access::kOnSite, "onSite"}, {Access::kOnAllSites, "onAllSites"}};

std::optional<base::DictValue> AccessOf(content::WebContents* page, const extensions::Extension& extension) {
  auto* permissions = extensions::PermissionsManager::Get(page->GetBrowserContext());
  const GURL& url = page->GetLastCommittedURL();
  if (!permissions->CanAffectExtension(extension) && !permissions->HasActiveTabAndCanAccess(extension, url)) {
    return std::nullopt;
  }
  if (!permissions->CanUserSelectSiteAccess(extension, url, Access::kOnClick)) {
    return base::DictValue().Set("cantAccess", true);
  }
  base::DictValue out;
  base::ListValue enabled;
  const Access current = permissions->GetUserSiteAccess(extension, url);
  for (const auto& [access, name] : kAccesses) {
    if (permissions->CanUserSelectSiteAccess(extension, url, access)) {
      enabled.Append(name);
    }
    if (access == current) {
      out.Set("current", name);
    }
  }
  out.Set("site", base::UTF16ToUTF8(url_formatter::IDNToUnicode(url_formatter::StripWWW(url.GetHost()))));
  out.Set("enabled", std::move(enabled));
  return out;
}
void SetAccess(content::WebContents* page, const extensions::Extension& extension, const std::string& to) {
  auto* permissions = extensions::PermissionsManager::Get(page->GetBrowserContext());
  const GURL& url = page->GetLastCommittedURL();
  for (const auto& [access, name] : kAccesses) {
    // UpdateSiteAccess CHECKs both.
    if (to == name && permissions->CanAffectExtension(extension) && permissions->CanUserSelectSiteAccess(extension, url, access)) {
      extensions::SitePermissionsHelper(page->GetBrowserContext()).UpdateSiteAccess(extension, page, access, url::Origin::Create(url));
    }
  }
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

bool Extensions::Run(const std::string& verb, const std::string* id, const std::string* what) {
  using Menu = extensions::ExtensionContextMenuModel;
  if (verb == "extensionItem" || verb == "extensionAccess") {
    content::WebContents* page = browser_->GetTabStripModel()->GetActiveWebContents();
    const extensions::Extension* extension = id ? extensions::ExtensionRegistry::Get(browser_->GetProfile())->enabled_extensions().GetByID(*id) : nullptr;
    if (page && extension && what) {
      verb == "extensionItem" ? RunItem(page, *extension, *what) : SetAccess(page, *extension, *what);
      // A check mark, or the access, has changed.
      Changed();
    }
    return true;
  }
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

std::string Extensions::Icon(const std::string& id) {
  ToolbarActionViewModel* action = Action(id);
  // The 16 px of the icon alone.
  return action ? Picture(action->GetIcon(browser_->GetTabStripModel()->GetActiveWebContents(), gfx::Size(16, 16))) : "";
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
    if (page) {
      if (const MenuItem::OwnedList* items = ItemsOf(page, *extension)) {
        if (base::ListValue own = Rows(*items, extension); !own.empty()) {
          row.Set("items", std::move(own));
        }
      }
      if (std::optional<base::DictValue> access = AccessOf(page, *extension)) {
        row.Set("access", std::move(*access));
      }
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
