// Where a dragged row lands [DesktopDrag], and what comes with it.
import numbers from "./drag.json";
import type { Row, Space } from "./host";

export type Place = "before" | "after" | "into" | "top" | "split";
/** The row under the pointer. `first`: the dragged one is the first in it. `shown`: its page is the one in the window. */
export interface Under { kind: "tab" | "split" | "folder"; index: number; open: boolean; panes: number; live: boolean; tidy: boolean; own: boolean; first: boolean; shown: boolean }
/** What the pointer carries. `at`: its place in the list of the row under it. */
export interface Carried { what: "tabs" | "rows" | "link"; count: number; at?: number; folder: boolean; tidy: boolean }

/** `share`: how far down the row the pointer is, 0 to 1. `rested`: long enough on its middle. `holds`: there a rest makes a split. `opens`: there a rest opens the row [SidebarSpring]. */
export function landing(c: Carried, row: Under, share: number, rested = false, limit = 4, cards = false): { place?: Place; holds: boolean; opens: boolean } {
  if (row.own) return { holds: false, opens: false };
  const middle = share >= 0.25 && share < 0.75, half = share < 0.5 ? "before" : "after", splits = middle && c.what === "tabs";
  let place: Place | undefined = middle && c.what === "link" ? undefined : half, holds = false;
  if (row.kind === "folder") place = middle ? "into" : share < 0.25 ? "before" : row.open ? "top" : "after";
  else if (row.kind === "split" && splits) place = row.panes + c.count <= limit ? "into" : undefined;
  else if (splits && !row.live && 1 + c.count <= limit) { holds = true; if (rested) place = "split"; }
  if (c.count === 1) {
    if (c.at !== undefined && (place === "before" && (row.index === c.at || row.index === c.at + 1) || place === "after" && (row.index + 1 === c.at || row.index === c.at))) place = undefined;
    if (row.first && place === "top") place = undefined;
  }
  const goesIn = place === "into" || place === "top";
  if (row.live && (goesIn || row.kind !== "folder" && c.at === undefined)) place = undefined;
  if (cards && goesIn && row.kind === "folder" && (c.tidy || row.tidy && c.folder)) place = undefined;
  return { place, holds, opens: middle && (row.kind === "folder" ? !row.open && (place === "into" || c.what === "link") : !row.shown && c.what === "link") };
}

/** [DragAutoscroller] Points a second, near the ends of a list. */
export const band = 48, fastest = 900;
export const scrolls = (y: number, top: number, bottom: number) => (y < top || y > bottom ? 0 : y - top < band ? -fastest * (1 - (y - top) / band) : bottom - y < band ? fastest * (1 - (bottom - y) / band) : 0);

/** [SidebarEdgeDrag.direction] The side of the sidebar the pointer is at: the next space, the one before, or neither. */
export function edge(x: number, y: number, box: { left: number; right: number; top: number; bottom: number }): 1 | -1 | undefined {
  const { inner, outer } = numbers.edge;
  if (box.right <= box.left || y < box.top || y > box.bottom) return undefined;
  if (x >= box.right - inner && x <= box.right + outer) return 1;
  if (x <= box.left + inner && x >= box.left - outer) return -1;
}

// Between Cra's windows only the types' names of a drag are told while it is on its way: the row's id is in one.
const rowType = "application/x-cra-row.";
export const markRow = (data: DataTransfer, id: string) => data.setData(rowType + id.toLowerCase(), "");
export const rowFrom = (data: DataTransfer | null) => [...(data?.types ?? [])].find((t) => t.startsWith(rowType))?.slice(rowType.length).toUpperCase();
/** A link, a text or a file from a page or another program. */
export const isOutside = (data: DataTransfer | null) => !rowFrom(data) && [...(data?.types ?? [])].some((t) => t === "text/uri-list" || t === "text/plain" || t === "Files");

/** What was let go, for the shell to make a tab of [SidebarLinkDrop]: an address with the words it was under, a file, a text. */
export function dropped(data: DataTransfer): { url?: string; name?: string; text?: string } | "files" | undefined {
  const url = data.getData("text/uri-list").split(/\r?\n/).find((l) => l && !l.startsWith("#")), text = data.getData("text/plain");
  if (url && !url.startsWith("file:")) {
    const links = new DOMParser().parseFromString(data.getData("text/html"), "text/html").querySelectorAll("a[href]"), name = links.length === 1 ? links[0]!.textContent?.trim() : "";
    return { url, ...(name ? { name } : {}) };
  }
  if ([...data.types].includes("Files")) return "files";
  return text ? { text } : undefined;
}

/** SpaceListView.dropSection: the part of `space` a row from the list `from` goes to in `to`, when it isn't its own. */
export function changes(space: Pick<Space, "pinned" | "pinnedList">, from?: string, to?: string): "pinned" | "today" | undefined {
  if (!to) return;
  const within = (rows: Row[], list: string): boolean => rows.some((r) => r.id === list || within(r.children, list));
  const part = (list?: string) => (list && (list === space.pinnedList || within(space.pinned, list)) ? "pinned" : "today");
  return part(to) === part(from) ? undefined : part(to);
}
