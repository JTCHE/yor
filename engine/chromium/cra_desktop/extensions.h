// The profile's extensions for the Site Control Center (desktop/shell/Shell+SiteControls.swift): each one's button as it
// is on the shown page, and what the shell wants done with one.
#ifndef CRA_DESKTOP_EXTENSIONS_H_
#define CRA_DESKTOP_EXTENSIONS_H_

#include <map>
#include <string>

#include "base/callback_list.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/weak_ptr.h"
#include "base/scoped_observation.h"
#include "base/values.h"
#include "chrome/browser/ui/toolbar/toolbar_actions_model.h"

class BrowserWindowInterface;
class ToolbarActionViewModel;

namespace gfx {
class ImageSkia;
}

namespace cra_desktop {

// A picture drawn twice as fine, as a PNG in base64; "" for none.
std::string PictureOf(const gfx::ImageSkia& image);

class Extensions : public ToolbarActionsModel::Observer {
 public:
  explicit Extensions(BrowserWindowInterface* browser);
  ~Extensions() override;

  // One of the shell's orders on the extension `id`; `what`: a row of its own in its menu (extensionItem), or onClick, onSite or
  // onAllSites (extensionAccess). False for any other order.
  bool Run(const std::string& verb, const std::string* id, const std::string* what = nullptr);

  // Tells the shell soon, and once for all that changes until then: an extension, or the shown page.
  void Changed();

  // The window shows a page of this browser's again: the shell has another profile's until told.
  void Show();

  // Whether the popup now opening is for a click in the Site Control Center, not a shortcut or the extension's own doing.
  bool TakeClicked();
  // Its button, a PNG in base64, "" when it has none.
  std::string Icon(const std::string& id);

  void OnToolbarActionAdded(const ToolbarActionsModel::ActionId& id) override;
  void OnToolbarActionRemoved(const ToolbarActionsModel::ActionId& id) override;
  void OnToolbarActionUpdated(const ToolbarActionsModel::ActionId& id) override;
  void OnToolbarModelInitialized() override;
  void OnToolbarPinnedActionsChanged() override {}
  void OnToolbarActionsModelShutdown() override;

 private:
  ToolbarActionViewModel* Action(const std::string& id);
  void Tell();

  const raw_ptr<BrowserWindowInterface> browser_;
  raw_ptr<ToolbarActionsModel> model_;
  // Icons are read from disk after they are first asked for.
  std::map<std::string, base::CallbackListSubscription> icons_;
  std::string told_;
  bool clicked_ = false;
  bool telling_ = false;
  base::ScopedObservation<ToolbarActionsModel, ToolbarActionsModel::Observer> observation_{this};
  base::WeakPtrFactory<Extensions> weak_factory_{this};
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_EXTENSIONS_H_
