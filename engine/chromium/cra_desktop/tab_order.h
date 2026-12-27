// The order extensions see the tabs in (chrome.tabs.query, tab.index): the sidebar's, which the shell says with `orderPages`
// (Shell+ExtensionTabs.swift, bridge.mm's OrderPages, #2862).

#ifndef CRA_DESKTOP_TAB_ORDER_H_
#define CRA_DESKTOP_TAB_ORDER_H_

#include <algorithm>
#include <cstddef>
#include <functional>
#include <iterator>
#include <numeric>
#include <optional>
#include <set>
#include <string>
#include <utility>
#include <vector>

class TabStripModel;

namespace content {
class WebContents;
}

namespace cra_desktop {

// What moves as one: a tab, a split or a group, and where it goes.
struct TabUnit {
  // Tabs an extension pinned are first in a tab strip, then the blank page, then the ranked, then the others.
  int section;
  int rank;
  int length;
};

// The unit `unit`, whose first tab is at `from`, goes to `to`, counted without it.
struct TabMove {
  size_t unit;
  int from, to;
  bool operator==(const TabMove&) const = default;
};

// As few moves as put `units`, whose first tab is at `start`, in order, one after the other.
inline std::vector<TabMove> TabMoves(const std::vector<TabUnit>& units, int start) {
  // `order`: the units, by where they are now, as they should come.
  std::vector<size_t> order(units.size());
  std::iota(order.begin(), order.end(), size_t{0});
  std::ranges::stable_sort(order, {}, [&units](size_t unit) { return std::pair(units[unit].section, units[unit].rank); });
  if (std::ranges::is_sorted(order)) {
    return {};
  }
  // The longest run of units already in order among themselves stays; each other one moves once.
  std::vector<size_t> tails;  // places in `order`, the last of the best run of each length
  std::vector<std::optional<size_t>> before(order.size());
  for (size_t i = 0; i < order.size(); ++i) {
    const auto tail = std::ranges::lower_bound(tails, order[i], {}, [&order](size_t place) { return order[place]; });
    if (tail != tails.begin()) {
      before[i] = *std::prev(tail);
    }
    if (tail == tails.end()) {
      tails.push_back(i);
    } else {
      *tail = i;
    }
  }
  std::set<size_t> staying;
  for (std::optional<size_t> i = tails.back(); i; i = before[*i]) {
    staying.insert(order[*i]);
  }
  // `now`: the units as they are, through the moves. A moved unit goes right after the one it follows, so it always
  // lands between two units, never inside a group or a split.
  std::vector<size_t> now(units.size());
  std::iota(now.begin(), now.end(), size_t{0});
  const auto place = [&](std::vector<size_t>::iterator until) {
    return std::accumulate(now.begin(), until, start, [&units](int sum, size_t unit) { return sum + units[unit].length; });
  };
  std::vector<TabMove> moves;
  for (size_t i = 0; i < order.size(); ++i) {
    if (staying.contains(order[i])) {
      continue;
    }
    const auto at = std::ranges::find(now, order[i]);
    const int from = place(at);
    now.erase(at);
    const auto target = i == 0 ? now.begin() : std::next(std::ranges::find(now, order[i - 1]));
    const int to = place(target);
    now.insert(target, order[i]);
    if (from != to) {
      moves.push_back({order[i], from, to});
    }
  }
  return moves;
}

// Puts the tabs of `model` in the order of `rank` (none for a page the shell didn't name), as extensions hear of each move.
void OrderTabs(TabStripModel& model, content::WebContents* blank, const std::function<std::optional<int>(content::WebContents*)>& rank);

}  // namespace cra_desktop

#endif  // CRA_DESKTOP_TAB_ORDER_H_
