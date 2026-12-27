#include "cra_desktop/tab_order.h"

#include "chrome/browser/ui/tabs/tab_group_model.h"
#include "chrome/browser/ui/tabs/tab_strip_model.h"
#include "components/split_tabs/split_tab_id.h"
#include "components/tab_groups/tab_group_id.h"
#include "components/tabs/public/tab_group.h"
#include "components/tabs/public/tab_interface.h"
#include "ui/gfx/range/range.h"

namespace cra_desktop {
namespace {

using Rank = std::function<std::optional<int>(content::WebContents*)>;

// The tabs from `start` up to `end` in order: the whole tab strip's, or with `inside` that group's own.
void Arrange(TabStripModel& model, content::WebContents* blank, const Rank& rank, int start, int end, std::optional<tab_groups::TabGroupId> inside) {
  std::vector<TabUnit> units;
  std::vector<std::pair<std::optional<tab_groups::TabGroupId>, std::optional<split_tabs::SplitTabId>>> kinds;
  for (int i = start; i < end; ++i) {
    content::WebContents* page = model.GetWebContentsAt(i);
    const std::optional<tab_groups::TabGroupId> group = inside ? std::nullopt : model.GetTabGroupForTab(i);
    const std::optional<split_tabs::SplitTabId> split = group ? std::nullopt : model.GetTabAtIndex(i)->GetSplit();
    const std::optional<int> its = rank(page);
    const TabUnit unit{model.IsTabPinned(i) ? 0 : page == blank ? 1 : its ? 2 : 3, its.value_or(0), 1};
    if (!units.empty() && (group || split) && kinds.back() == std::pair(group, split)) {
      TabUnit& last = units.back();
      ++last.length;
      if (std::pair(unit.section, unit.rank) < std::pair(last.section, last.rank)) {
        last.section = unit.section;
        last.rank = unit.rank;
      }
      continue;
    }
    units.push_back(unit);
    kinds.emplace_back(group, split);
  }
  for (const TabMove& move : TabMoves(units, start)) {
    const auto& [group, split] = kinds[move.unit];
    if (group) {
      model.MoveGroupTo(*group, move.to);
    } else if (split) {
      model.MoveSplitTo(*split, move.to, model.IsTabPinned(move.from), inside);
    } else {
      model.MoveWebContentsAt(move.from, move.to, /*select_after_move=*/false, inside);
    }
  }
}

}  // namespace

void OrderTabs(TabStripModel& model, content::WebContents* blank, const Rank& rank) {
  TabGroupModel* groups = model.group_model();
  const std::vector<tab_groups::TabGroupId> ids = groups ? groups->ListTabGroups() : std::vector<tab_groups::TabGroupId>();
  // Chrome's focus mode holds its group in place, and CHECKs that nothing moves it.
  if (std::ranges::any_of(ids, [&](const auto& group) { return model.IsEphemeralTabGroup(group); })) {
    return;
  }
  Arrange(model, blank, rank, 0, model.count(), std::nullopt);
  for (const tab_groups::TabGroupId& group : ids) {
    const gfx::Range tabs = groups->GetTabGroup(group)->ListTabs();
    Arrange(model, blank, rank, static_cast<int>(tabs.start()), static_cast<int>(tabs.end()), group);
  }
}

}  // namespace cra_desktop
