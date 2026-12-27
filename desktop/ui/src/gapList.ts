// The rows of a list as they stand at rest and as Dia's gap moves them [SpaceListView.openGap]: nothing is laid out anew, each is only
// moved, so where it is at rest is still what the page says.
import numbers from "./drag.json";
import type { drag } from "./drag.svelte";
import { drawn, gapAt, lifted, type Card, type Gap, type Rest } from "./gap";

interface Spot extends Rest { node: HTMLElement; x: number; y: number; width: number; height: number; /** To the next. */ space: number; /** Its card, when it is an open folder's. */ card?: { node: HTMLElement; y: number; height: number; space: number; box: HTMLElement } }
type Dragged = Pick<typeof drag, "own" | "rows" | "over">;
interface Laid { spots: Spot[]; hits: { y: number; height: number }[]; cards: Card[]; /** The gap's place as drawn. */ gap?: number; /** Where rows of its level start and how wide they are. */ level?: { x: number; width: number } }

const laid = new WeakMap<HTMLElement, Laid>();
const space = (e: HTMLElement) => parseFloat(getComputedStyle(e).marginBottom) || 0;
function at(node: HTMLElement, list: HTMLElement) {
  let x = 0, y = 0;
  for (let e: HTMLElement | null = node; e && e !== list; e = e.offsetParent as HTMLElement | null) { x += e.offsetLeft; y += e.offsetTop; }
  return { x, y, width: node.offsetWidth, height: node.offsetHeight };
}
function spots(list: HTMLElement): Spot[] {
  let row: number | undefined;
  return [...list.querySelectorAll<HTMLElement>("[data-row], .line, .new, .toPin, .status")].filter((e) => e.style.position !== "absolute").map((node) => {
    const fold = node.parentElement!, id = node.dataset.row, own = id ? (row ??= space(node)) : space(node);
    return { node, id, depth: id ? Number(node.dataset.depth) : undefined, box: node.matches(".toPin"), ...at(node, list), space: own,
             ...(node.matches(".folder") && fold.matches(".card") ? { card: { node: fold, ...at(fold, list), space: space(fold), box: fold.querySelector<HTMLElement>("[data-box]")! } } : {}) };
  });
}

/** Where each row is with the gap at `place`: how far from rest. And the cards, which grow round it. */
function moved(all: Spot[], gone: number[], place: Gap, high: number) {
  const away = new Set(gone), order = drawn(all.length, gone, place), closes = new Map<number, number>();
  for (let i = 0; i < gone.length;) {
    const first = all[gone[i]!]!;
    let last = i;
    while (last + 1 < gone.length && gone[last + 1] === gone[last]! + 1 && (all[gone[last + 1]!]!.depth ?? 0) > (first.depth ?? 0)) last++;
    const end = all[gone[last]!]!;
    closes.set(gone[i]!, first.card ? first.card.height + first.card.space : end.y + end.height + end.space - first.y);
    i = last + 1;
  }
  let up = 0;
  const shifts = all.map((_, i) => { const by = (i >= place.before && !place.box ? high : 0) - up; up += closes.get(i) ?? 0; return by; });
  const cards: Card[] = [], boxes: [Spot, number, number][] = [], gap = order.indexOf(null);
  all.forEach((s, i) => {
    if (!s.card || away.has(i)) return;
    let last = i + 1;
    while (last < all.length && (all[last]!.depth ?? -1) > s.depth!) last++;
    const holds = !place.box && place.before > i && (place.before < last || place.before === last && place.depth > s.depth!);
    const inside = order.flatMap((o, n) => o !== null && o >= i && o < last || o === null && holds ? [n] : []);
    const top = shifts[i]!, bottom = -[...closes].reduce((sum, [from, by]) => sum + (from < last ? by : 0), 0) + (holds || !place.box && place.before <= i ? high : 0);
    cards.push({ first: inside[0]!, last: inside.at(-1)!, level: s.depth!, folder: s.id!, top: s.card.y + top, bottom: s.card.y + s.card.height + bottom });
    boxes.push([s, top, bottom]);
  });
  return { shifts, cards, boxes, gap: gap < 0 ? undefined : gap, height: [...closes.values()].reduce((a, b) => a + b, 0) };
}

/** Opens the gap where the drop would go, or closes it. */
export function lay(list: HTMLElement, on: boolean, dragged: Dragged): Laid | undefined {
  const all = spots(list), gone = lifted(dragged.own, all), { over } = dragged;
  const own: Gap | undefined = gone.length ? { before: gone[0]!, depth: all[gone[0]!]!.depth ?? 0 } : undefined;
  let place = own;
  if (over) {
    const mine = all.filter((s) => s.id && s.node.dataset.list === over.list), row = over.row === "end" ? undefined : all.find((s) => s.id === over.row);
    const line = all.findIndex((s) => s.node.matches(".line")), pin = all.findIndex((s) => s.box), today = line + (all[line + 1]?.node.matches(".new") ? 2 : 1);
    const start = pin >= 0 && (over.row === "pin" || !mine.length && list.querySelector(".toPin.aimed")) ? pin : today;
    place = gapAt(over, all, !!row?.card, (over.index ? mine.at(-1) : mine[0])?.id, start) ?? own;
  }
  if (!on || !place) { clear(list); return undefined; }
  const row = all.find((s) => s.id), folds = dragged.rows.length > numbers.stack.fold, one = row ? row.height + row.space : 41;
  const extent = moved(all, gone, place, 0).height, high = folds || !gone.length ? one : extent, is = moved(all, gone, place, high);
  // A stack takes one row's room: the drop is found on the list folded where the rows were.
  const rest = folds && own ? moved(all, gone, own, high).shifts : undefined;
  const hits = all.map((s, i) => !rest ? { y: s.y, height: s.height } : gone.includes(i) ? { y: all[gone[0]!]!.y, height: high } : { y: s.y + rest[i]!, height: s.height });

  list.classList.add("gaps");
  const away = new Set(gone);
  all.forEach((s, i) => {
    s.node.style.translate = is.shifts[i] ? `0 ${is.shifts[i]}px` : "";
    s.node.style.visibility = away.has(i) ? "hidden" : "";
    if (away.has(i) && s.card) s.card.box.style.visibility = "hidden";
    s.node.classList.toggle("grows", i === place.opens);
    if (i === place.opens) s.node.style.setProperty("--grow", `${high}px`);
  });
  for (const [s, top, bottom] of is.boxes) { s.card!.box.style.top = `${top}px`; s.card!.box.style.bottom = `${-bottom}px`; }

  const near = place.before < all.length && all[place.before]!.depth === place.depth ? all[place.before] : all.slice(0, place.before).findLast((s) => s.depth === place.depth), into = near ? undefined : all[place.before - 1];
  const indent = parseFloat(getComputedStyle(list).getPropertyValue("--indent")) || 0, level = near ?? (into?.depth !== undefined ? { x: into.x + indent, width: into.width - indent } : row);
  const out: Laid = { spots: all, hits, cards: is.cards, gap: is.gap, level: level && { x: level.x, width: level.width } };
  laid.set(list, out);
  return out;
}
export const laidOut = (list: HTMLElement) => laid.get(list);
function clear(list: HTMLElement) {
  if (!laid.delete(list)) return;
  for (const s of list.querySelectorAll<HTMLElement>("[data-row], .line, .new, .toPin, .status, [data-box]")) {
    for (const name of ["translate", "visibility", "top", "bottom", "--grow"]) if (s.style.position !== "absolute") s.style.removeProperty(name);
    s.classList.remove("grows");
  }
}
/** The list has the rows where they were let go: each is where the gap had moved it. What was dragged shows at once. */
export function settled(list: HTMLElement): boolean {
  if (!laid.has(list)) return false;
  list.classList.remove("gaps");
  clear(list);
  return true;
}
