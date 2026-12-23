// What a click on a row does (CraCore's SidebarRowPress, ToggleRowClick, SpaceHeaderLook and FavoriteClick), Ctrl for ⌘.
import type { Command, Row, Space } from "./host";

type Send = (c: Command) => void;
/** What every row needs to know of the window: the rows picked, whether a page is open to split with, folders as cards. */
export const hand = $state<{ picks: string[]; canSplit: boolean; cards: boolean; /** Close Tab's, for its button's help. */ closeKeys?: string }>({ picks: [], canSplit: false, cards: false });

export function clickTab(e: MouseEvent, row: Row, open: boolean, send: Send): void {
  if (e.ctrlKey || e.shiftKey) return send({ do: "picks", id: row.id, title: "pick", on: e.shiftKey });
  if (row.opensInToday && !e.altKey) return send({ do: "selectTab", id: row.id, title: "row" });
  if (e.detail === 2) return send({ do: "act", id: row.id, title: "rename" });
  if (e.altKey && !open && hand.canSplit) return send({ do: "act", id: row.id, title: "openInSplit" });
  send({ do: "selectTab", id: row.id });
}

export function clickFavorite(e: MouseEvent, row: Row, send: Send): void {
  if (e.ctrlKey && !e.shiftKey && !e.altKey) return send({ do: "act", id: row.id, title: "separateFavorite" });
  if (e.detail === 2 && row.away) return send({ do: "act", id: row.id, title: "backToPinned" });
  send({ do: "selectTab", id: row.id });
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
