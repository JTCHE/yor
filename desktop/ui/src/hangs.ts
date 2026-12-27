// What hangs from the sidebar while the pointer rests on it: Arc's help bubbles [ArcTooltipController], and a tab's card
// [TabHoverCardController]. Each control says what it is; Tips.svelte and TabCard.svelte listen.
import type { Attachment } from "svelte/attachments";
import type { Row } from "./host";
import measures from "./hangs.json";
import { t } from "./l10n";

export { measures };
export interface Tip {
  /** None: what is around it speaks. */ text: string;
  /** As menus write them: "Ctrl+1". */ keys?: string;
  /** A space's profile. */ badge?: string;
  /** By the pointer, off the control's corner, over its middle, or on its right [ArcTooltipPlacement]. */ at?: "pointer" | "corner" | "above" | "trailing";
  /** How long the pointer rests, when it isn't `idle`. */ ms?: number;
  /** A closed folder that has a preview. */ folder?: string;
  /** A favorite or a pinned tab whose site has a card. */ site?: string;
  /** A tab's row. */ tab?: Row; pinned?: boolean;
}
const tips = new WeakMap<Element, () => Tip>();
export const tip = (of: () => Tip): Attachment => (node) => { tips.set(node, of); return () => { tips.delete(node); }; };

/** What the control under the pointer says in its `title`, which the system would show in a bubble of its own: it is taken from it
    until `untitled` runs. "Back (Ctrl+[)" is its words, then its keys. */
export function titled(target: EventTarget | null): { node: Element; tip: Tip; untitled: () => void } | undefined {
  const node = target instanceof Element ? target.closest("[title]") : null, title = node?.getAttribute("title");
  if (!node || !title) return undefined;
  node.removeAttribute("title");
  const [, text = title, keys] = title.match(/^(.*\S) \(((?:(?:Ctrl|Alt|Shift|Win|Super)\+)+\S+|F\d+)\)$/) ?? [];
  const mine: Tip = { text, keys };
  tips.set(node, () => mine);
  return { node, tip: mine, untitled: () => { if (tips.get(node)?.() === mine) tips.delete(node); if (!node.hasAttribute("title")) node.setAttribute("title", title); } };
}

/** The smallest control under the pointer that has something to say, or the tab's row it is in. */
export function under(target: EventTarget | null, wanted: (t: Tip) => boolean): { node: Element; tip: Tip } | undefined {
  for (let node = target instanceof Element ? target : null; node; node = node.parentElement) {
    const tip = tips.get(node)?.();
    if (tip && wanted(tip)) return { node, tip };
  }
  return undefined;
}

/** [ArcTooltipController] how long the pointer rests, and how soon after one the next needs no rest. */
export const idle = 1600, warm = 500, fades = 60;
/** How long a space's icon waits [SpaceCellView]. */
export const spaceIdle = 550;

interface Box { x: number; y: number; width: number; height: number }
/** Where a bubble goes, inside the window by 4: over the pointer when there is no room under it. */
export function placed(at: Tip["at"], box: Box, pointer: { x: number; y: number }, size: { w: number; h: number }, room: { w: number; h: number }): { x: number; y: number; over: boolean; /** Its corner on what it names is nearly square [TooltipCorner]. */ points: boolean } {
  const mid = { x: box.x + box.width / 2, y: box.y + box.height / 2 }, by = at === "pointer" ? pointer : mid;
  let { x, y } = at === "above" ? { x: mid.x - size.w / 2, y: mid.y - 19.75 - size.h } : at === "trailing" ? { x: mid.x + 19.5, y: mid.y - size.h / 2 }
    : at === "pointer" ? { x: pointer.x + 13, y: pointer.y + 14 } : { x: mid.x + 8, y: mid.y + 7 };
  const hung = x;
  x = Math.max(4, Math.min(x, room.w - size.w - 4));
  const over = y + size.h > room.h - 4;
  if (over) y = by.y - 7 - size.h;
  return { x, y, over, points: at === "pointer" || (at === "corner" && x === hung) };
}

/** The caps of "Ctrl+Shift++": the last plus is a key. */
export const caps = (keys?: string) => (keys ? keys.replace(/\+\+$/, "+plus").split("+").map((k) => (k === "plus" ? "+" : k)) : []);

/** [TooltipKeys] how long a tip stays, every cap down, after its shortcut, and the fade that follows. */
export const fired = { stay: 200, fade: 200 };
/** Which caps are down: those of the modifiers held (1 Ctrl, 2 Alt, 4 Shift), or all once the shortcut is typed. */
export function capsDown(keys: string, now?: { held: number; fired?: boolean }): boolean[] {
  const names = [t("Ctrl"), t("Alt"), t("Shift")];
  return caps(keys).map((cap, i, all) => !!now && (!!now.fired || (i < all.length - 1 && !!(now.held & [1, 2, 4][names.indexOf(cap)]!))));
}

/** [TabTooltip.renameHint] one tab a window says it can be renamed, the first with no name of its own whose bubble showed. */
export function renameHint(id: string, renamed: boolean, hinted?: string): { shows: boolean; hinted?: string } {
  if (renamed) return { shows: false, hinted: hinted === id ? undefined : hinted };
  return hinted === undefined || hinted === id ? { shows: true, hinted: id } : { shows: false, hinted };
}

/** [TabHoverCard.cardTop] beside its row's middle, 18 inside the window. */
export const cardTop = (rowMid: number, height: number, tall: number) => Math.min(Math.max(rowMid - height / 2, 18), tall - 18 - height);
/** [LittleAddress.host] */
export function site(url = ""): string | undefined {
  try { const u = new URL(url); return /^https?:$/.test(u.protocol) && u.hostname ? u.hostname.replace(/^www\./, "") : undefined; } catch { return undefined; }
}
/** [SidebarJumpPill] past which edge of the list a row is, wholly. */
export const past = (row: { top: number; bottom: number }, list: { top: number; bottom: number }): "top" | "bottom" | undefined =>
  list.bottom <= list.top ? undefined : row.bottom <= list.top ? "top" : row.top >= list.bottom ? "bottom" : undefined;
