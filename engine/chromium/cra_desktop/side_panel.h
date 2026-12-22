// An extension's side panels in a window of Cra's (chrome.sidePanel): Chrome's own is in a toolbar nobody sees, and a page of
// another profile has none here. What an extension asks for goes to the shell (Shell+SidePanel.swift), which says which pages
// are kept; the interface draws the card, and the page goes where it says.
#ifndef CRA_DESKTOP_SIDE_PANEL_H_
#define CRA_DESKTOP_SIDE_PANEL_H_

#include <map>
#include <memory>
#include <optional>
#include <string>

#include "base/memory/raw_ptr.h"
#include "base/memory/raw_ref.h"
#include "base/values.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/rounded_corners_f.h"

class ExtensionViewViews;

namespace cra_desktop {

class CraView;

// Takes Chrome's requests (extensions::side_panel_util, patches/extension-side-panels.patch).
void InstallSidePanels();

class SidePanels {
 public:
  explicit SidePanels(CraView& window);
  ~SidePanels();

  // The shell's `sidePanel` and `sidePanels`: opens and closes their pages.
  void Read(const base::DictValue& state);
  // Where the interface wants the one on screen; nothing while there is none, or no room.
  void Place(std::optional<gfx::Rect> at, const gfx::RoundedCornersF& corners);
  // A window kept out of sight for another profile's pages goes, or this one does: so do its panels' pages.
  void Clear();

  // The page on screen, in the window.
  ExtensionViewViews* shown() const;
  const std::optional<gfx::Rect>& place() const { return place_; }

 private:
  class Panel;

  const raw_ref<CraView> window_;
  // By the shell's key.
  std::map<std::string, std::unique_ptr<Panel>> panels_;
  std::string shown_;
  std::optional<gfx::Rect> place_;
  gfx::RoundedCornersF corners_;
};

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_SIDE_PANEL_H_
