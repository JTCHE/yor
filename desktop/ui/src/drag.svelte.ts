// What is dragged over the window: the row or what came from outside, where it would land, and what letting it go does.
import numbers from "./drag.json";
import { dropped, isOutside, landing, markRow, rowFrom, scrolls, type Carried, type Place } from "./drop";
import { hand } from "./hand.svelte";
import { lifted as fingers } from "./touch";
import { between, keep } from "./gap";
import { moves } from "./motion";
import { laidOut, lay } from "./gapList";
import type { Command, DragTold, Row } from "./host";

type Send = (c: Command) => void;
/** `row`: what it is beside or in: a row, or "favorites", "name" (the space's), "pin" (Drop to Pin) or "end". */
export interface Over { list: string; index: number; row: string; at?: Place; split?: boolean }

export const drag = $state<{
  id?: string; /** The list it comes from, and its place there. */ from?: string; at?: number;
  /** All that goes, in the list's order; and those with what is in them. */ rows: Row[]; own: ReadonlySet<string>;
  /** A tab, with a page of its own. */ tab?: Row; /** From another program, or a page. */ outside?: boolean; /** From another window of Cra. */ far?: boolean;
  /** Its picture was taken: the row shows that it is on its way. */ lifted?: boolean; /** The pointer is over a list. */ listed?: boolean; /** Refused, it slides home. */ returns?: boolean;
  /** On cards: where the gap's rows start and how wide they are, in the window; and what was let go in the gap, which waits for it. */
  level?: { x: number; width: number }; settles?: ReadonlySet<string>;
  /** The pointer has it over this window, or a finger, for which the system draws nothing. */ inside?: boolean; finger?: boolean; /** A link over a page, whose edges take it. */ link?: { url: string; title: string };
  over?: Over; /** [SidebarSplitHold] The two make a split, the dragged one on the left when `leading`. */ combine?: { row: string; leading: boolean };
  /** [SidebarSpring] The row it rests on, which a rest opens; and the same as it blinks. */ rests?: string; blinks?: string;
}>({ rows: [], own: new Set() });

let timer: ReturnType<typeof setTimeout> | undefined, held: string | undefined, rested = false, again: (() => void) | undefined;
/** The pointer is on the middle of `row`, or of none. `then`: once it has rested there, as it was last. */
function hold(row?: string, then?: () => void) {
  if (!then) springs();
  again = then;
  if (row === held) return;
  clearTimeout(timer);
  held = row;
  rested = false;
  if (row) timer = setTimeout(() => { rested = true; again?.(); }, numbers.hold * 1000);
}

let waits: ReturnType<typeof setTimeout> | undefined, tell: Send | undefined, sprung = false, letGo: string | undefined;
/** Who tells the shell what a rest opened, and the end of it. */
export function tells(send: Send) { tell = send; return () => { tell = undefined; }; }
/** [SidebarSpring] The pointer is where a rest opens `row`, or no row: it blinks twice, then opens. Off and back on, it waits again. */
function springs(row?: string) {
  if (row === drag.rests) return;
  clearTimeout(waits);
  drag.rests = row;
  if (drag.blinks) drag.blinks = undefined;
  if (!row) return;
  const opens = () => { drag.blinks = undefined; sprung = true; tell?.({ do: "spring", id: row, title: "open" }); };
  waits = setTimeout(() => {
    if (!moves()) return opens();
    drag.blinks = row;
    waits = setTimeout(opens, numbers.spring.blink * 1000);
  }, numbers.spring.wait * 1000);
}

/** Nowhere for now. */
export function nowhere() {
  hold();
  if (drag.over) drag.over = undefined;
  if (drag.combine) drag.combine = undefined;
}
export function endDrag() {
  nowhere();
  stopScrolling();
  // What it opened closes again, but what it was let go in: once the shell has the row there.
  if (sprung) { const place = letGo; queueMicrotask(() => tell?.({ do: "spring", title: "end", ...(place ? { id: place } : {}) })); }
  sprung = false;
  letGo = undefined;
  drag.id = drag.from = drag.at = drag.tab = drag.outside = drag.far = drag.lifted = drag.listed = drag.inside = drag.finger = drag.link = drag.level = undefined;
  if (drag.rows.length) [drag.rows, drag.own] = [[], new Set()];
}

const inside = (row: Row): string[] => [row.id, ...row.children.flatMap(inside)];
/** `rows`: with the others picked, in the list's order. */
export function carry(id: string, rows: Row[], from?: string, at?: number) {
  last = drag.settles = undefined;
  [drag.id, drag.from, drag.at, drag.rows, drag.own] = [id, from, at, rows, new Set(rows.flatMap(inside))];
  const row = rows.find((r) => r.id === id);
  drag.tab = row && !row.folder && !row.split ? row : undefined;
}
/** Who draws what follows the pointer (Ghost.svelte): as it is lifted, and as it goes home from where it was let go. */
interface Painter { lifts: (event: DragEvent, node: HTMLElement) => void; /** A row of another window. */ adopts: (id: string) => void; follows: (at: Point) => void; returns: (id: string, at: Point) => void }
interface Point { x: number; y: number }
let painter: Painter | undefined;
export function paints(by: Painter) { painter = by; return () => { painter = undefined; }; }
/** Where the pointer is, and since when it is out of the window: Esc says it left, just before the end. */
let last: (Point & { gone?: number }) | undefined, seen = 0;
export function follows(event: DragEvent) {
  last = { x: event.clientX, y: event.clientY };
  seen = performance.now();
  if (!drag.inside) [drag.inside, drag.finger] = [true, fingers()];
  painter?.follows(last);
}
export function strays(event: DragEvent) {
  if (event.relatedTarget) return;
  if (last) last.gone = performance.now();
  drag.inside = undefined;
  // What isn't this window's: gone on to a page of it, which says so again, or elsewhere.
  if (drag.far || drag.link) endDrag();
}
/** The engine: a page has what is dragged. A row of another window is the interface's to take, and a link at the page's edges. */
export function pageHas(what: DragTold, find: (id: string) => Row | undefined) {
  if (what.gone) {
    // To the interface, over the page's edge, or out of the window.
    const from = performance.now();
    setTimeout(() => { if ((drag.far || drag.link) && seen < from) endDrag(); }, 100);
  } else if (drag.id) return;
  else if (what.row) comes(what.row, find);
  else if (what.link) [drag.outside, drag.link] = [true, what.link];
}
function comes(id: string, find: (id: string) => Row | undefined) {
  const row = find(id);
  carry(id, row ? [row] : []);
  drag.far = true;
  painter?.adopts(id);
}
/** Nothing took it: its picture goes back to its row [NSDraggingSession.animatesToStartingPositionsOnCancelOrFail]. */
function refused() { if (drag.id && !drag.far && last && (!last.gone || performance.now() - last.gone < 100)) painter?.returns(drag.id, last); }
/** Over a part of the window that takes nothing: a row of ours may be let go there, and goes home, under no forbidding pointer. */
export function overNothing(event: DragEvent) {
  if (!drag.id || event.defaultPrevented) return;
  event.preventDefault();
  if (event.dataTransfer) event.dataTransfer.dropEffect = "move";
}
export function dropsNowhere(event: DragEvent) {
  if (!drag.id) return;
  event.preventDefault();
  refused();
  endDrag();
}
/** A row's or a favorite's `dragstart`. */
export function begin(event: DragEvent, row: Row, list: string, index: number, find: (id: string) => Row | undefined) {
  const picked = hand.picks.length > 1 && hand.picks.includes(row.id) ? hand.picks.flatMap((id) => find(id) ?? []) : [];
  carry(row.id, picked.some((r) => r.id === row.id) ? picked : [row], list, index);
  // After the picture is taken: Chromium draws it from the row as it is when this returns.
  setTimeout(() => { if (drag.id === row.id) drag.lifted = true; });
  const data = event.dataTransfer;
  if (!data) return;
  markRow(data, row.id);
  if (row.url) data.setData("text/uri-list", row.url);
  data.effectAllowed = "copyMove";
  painter?.lifts(event, event.currentTarget as HTMLElement);
}

/** Ctrl, as everywhere on Windows and Linux, or Alt as on the Mac: a copy of the tab goes there [SidebarOptionDrop]. */
const copies = (event: DragEvent) => event.ctrlKey || event.altKey;
/** Let go here it would be a copy of the one tab, which also goes beside it. */
let copying = false;
const stays = (list: string, index: number) => !copying && drag.rows.length === 1 && drag.from === list && (index === drag.at || index === drag.at! + 1);
/** A drag over the sidebar that did not begin in it: a row of another window, or something from outside. */
export function arrives(event: DragEvent, find: (id: string) => Row | undefined) {
  const data = event.dataTransfer;
  if (drag.id || drag.outside) { if (data) data.dropEffect = drag.outside || copies(event) ? "copy" : "move"; return; }
  const id = rowFrom(data);
  if (id) comes(id, find);
  else if (isOutside(data)) drag.outside = true;
}
/** It went on without being let go here. */
export function departs(event: DragEvent) {
  if ((event.currentTarget as Element).contains(event.relatedTarget as Node | null)) return;
  if (drag.far || drag.outside) endDrag();
  else { nowhere(); drag.listed = undefined; stopScrolling(); }
}

/** A row, and its place in its list. `live`: in a live folder. `shown`: its page is the one in the window. */
interface Listed { row: Row; list: string; index: number; live: boolean; shown: boolean }
/** On cards a row is found where it is at rest, not where the gap moved it. */
const listed = new WeakMap<Element, () => Listed>();
export const listing = (of: () => Listed) => (node: Element) => { listed.set(node, of); return () => { listed.delete(node); }; };
const gaps = () => hand.cards && !!drag.id;
let onItself = false;

/** The pointer over a row of `list`. */
export function overRow(event: DragEvent, row: Row, list: string, index: number, live: boolean, shown: boolean) {
  if (!drag.id && !drag.outside || gaps()) return;
  event.stopPropagation();
  drag.listed = true;
  copying = copies(event) && !!drag.tab && drag.rows.length === 1;
  const node = event.currentTarget as HTMLElement, nav = node.closest("nav"), box = node.getBoundingClientRect();
  if (nav) scrollNear(event, nav);
  onto({ row, list, index, live, shown }, (event.clientY - box.y) / box.height, event.clientX < box.x + box.width / 2);
  // A row dropped where nothing changes is no refusal; a link goes on to what takes it.
  if (drag.id || drag.over) event.preventDefault();
}
function onto({ row, list, index, live, shown }: Listed, share: number, leading: boolean) {
  const carried: Carried = {
    what: drag.outside ? "link" : drag.tab && drag.rows.every((r) => !r.folder && !r.split) ? "tabs" : "rows", count: drag.rows.length || 1,
    at: drag.from === list && !copying ? drag.at : undefined, folder: drag.rows.some((r) => r.folder), tidy: drag.rows.some((r) => r.kind === "tabs"),
  };
  const under = { kind: row.folder ? "folder" as const : row.split ? "split" as const : "tab" as const, index, open: !!row.expanded, panes: row.children.length || 1,
                  live: live || !!row.live, tidy: row.kind === "tabs", own: drag.own.has(row.id), first: !!drag.id && row.children[0]?.id === drag.id, shown };
  // Opened, a folder would draw anew the row in sight under it that is on its way, whose drag would never end.
  const kept = !!row.peeked?.some((p) => drag.own.has(p.row.id));
  function settle() {
    const { place, holds, opens } = landing(carried, under, share, rested && held === row.id, hand.most, hand.cards);
    hold(holds ? row.id : undefined, settle);
    springs(opens && !kept ? row.id : undefined);
    if (place === "split") {
      drag.over = undefined;
      if (drag.combine?.row !== row.id || drag.combine.leading !== leading) drag.combine = { row: row.id, leading };
      return;
    }
    drag.combine = undefined;
    const goesIn = place === "into" || place === "top", was = drag.over;
    const next = place && { list: goesIn ? row.id : list, index: goesIn ? 0 : place === "before" ? index : index + 1, row: row.id, at: place, ...(row.split && goesIn ? { split: true } : {}) };
    if (was?.row !== next?.row || was?.at !== next?.at || was?.index !== next?.index) drag.over = next;
  }
  settle();
}
/** The same over a list on cards, whose rows stand apart [SpaceListView.resolve]. False: over none of them. */
function onCards(event: DragEvent, nav: HTMLElement): boolean {
  const box = nav.getBoundingClientRect(), y = event.clientY - box.y + nav.scrollTop, laid = laidOut(nav) ?? lay(nav, true, drag);
  if (!laid) return false;
  const of = (id: string) => { const node = laid.spots.find((s) => s.id === id)?.node; return node && listed.get(node)?.(); };
  const i = laid.hits.findIndex((h, n) => laid.spots[n]!.id && y >= h.y && y < h.y + h.height), hit = i < 0 ? undefined : listed.get(laid.spots[i]!.node)?.();
  onItself = hit?.row.id === drag.id;
  if (hit) onto(hit, (y - laid.hits[i]!.y) / laid.hits[i]!.height, event.clientX < box.x + laid.spots[i]!.x + laid.spots[i]!.width / 2);
  const folder = drag.rows.some((r) => r.folder), tidy = drag.rows.some((r) => r.kind === "tabs");
  /** Where nothing would change, or what doesn't take it, it goes nowhere. */
  const goes = (list: string, index: number, row: string, at: Place, into?: Listed) => {
    hold();
    drag.combine = undefined;
    const no = drag.own.has(list) || stays(list, index) || into && ((into.live || into.row.live) && drag.from !== list || tidy || into.row.kind === "tabs" && folder);
    if (no) drag.over = undefined;
    else if (drag.over?.row !== row || drag.over.at !== at || drag.over.index !== index) drag.over = { list, index, row, at };
    return true;
  };
  const next = between(y, laid.cards, laid.gap, folder, (id) => { const n = laid.spots.findIndex((s) => s.id === id); return n < 0 ? undefined : laid.hits[n]!.y - numbers.cards.pad; }), before = next && of(next);
  if (before) return goes(before.list, before.index, before.row.id, "before");
  const place = drag.over?.list ?? drag.combine?.row ?? (hit && drag.own.has(hit.row.id) ? drag.id! : undefined);
  const inside = (id: string) => place === id || !!laid.spots.find((s) => s.id === place)?.node.closest(`[data-in="${id}"]`), kept = hit || laid.cards.length ? place === undefined ? undefined : keep(y, laid.cards, inside) : undefined;
  const into = kept && of(kept.folder);
  if (!into) return !!hit;
  const kids = into.row.children, last = kids.at(-1);
  return kept.end === "top" || !last ? goes(into.row.id, 0, into.row.id, "top", into) : goes(into.row.id, kids.length, last.id, "after", into);
}

/** Over the lists' sides, between them and under them: the end of Pinned, or one of Today's [SpaceListView.resolve]. Elsewhere it goes nowhere.
    `blank`: a window with tabs alone. */
export function overLists(event: DragEvent, of: (id: string) => { pinnedList: string; todayList: string; pinned: Row[]; today: Row[] } | undefined, blank = false) {
  if (!drag.id && !drag.outside) return;
  const nav = (event.target as Element).closest<HTMLElement>("nav"), to = nav && of(nav.dataset.space!);
  // Our own rows come back from anywhere in the window; what is from outside goes on to what takes it.
  if (drag.id || to) event.preventDefault();
  if (!nav || !to) { nowhere(); drag.listed = undefined; return; }
  drag.listed = true;
  copying = copies(event) && !!drag.tab && drag.rows.length === 1;
  scrollNear(event, nav);
  if (gaps() && onCards(event, nav)) return;
  hold();
  if (drag.combine) drag.combine = undefined;
  const laid = gaps() ? laidOut(nav) : undefined, from = nav.getBoundingClientRect().y - nav.scrollTop;
  /** At rest, whatever the gap moves. */
  const top = (e?: Element | null) => { const n = laid?.spots.findIndex((s) => s.node === e) ?? -1; return n < 0 ? e?.getBoundingClientRect() : { y: from + laid!.hits[n]!.y, height: laid!.hits[n]!.height }; };
  const y = event.clientY, line = top(nav.querySelector(".line"));
  const rows = (part: string) => top(nav.querySelector(`.row[data-list="${part}"]`));
  const pinned = !blank && !!line && y < line.y + line.height / 2, list = pinned ? to.pinnedList : to.todayList, first = rows(list);
  const index = first && y < first.y ? 0 : (pinned ? to.pinned : to.today).length;
  // Beside itself it goes nowhere.
  const still = stays(list, index);
  const next = still ? undefined : { list, index, row: "end" }, was = drag.over;
  if (was?.list !== next?.list || was?.index !== next?.index || was?.row !== next?.row) drag.over = next;
}
/** Over a place of its own: the favorites, the space's name, Drop to Pin. */
export function overPlace(event: DragEvent, list: string, index: number, row: string) {
  if (!drag.id) return;
  event.preventDefault();
  event.stopPropagation();
  hold();
  drag.combine = undefined;
  drag.listed = row === "pin" || undefined;
  stopScrolling();
  if (drag.over?.row !== row || drag.over.index !== index || drag.over.list !== list) drag.over = { list, index, row };
}

/** The row let go over a list. */
export function land(event: DragEvent, send: Send) {
  event.preventDefault();
  const { id, over, combine, outside, tab, rows } = drag, data = event.dataTransfer;
  // A click whose pointer slipped is a click still (#7).
  const slips = !!tab && rows.length < 2 && (event.target as Element).closest?.<HTMLElement>("[data-row]")?.dataset.row === id || !!tab && gaps() && onItself;
  if (!over && !combine && !slips) refused();
  if (over && hand.cards && id) drag.settles = drag.own;
  letGo = combine?.row ?? over?.list;
  endDrag();
  if (outside) {
    const got = over && data ? dropped(data) : undefined;
    if (over && got) send(got === "files" ? { do: "dropFiles", id: over.list, n: over.index } : { do: "dropLink", id: over.list, n: over.index, ...got });
    return;
  }
  if (!id) return;
  if (combine || over?.split) send({ do: "combine", id, url: combine?.row ?? over!.list, on: !!combine?.leading });
  else if (over) send({ do: "moveItem", id, url: over.list, n: over.index, ...(copies(event) ? { on: true } : {}) });
  else if (slips) send({ do: "selectTab", id });
}
/** The end of it, wherever. [TabTearOff] a tab let go where nothing took it: the shell knows whether that is outside its windows. */
export function ends(event: DragEvent, row: Row, send: Send) {
  const tab = drag.tab?.id === row.id;
  refused();
  endDrag();
  // Some Wayland desktops don't say where: it stays.
  if (tab && event.dataTransfer?.dropEffect === "none" && (event.screenX || event.screenY)) send({ do: "tearOff", id: row.id, x: event.screenX, y: event.screenY });
}

// A list scrolls while the pointer is near its ends, faster the nearer. Its own scrolling is off for that time (Sidebar.svelte).
let scrolling: { list: HTMLElement; x: number; y: number; at: number; frame: number } | undefined;
export function stopScrolling() { if (scrolling) cancelAnimationFrame(scrolling.frame); scrolling = undefined; }
function scrollNear(event: DragEvent, list: HTMLElement) {
  const box = list.getBoundingClientRect(), speed = () => scrolls(scrolling!.y, box.y, box.bottom);
  if (scrolling?.list === list) { [scrolling.x, scrolling.y] = [event.clientX, event.clientY]; return; }
  stopScrolling();
  if (!scrolls(event.clientY, box.y, box.bottom)) return;
  scrolling = { list, x: event.clientX, y: event.clientY, at: performance.now(), frame: requestAnimationFrame(step) };
  function step(now: number) {
    if (!scrolling) return;
    const by = speed(), was = list.scrollTop, { x, y } = scrolling;
    if (!by) return stopScrolling();
    list.scrollTop += (by * Math.min(now - scrolling.at, 50)) / 1000;
    // Less than a pixel isn't lost: its time stays.
    if (list.scrollTop !== was) {
      scrolling.at = now;
      document.elementFromPoint(x, y)?.dispatchEvent(new DragEvent("dragover", { bubbles: true, cancelable: true, clientX: x, clientY: y }));
    }
    if (scrolling) scrolling.frame = requestAnimationFrame(step);
  }
}
