// Where a dragged row lands: over the top or bottom part of a row it goes beside it, over a folder's middle inside it.
import type { Row, Space } from "./host";

export interface Spot { list: string; index: number; into?: boolean }

/** Resting this long on a row's middle makes a split of the two (CraCore's SidebarSplitHold). */
export const splitHold = 200;
export const onMiddle = (share: number) => share >= 0.25 && share <= 0.75;

/** `share`: how far down the row the pointer is, 0 to 1. `index`: the row's place in `list`. Under an `open` folder's name is
    the top of what it holds. */
export function spot(list: string, index: number, share: number, folder?: string, open = false): Spot {
  if (folder && open && share >= 0.75) return { list: folder, index: 0 };
  if (folder && share > 0.25 && share < 0.75) return { list: folder, index: 0, into: true };
  return { list, index: share < 0.5 ? index : index + 1 };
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
