// Cra's hook into chrome/browser/ui/views/extensions/extension_popup.cc: the window drawn round an extension's popup.
#ifndef CRA_DESKTOP_POPUP_HOOK_H_
#define CRA_DESKTOP_POPUP_HOOK_H_

#include <memory>
#include <string>

#include "ui/gfx/geometry/insets.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/rounded_corners_f.h"

class BrowserWindowInterface;
namespace views {
class BubbleDialogDelegateView;
}

namespace cra_desktop {

class PopupFrame {
 public:
  virtual ~PopupFrame() = default;
  // The room round the page, in the popup's view.
  virtual gfx::Insets insets() const = 0;
  virtual gfx::RoundedCornersF page_corners() const = 0;
  // The popup has its window.
  virtual void Added() = 0;
  // The popup's view has another size.
  virtual void Layout() = 0;
  // It is closed because the keys went to another window.
  virtual void LostFocus() = 0;
  // Where its window goes, `opens` being Chrome's place for it, shadow and all.
  virtual gfx::Rect Place(const gfx::Rect& opens) = 0;
};

// For the popup of `extension` over a window of Cra's; null for any other window. `popup` outlives it.
inline std::unique_ptr<PopupFrame> (*g_popup_frame)(BrowserWindowInterface* browser, const std::string& extension,
                                                    views::BubbleDialogDelegateView* popup) = nullptr;

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_POPUP_HOOK_H_
