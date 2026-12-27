// What a click on a row does (CraCore's SidebarRowPress, ToggleRowClick, SpaceHeaderLook and FavoriteClick), Ctrl for ⌘.
import type { Command, Row, Space } from "./host";

type Send = (c: Command) => void;
/** What every row needs to know of the window: the rows picked, whether a tab with a page is open to split with, folders as cards. */
export const hand = $state<{ picks: string[]; canSplit: boolean; cards: boolean; /** Panes a split holds. */ most: number; /** The split on screen's. */ panes: string[]; /** Close Tab's, for its button's help. */ closeKeys?: string }>({ picks: [], canSplit: false, cards: false, most: 4, panes: [] });

let pressed: string | undefined;
/** [SidebarRowPress.selectsOnPress] A plain press opens the tab, before it is let go or dragged; a drag of picks, or one meant for
    the split on screen, leaves the page where it is. */
export function pressTab(e: MouseEvent, row: Row, send: Send): void {
  pressed = undefined;
  if (e.button || e.detail !== 1 || e.ctrlKey || e.shiftKey || e.altKey || e.metaKey || row.opensInToday || hand.picks.length > 1 && hand.picks.includes(row.id) || hand.panes.length && !hand.panes.includes(row.id)) return;
  pressed = row.id;
  send({ do: "selectTab", id: row.id, title: "press" });
}

export function clickTab(e: MouseEvent, row: Row, open: boolean, send: Send): void {
  const done = pressed === row.id && e.detail === 1;
  pressed = undefined;
  if (done) return;
  if (e.ctrlKey || e.shiftKey) return send({ do: "picks", id: row.id, title: "pick", on: e.shiftKey });
  if (row.opensInToday && !e.altKey) return send({ do: "selectTab", id: row.id, title: "row" });
  if (e.detail === 2) return send({ do: "act", id: row.id, title: "rename" });
  if (e.altKey && !open && hand.canSplit) return send({ do: "act", id: row.id, title: "openInSplit" });
  send({ do: "selectTab", id: row.id });
}

/** `lent`: it lives in another window, and opens as a tab of this one. `open`: its page is the one in the window. */
export function clickFavorite(e: MouseEvent, row: Row, send: Send, lent = false, open = false): void {
  if (!lent && e.ctrlKey && !e.shiftKey && !e.altKey) return send({ do: "act", id: row.id, title: "separateFavorite" });
  // The pane whose cell it is [FavoriteTileView.cell(at:)].
  const pane = row.split && (e.target as Element | null)?.closest<HTMLElement>("[data-pane]")?.dataset.pane;
  if (!lent && e.altKey && !e.ctrlKey && !e.shiftKey && !e.metaKey && !open && hand.canSplit) {
    // The second of two quick ones leaves the split the first one made.
    if (e.detail < 2) send({ do: "act", id: pane || row.id, title: "openInSplit" });
    return;
  }
  if (!lent && e.detail === 2 && row.away) return send({ do: "act", id: row.id, title: "backToPinned" });
  send({ do: "selectTab", id: pane || row.id });
}

/** [ToggleRowClick.renameWindow] */
export const renameWindow = 250;
let last: { id: string; at: number } | undefined;
/** The second click on a name, soon after one that toggled: that one is undone, and the name is a field. */
function again(id: string, now = performance.now()): boolean {
  const twice = last?.id === id && now - last.at <= renameWindow;
  last = twice ? undefined : { id, at: now };
  return twice;
}

export function clickFolder(e: MouseEvent, row: Row, send: Send): void {
  // Arc's Tidy Tabs header is only a name.
  if (row.kind === "tabs" && !hand.cards) return;
  if (e.ctrlKey || e.shiftKey) return send({ do: "picks", id: row.id, title: "pick", on: e.shiftKey });
  const name = !!(e.target as Element).closest?.(".title"), rename = again(name ? row.id : "") && name;
  send({ do: "toggleFolder", id: row.id });
  if (rename && row.kind !== "tabs") send({ do: "act", id: row.id, title: "rename" });
}

export function clickHeader(space: Space, send: Send): void {
  if (!space.pinned.length) return send({ do: "act", id: space.id, title: "rename" });
  const rename = again(space.id);
  send({ do: "act", id: space.id, title: "togglePinned" });
  if (rename) send({ do: "act", id: space.id, title: "rename" });
}
