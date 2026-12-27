// "Open folders on cards" has Dia's drag [SidebarDragGap]: the dragged rows leave the list, and a gap opens where they will land.
// The place is found on the rows at rest, so a pointer that keeps still keeps it while they move apart. Heights are in the list, y down.
import numbers from "./drag.json";
import type { Over } from "./drag.svelte";

/** A row of the list at rest; `depth`: none, it is on no folder's card. `box`: Drop to Pin, which is the room itself. */
export interface Rest { id?: string; depth?: number; box?: boolean }
export interface Gap { before: number; depth: number; /** The closed folder that grows round it. */ opens?: number; box?: boolean }
/** An open folder's card: its rows, and where it is drawn. */
export interface Card { first: number; last: number; level: number; folder: string; top: number; bottom: number }

/** A row and those in it: where they end. */
export function end(rows: Rest[], i: number): number {
  const depth = rows[i]!.depth;
  let to = i + 1;
  if (depth !== undefined) while (to < rows.length && (rows[to]!.depth ?? -1) > depth) to++;
  return to;
}
export function lifted(ids: ReadonlySet<string>, rows: Rest[]): number[] {
  const out: number[] = [];
  for (let i = 0; i < rows.length;) {
    if (!rows[i]!.id || !ids.has(rows[i]!.id!)) { i++; continue; }
    const to = end(rows, i);
    while (i < to) out.push(i++);
  }
  return out;
}
/** `start`: where the first row of a list with none goes. */
export function gapAt(over: Pick<Over, "row" | "at" | "index">, rows: Rest[], open: boolean, last?: string, start?: number): Gap | undefined {
  const i = rows.findIndex((r) => r.id === (over.row === "end" ? last : over.row)), depth = rows[i]?.depth ?? 0;
  if (i < 0) return start === undefined ? undefined : { before: start, depth: 0, ...(rows[start]?.box ? { box: true } : {}) };
  if (over.at === "into" || over.at === "top") return { before: i + 1, depth: depth + 1, ...(open ? {} : { opens: i }) };
  return { before: over.at === "before" || over.row === "end" && !over.index ? i : end(rows, i), depth };
}
/** The list as it is drawn: the rows' places at rest, null for the gap. */
export function drawn(count: number, gone: number[], gap: Gap): (number | null)[] {
  const away = new Set(gone), out: (number | null)[] = [];
  let opened = !!gap.box;
  for (let i = 0; i < count; i++) if (!away.has(i)) {
    if (!opened && i >= gap.before) opened = !!out.push(null);
    out.push(i);
  }
  if (!opened) out.push(null);
  return out;
}

const cards = numbers.cards;
/** Between two open folders' cards: the lower one, which it goes before. `gap`: where it is drawn; `restTop`: a card's at rest. */
export function between(y: number, all: Card[], gap: number | undefined, group: boolean, restTop: (folder: string) => number | undefined): string | undefined {
  const before = new Map<number, Card>();
  for (const card of all) {
    const above = before.get(card.level);
    before.set(card.level, card);
    if (!above) continue;
    const open = card.first === above.last + 2 && gap === above.last + 1;
    if (card.first !== above.last + 1 && !open) continue;
    let from = above.bottom, to = card.top;
    const rest = restTop(card.folder);
    if (open && rest !== undefined && rest > card.top) [from, to] = [from + cards.above, Math.min(rest, card.top + cards.between)];
    else if (open) to -= group ? cards.belowGroup : cards.below;
    if (y >= from && y < to) return card.folder;
  }
}
/** On an open folder's card as it is drawn, and not in it yet: in at the end nearer the pointer. */
export function keep(y: number, all: Card[], inside: (folder: string) => boolean): { folder: string; end: "top" | "bottom" } | undefined {
  let on: Card | undefined;
  for (const card of all) if (card.bottom > card.top && y >= card.top && y < card.bottom && card.level >= (on?.level ?? 0)) on = card;
  if (on && !inside(on.folder)) return { folder: on.folder, end: y - on.top < on.bottom - y ? "top" : "bottom" };
}
