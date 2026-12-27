// A drag in the sidebar as Cra's: where it lands, the line, the rows' slides, and the places that open for it.
import { readFileSync } from "node:fs";
import { flushSync } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import numbers from "../src/drag.json";
import { band, edge, fastest, landing, scrolls, type Carried, type Place, type Under } from "../src/drop";
import { between, drawn, gapAt, keep, lifted, type Card } from "../src/gap";
import { core, css, mac, number } from "./mac";
import { inSpace, row, theWindow } from "./window";

describe("where it lands [DesktopDrag]", () => {
  it("is what CraCore says, over every row", () => {
    const { carried, rows, shares, lands, opens } = JSON.parse(readFileSync("test/drag-samples.json", "utf8")) as { carried: Carried[]; rows: Under[]; shares: number[]; lands: string[][]; opens: string[][] };
    for (const [i, c] of carried.entries()) for (const [j, r] of rows.entries()) {
      const got = shares.flatMap((share) => [false, true].map((late) => { const { place, holds } = landing(c, r, share, late, 4, late), letter = place?.[0] ?? "-"; return holds ? letter.toUpperCase() : letter; })).join("");
      expect(got, JSON.stringify([c, r])).toBe(lands[i]![j]);
      expect(shares.map((share) => (landing(c, r, share).opens ? "x" : "-")).join(""), `a rest: ${JSON.stringify([c, r])}`).toBe(opens[i]![j]);
    }
  });
  it("scrolls near a list's ends, faster the nearer [DragAutoscroller]", () => {
    const from = mac("Sidebar/SidebarListDrop");
    expect([band, fastest]).toEqual([number(from, "band"), number(from, "maxSpeed")]);
    expect([100, 124, 148, 400, 676, 700, 701].map((y) => scrolls(y, 100, 700) + 0)).toEqual([-900, -450, 0, 0, 450, 900, 0]);
  });
  it("is at the sidebar's side within 6 points in and 30 out [SidebarEdgeDrag]", () => {
    const box = { left: 0, right: 264, top: 100, bottom: 700 };
    expect([[-30, 300], [6, 300], [7, 300], [257, 300], [258, 300], [294, 300], [295, 300], [2, 99]].map(([x, y]) => edge(x!, y!, box))).toEqual([-1, -1, undefined, undefined, 1, 1, undefined, undefined]);
  });
});

describe("the gap on cards [SidebarDragGap]", () => {
  const told = JSON.parse(readFileSync("test/gap-samples.json", "utf8")) as { rows: { id: string; depth: number }[]; cases: { picks: string[]; row: string; at: Place; order: number[]; opens: number; depth: number }[]; bands: { cards: Card[]; gap: number; group: boolean; says: string }[] };
  const rows = told.rows.map((r) => ({ id: r.id || undefined, depth: r.depth < 0 ? undefined : r.depth }));
  it("lifts the rows and opens where CraCore does", () => {
    expect(told.cases.length).toBeGreaterThan(60);
    for (const c of told.cases) {
      const gap = gapAt({ row: c.row, at: c.at, index: 1 }, rows, c.opens < 0)!;
      expect([drawn(rows.length, lifted(new Set(c.picks), rows), gap).map((i) => i ?? -1), gap.opens ?? -1, gap.depth], JSON.stringify(c)).toEqual([c.order, c.opens, c.depth]);
    }
  });
  it("keeps a drop on the card it is over, or between the two, as CraCore does", () => {
    for (const b of told.bands) {
      const says = [...b.says].map((_, y) => between(y, b.cards, b.gap < 0 ? undefined : b.gap, b.group, (f) => (f === "g" ? 140 : undefined))?.toUpperCase() ?? keep(y, b.cards, (f) => f === "g")?.end[0] ?? "-").join("");
      expect(says, JSON.stringify(b.cards)).toBe(b.says);
    }
    expect(new Set(told.bands.map((b) => b.says).join(""))).toEqual(new Set(["-", "t", "b", "G"]));
  });
});

describe("a row dragged", () => {
  const w = theWindow(), rowTop = (i: number) => 100 + 41 * i;
  const data = () => { const all: Record<string, string> = {}; return { types: [] as string[], getData: (t: string) => all[t] ?? "", setData(t: string, v: string) { all[t] = v; this.types = Object.keys(all); }, dropEffect: "none", effectAllowed: "all" }; };
  const section = "section:not([inert]) ", rows = () => [...document.querySelectorAll<HTMLElement>(`${section}[data-row]`)].filter((r) => ![r, r.closest<HTMLElement>("[data-in]")].some((e) => e?.style.position === "absolute")), nav = () => document.querySelector<HTMLElement>(`${section}nav`)!;
  let real: () => DOMRect, moved: { node: Element; frames: Keyframe[]; ms: number }[];
  beforeEach(() => {
    real = Element.prototype.getBoundingClientRect;
    // Rows 40 high, one under the other; the divider and New Tab are where a pointer in the tests isn't.
    Element.prototype.getBoundingClientRect = function (this: HTMLElement) {
      const i = rows().indexOf(this), depth = Number(this.dataset.depth ?? 0) * 16;
      if (i >= 0) return new DOMRect(8 + depth, rowTop(i), 248 - depth, 40);
      if (this === nav()) return new DOMRect(0, 100, 264, 600);
      if (this.matches(".line")) return new DOMRect(8, rowTop(rows().findIndex((r) => r.dataset.list === w.now.spaces[0]!.todayList)), 248, 0);
      if (this.matches(".column")) return new DOMRect(0, 100, 264, 600);
      return new DOMRect();
    };
    Object.defineProperty(HTMLElement.prototype, "clientHeight", { configurable: true, get() { return 600; } });
    moved = [];
    window.matchMedia = ((query: string) => ({ matches: !query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} })) as never;
    Element.prototype.animate = function (this: Element, frames: Keyframe[], over: KeyframeAnimationOptions) { moved.push({ node: this, frames, ms: over.duration as number }); return { cancel() {}, onfinish: null } as never; } as never;
  });
  afterEach(() => { Element.prototype.getBoundingClientRect = real; delete (HTMLElement.prototype as { clientHeight?: number }).clientHeight; });
  const list = (...titles: string[]) => titles.map((t) => row(t, t));
  const show = (today: ReturnType<typeof list>, pinned: ReturnType<typeof list> = []) => w.retell((s) => inSpace(s, { today, pinned, favorites: [] }));
  const lift = (title: string) => { const d = data(); w.fire(w.row(title), "dragstart", {}, { dataTransfer: d }); return d; };
  const over = (title: string, share: number, at: MouseEventInit = {}) => { const r = w.row(title); return w.fire(r, "dragover", { clientX: 60, clientY: r.getBoundingClientRect().y + 40 * share, ...at }, { dataTransfer: data() }); };
  const line = () => { const e = document.querySelector<HTMLElement>(`${section}.insertion`); return e?.classList.contains("shown") ? parseFloat(e.style.translate.split(" ")[1]!) + 4 : undefined; };

  it("shows one line that goes from place to place, none where nothing would change (19, 5)", () => {
    show(list("a", "b", "c", "d"));
    lift("b");
    over("c", 0.1);
    expect(line(), "under itself").toBeUndefined();
    over("d", 0.1);
    const first = document.querySelector(`${section}.insertion`)!;
    expect([line(), first.classList.contains("first")]).toEqual([rowTop(3) - 100, true]);
    over("d", 0.9);
    expect([line(), document.querySelector(`${section}.insertion`) === first, first.classList.contains("first")]).toEqual([rowTop(3) + 40 - 100, true, false]);
    over("a", 0.9);
    expect(line(), "over itself").toBeUndefined();
    expect(css("DropLine.svelte", ".insertion")).toContain("transition: translate 0.2s, left 0.2s, width 0.2s, opacity 0.2s");
  });
  it("is one level in under an open folder's name, and after what a folder holds (25)", () => {
    const folder = { ...row("f", "f", { children: list("in 1", "in 2") }), expanded: true };
    show(list("a"), [folder, ...list("p")]);
    lift("a");
    over("f", 0.9);
    const at = () => document.querySelector<HTMLElement>(`${section}.insertion`)!;
    nav().style.setProperty("--indent", "16px");
    over("p", 0.9); over("f", 0.9);
    expect([line(), at().style.left]).toEqual([40, "24px"]);
    over("in 1", 0.1);
    expect(line()).toBe(rowTop(1) - 100);
    w.fire(nav(), "dragover", { clientX: 60, clientY: rowTop(4) - 1 }, { dataTransfer: data() });
    expect(line(), "the end of Pinned").toBe(rowTop(3) + 40 - 100);
  });
  it("keeps the line while it rests on a row, then makes a split that follows the side (20, 6)", () => {
    vi.useFakeTimers();
    show(list("a", "b", "c"));
    lift("a");
    over("c", 0.6);
    expect(line()).toBe(rowTop(2) + 40 - 100);
    vi.advanceTimersByTime(numbers.hold * 1000 - 1); flushSync();
    expect(document.querySelector(".combine")).toBeNull();
    vi.advanceTimersByTime(1); flushSync();
    const both = document.querySelector<HTMLElement>(".combine")!;
    expect([both.textContent, both.classList.contains("leading"), line()]).toEqual(["c", true, undefined]);
    w.fire(both, "dragover", { clientX: 200, clientY: rowTop(2) + 20 }, { dataTransfer: data() });
    expect([document.querySelector(".combine") === both, both.classList.contains("leading")]).toEqual([true, false]);
    const from = mac("Sidebar/SidebarListDrop").split("class CombineDropPreview")[1]!;
    expect(from).toContain("context.duration = 0.15");
    expect(css("TabRow.svelte", ".half, .landing")).toContain("transition: left 0.15s ease-out, opacity 0.15s ease-out");
    vi.useRealTimers();
  });
  it("opens the closed folder it rests on, which blinks first, and tells where it was let go [SidebarSpring]", async () => {
    vi.useFakeTimers();
    const closed = (id: string, more = {}) => ({ ...row(id, id, { children: list("x") }), expanded: false, ...more }), sprung = () => w.sent.filter((c) => c.do === "spring");
    const ms = (s: number) => { vi.advanceTimersByTime(s); flushSync(); };
    const wait = numbers.spring.wait * 1000, blink = numbers.spring.blink * 1000;
    expect(css("TabRow.svelte", ".blinks:not(.selected, .picked, .coloured)")).toBe(`animation: blink ${numbers.spring.blink}s step-end;`);
    w.sent = [];
    show([...list("a", "b"), closed("f"), closed("g")]);
    lift("a");
    over("f", 0.1); ms(wait + blink);
    expect(sprung(), "over its top").toEqual([]);
    over("f", 0.5); ms(wait - 1);
    over("g", 0.5); over("f", 0.5); ms(wait - 1);
    expect([sprung(), w.row("f").classList.contains("blinks")], "off and back on, it waits again").toEqual([[], false]);
    ms(1);
    expect([sprung(), w.row("f").classList.contains("blinks")]).toEqual([[], true]);
    ms(blink);
    expect([sprung(), w.row("f").classList.contains("blinks")]).toEqual([[{ do: "spring", id: "f", title: "open" }], false]);
    over("f", 0.5); ms(5 * wait);
    expect(sprung(), "once").toHaveLength(1);
    // Let go in it: the end comes after the move.
    w.fire(w.row("f"), "drop", {}, { dataTransfer: data() });
    await Promise.resolve();
    expect(w.sent.filter((c) => c.do === "moveItem" || c.do === "spring").slice(-2)).toEqual([expect.objectContaining({ do: "moveItem", id: "a", url: "f" }), { do: "spring", title: "end", id: "f" }]);
    // One that opened nothing says nothing; let go nowhere, it names no place.
    w.sent = [];
    lift("a"); over("f", 0.5); w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    await Promise.resolve();
    expect(sprung()).toEqual([]);
    lift("a"); over("f", 0.5); ms(wait + blink); w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    await Promise.resolve();
    expect(sprung()).toEqual([{ do: "spring", id: "f", title: "open" }, { do: "spring", title: "end" }]);
    vi.useRealTimers();
  });
  it("opens nothing it may not, nor a folder that would draw the dragged row anew; a link opens tabs too [SidebarSpring]", () => {
    vi.useFakeTimers();
    const sprung = () => w.sent.filter((c) => c.do === "spring").map((c) => (c as { id?: string }).id), rest = (title: string) => { over(title, 0.5); vi.advanceTimersByTime(numbers.spring.wait * 2000); flushSync(); };
    const link = { types: ["text/uri-list"], getData: () => "https://a.example/", dropEffect: "none", effectAllowed: "all" };
    const f = { ...row("f", "f", { children: list("in") }), expanded: false }, holds = { ...f, id: "h", title: "h", children: list("k"), peeked: [{ row: row("k", "k"), list: "h", index: 0 }] };
    w.retell((s) => inSpace(s, { today: [...list("p", "q", "a", "b"), f, holds] as typeof s.spaces[0]["today"], pinned: [], favorites: [], selectedTab: "b" }));
    w.sent = [];
    lift("a"); rest("b");
    expect(sprung(), "a tab under a row makes a split").toEqual([]);
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    lift("k"); rest("h");
    expect(sprung(), "it is in sight there").toEqual([]);
    w.fire(w.row("k"), "dragend", {}, { dataTransfer: data() });
    const linkOver = (title: string) => { const r = w.row(title); w.fire(r, "dragover", { clientX: 60, clientY: r.getBoundingClientRect().y + 20 }, { dataTransfer: link }); flushSync(); };
    linkOver("a");
    expect(w.row("a").classList.contains("rests"), "lit from the start").toBe(true);
    vi.advanceTimersByTime(numbers.spring.wait * 2000); flushSync();
    linkOver("b"); vi.advanceTimersByTime(numbers.spring.wait * 2000); flushSync();
    expect(sprung(), "the open tab is open").toEqual(["a"]);
    w.fire(document.querySelector(".spaces")!, "dragleave", {}, { dataTransfer: link });
    expect(w.row("b").classList.contains("rests")).toBe(false);
    vi.useRealTimers();
  });
  it("offers no split to picks that hold a folder, nor to more than it takes (29)", () => {
    vi.useFakeTimers();
    for (const [ids, most] of [[["f", "a"], undefined], [["a", "b", "c", "d"], undefined], [["a", "b", "c", "d"], 8]] as const) {
      w.retell((s) => ({ ...inSpace(s, { pinned: [], favorites: [], today: [{ ...row("f", "f", { children: list("x") }), expanded: false }, ...list("a", "b", "c", "d", "e")] }), picks: { ids: [...ids], today: [], pinned: [] }, splitMost: most }));
      lift("a");
      over("e", 0.6);
      vi.advanceTimersByTime(300); flushSync();
      expect(!!document.querySelector(".combine"), ids.join()).toBe(most === 8);
      if (!most) expect(line()).toBeDefined();
      w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    }
    vi.useRealTimers();
  });
  it("says what a split does with it, which keeps its look (12)", () => {
    show([...list("a"), { ...row("s", "s", { children: list("one", "two") }), folder: false, split: { vertical: false, named: true, full: false, name: "s" } }]);
    lift("a");
    over("s", 0.5);
    expect(w.row("s").querySelector(".drop")?.textContent).toBe("Add to Split");
    w.fire(w.row("s"), "drop", {}, { dataTransfer: data() });
    expect(w.last("combine")).toEqual({ do: "combine", id: "a", url: "s", on: false });
  });
  it("slides the rows to their places as it is let go, none squashed (2)", () => {
    const tell = show(list("a", "b", "c", "d"));
    moved = [];
    tell(inSpace(w.now, { today: list("b", "c", "a", "d"), pinned: [], favorites: [] }));
    const slid = moved.filter((m) => rows().includes(m.node as HTMLElement)).map((m) => [(m.node as HTMLElement).dataset.row, m.frames[0], m.ms]);
    expect(slid).toEqual([["b", { translate: "0px 41px" }, 220], ["c", { translate: "0px 41px" }, 220], ["a", { translate: "0px -82px" }, 220]]);
    // Into another list as well, with another row in its place.
    moved = [];
    tell(inSpace(w.now, { today: list("b", "a", "d"), pinned: list("c"), favorites: [] }));
    expect(moved.find((m) => (m.node as HTMLElement).dataset.row === "c")?.frames[0]).toEqual({ translate: "0px 41px" });
    expect(rows().filter((r) => r.dataset.row === "c"), "never twice").toHaveLength(1);
  });
  it("fades a new row in where it stands, and one that goes while the others take its place (sidebar 14)", () => {
    const tell = show(list("a", "b", "c"));
    moved = [];
    tell(inSpace(w.now, { today: list("n", "a", "b", "c"), pinned: [], favorites: [] }));
    expect(moved.filter((m) => (m.node as HTMLElement).dataset.row === "n").map((m) => m.frames[0])).toEqual([{ opacity: 0 }]);
    moved = [];
    tell(inSpace(w.now, { today: list("n", "b", "c"), pinned: [], favorites: [] }));
    const gone = document.querySelector<HTMLElement>(`${section}[data-row=a]`)!;
    expect([gone.style.position, gone.style.top, gone.style.height]).toEqual(["absolute", "41px", "40px"]);
    expect(moved.filter((m) => (m.node as HTMLElement).dataset.row === "b")[0]!.ms).toBe(220);
  });
  it("opens a folder with its rows coming from just above, in a folder's own time", () => {
    const f = (expanded: boolean) => ({ ...row("f", "f", { children: list("x", "y") }), expanded }), tell = show([f(false), ...list("a")]);
    moved = [];
    tell(inSpace(w.now, { today: [f(true), ...list("a")], pinned: [], favorites: [] }));
    expect(moved.filter((m) => (m.node as HTMLElement).dataset.row === "x").map((m) => [m.frames[0], m.ms])).toEqual([[{ opacity: 0 }, 200], [{ translate: "0 -6px" }, 200]]);
    moved = [];
    tell(inSpace(w.now, { today: [f(false), ...list("a")], pinned: [], favorites: [] }));
    expect(moved.find((m) => (m.node as HTMLElement).dataset.row === "a")!.ms).toBe(250);
  });
  it("has a place for the first pinned tab, in the lists alone (15)", () => {
    show(list("a", "b"));
    lift("a");
    expect(document.querySelector(".toPin")).toBeNull();
    over("b", 0.9);
    const pin = document.querySelector<HTMLElement>(".toPin")!;
    expect([pin.textContent, pin.classList.contains("aimed")]).toEqual(["Drop to Pin", false]);
    w.fire(pin, "dragover", {}, { dataTransfer: data() });
    expect([pin.classList.contains("aimed"), line()]).toEqual([true, undefined]);
    w.fire(pin, "drop", {}, { dataTransfer: data() });
    expect(w.last("moveItem")).toEqual({ do: "moveItem", id: "a", url: w.now.spaces[0]!.pinnedList, n: 0 });
    expect(document.querySelector(".toPin")).toBeNull();
  });
  it("opens Add to Favorites under the tiles for what isn't one (16)", () => {
    w.retell((s) => inSpace(s, { today: list("a"), pinned: [], favorites: list("fav") }));
    const strip = () => document.querySelector<HTMLElement>(`${section}.toFavorites`)!;
    lift("a");
    expect(strip().textContent).toBe("");
    w.fire(strip(), "dragover", {}, { dataTransfer: data() });
    expect([strip().textContent, strip().classList.contains("aimed")]).toEqual(["Add to Favorites", true]);
    w.fire(strip(), "drop", {}, { dataTransfer: data() });
    expect(w.last("moveItem")).toMatchObject({ id: "a", url: w.now.spaces[0]!.favoritesList, n: 1 });
  });
  it("lets a favorite out where nothing takes it (18)", () => {
    w.retell((s) => inSpace(s, { today: [], pinned: [], favorites: list("fav") }));
    const tile = document.querySelector(`${section}[data-tile]`)!;
    w.fire(tile, "dragstart", {}, { dataTransfer: data() });
    w.fire(tile, "dragend", { screenX: 1500, screenY: 700 }, { dataTransfer: data() });
    expect(w.last("tearOff")).toEqual({ do: "tearOff", id: "fav", x: 1500, y: 700 });
  });
  it("brings the space next to it, and the one after, while it is held at the sidebar's side (10)", () => {
    vi.useFakeTimers();
    const title = w.now.spaces[0]!.today[0]!.title, ids = w.now.spaces.map((s) => s.id);
    lift(title);
    const at = (x: number) => w.fire(document.body, "dragover", { clientX: x, clientY: 300 }, { dataTransfer: data() });
    at(262);
    vi.advanceTimersByTime(499);
    expect(w.last("focusSpace")).toBeUndefined();
    vi.advanceTimersByTime(1); flushSync();
    expect(w.last("focusSpace")).toEqual({ do: "focusSpace", id: ids[1] });
    w.sent = [];
    at(200); at(262); vi.advanceTimersByTime(400); at(200);
    vi.advanceTimersByTime(600);
    expect(w.last("focusSpace"), "it left").toBeUndefined();
    vi.useRealTimers();
  });
  it("is drawn as it is at rest, picks as a stack with their count, a favorite as a light card (1, 4, 17)", () => {
    const drawn: [string, string, number, number][] = [], taking = () => ({ ...data(), setDragImage: (e: HTMLElement, x: number, y: number) => drawn.push([e.className.split(" ")[1]!, e.textContent!.replace(/\s+/g, " ").trim(), x, y]) });
    const start = (e: Element, at: MouseEventInit = {}) => { const before = drawn.length; w.fire(e, "dragstart", at, { dataTransfer: taking() }); const { ids } = { ids: document.querySelectorAll(".ghost [data-row], .ghost .close, .ghost [draggable]").length }; w.fire(e, "dragend", {}, { dataTransfer: data() }); return [drawn.length - before, ids]; };
    show(list("a", "b"));
    // Where it was pressed stays under the pointer; the picture has 8 around it.
    expect(start(w.row("b"), { clientX: 68, clientY: rowTop(1) + 12 })).toEqual([1, 0]);
    expect(drawn).toEqual([["row", "b", 68, 20]]);
    // Where nothing shows through it, the row alone, on the sidebar's ground.
    const told = { active: true, maximized: false, hovered: "", pressed: "" };
    w.place({ ...told, behind: "opaque" });
    w.fire(w.row("b"), "dragstart", { clientX: 68, clientY: rowTop(1) + 12 }, { dataTransfer: taking() });
    expect([drawn.pop()!.slice(2), document.querySelector(".ghost.solid") !== null]).toEqual([[60, 12], true]);
    w.fire(w.row("b"), "dragend", {}, { dataTransfer: data() });
    w.place(told);
    expect(document.querySelector(".ghost")).toBeNull();
    const pick = (...ids: string[]) => w.retell((s) => ({ ...inSpace(s, { today: list("a", "b", "c", "d", "e"), pinned: [], favorites: list("fav") }), picks: { ids, today: [], pinned: [] } }));
    pick("a", "b", "c");
    start(w.row("b"));
    pick("a", "b", "c", "d", "e");
    start(w.row("e"));
    start(document.querySelector(`${section}[data-tile]`)!);
    expect(drawn.slice(1).map((d) => d.slice(0, 2))).toEqual([["row", "a, b, c 3"], ["row", "a and 4 more 5"], ["tile", ""]]);
    const from = mac("Sidebar/List/SpaceListView");
    expect(from).toContain("NSColor(white: 0.18, alpha: 0.92) : NSColor(white: 1, alpha: 0.92)");
    expect(css("Ghost.svelte", ".card, .stand > i")).toContain("light-dark(rgb(255 255 255 / 0.92), rgb(46 46 46 / 0.92))");
    expect(css("Ghost.svelte", ".tile")).toContain("rgb(255 255 255 / 0.67)");
  });
  it("goes home from where nothing took it, and from Esc; not from outside the window (9)", () => {
    const back = () => moved.filter((m) => (m.node as HTMLElement).matches(".ghost")).map((m) => [m.frames.map((f) => f.translate), m.ms]);
    const lifted = () => { show(list("a", "b")); moved = []; w.fire(w.row("a"), "dragstart", { clientX: 28, clientY: rowTop(0) + 20 }, { dataTransfer: data() }); };
    const on = (at: MouseEventInit) => w.fire(document.querySelector("main")!, "dragover", at, { dataTransfer: data() });
    const home = `0px ${rowTop(0) - 8}px`;
    lifted();
    // Nothing there takes a folder, and no forbidding pointer says so.
    document.querySelector("aside")!.addEventListener("dragover", () => {}, { once: true });
    const event = w.fire(document.querySelector("aside")!, "dragover", { clientX: 500, clientY: 400 }, { dataTransfer: data() });
    expect(event.defaultPrevented).toBe(true);
    w.fire(document.querySelector("aside")!, "drop", {}, { dataTransfer: data() });
    expect(back()).toEqual([[["472px 372px", home], 250]]);
    lifted();
    on({ clientX: 500, clientY: 400 });
    w.fire(document.body, "dragleave", {}, { dataTransfer: data(), relatedTarget: null });
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    expect(back(), "Esc").toHaveLength(1);
    lifted();
    on({ clientX: 500, clientY: 400 });
    const now = performance.now;
    w.fire(document.body, "dragleave", {}, { dataTransfer: data(), relatedTarget: null });
    performance.now = () => now.call(performance) + 200;
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    performance.now = now;
    expect(back(), "outside").toEqual([]);
    lifted();
    over("b", 0.9);
    w.fire(w.row("b"), "drop", {}, { dataTransfer: data() });
    expect([back(), w.last("moveItem")], "taken").toEqual([[], { do: "moveItem", id: "a", url: w.now.spaces[0]!.todayList, n: 2 }]);
  });
  it("opens a link let go on a window with no page (14)", () => {
    const link = { types: ["text/uri-list"], getData: (t: string) => (t === "text/uri-list" ? "https://a.example/" : ""), dropEffect: "none", effectAllowed: "all" };
    const drops = () => { w.sent = []; const e = w.fire(document.querySelector("main")!, "dragover", {}, { dataTransfer: link }); w.fire(document.querySelector("main")!, "drop", {}, { dataTransfer: link }); return [e.defaultPrevented, w.last("paneDrop")]; };
    show(list("a"));
    w.retell((s) => inSpace(s, { selectedTab: "a" }));
    expect(drops()).toEqual([false, undefined]);
    w.retell((s) => ({ ...inSpace(s, { selectedTab: undefined }), panes: undefined }));
    expect(drops()).toEqual([true, expect.objectContaining({ do: "paneDrop", url: "https://a.example/" })]);
  });
  it("takes a page's link at the page's edges, and leaves it the rest (14)", () => {
    const link = { types: ["text/uri-list"], getData: (t: string) => (t === "text/uri-list" ? "https://a.example/" : ""), dropEffect: "none", effectAllowed: "all" };
    const edges = () => [...document.querySelectorAll<HTMLElement>(".linkEdge")].map((e) => e.getAttribute("style"));
    show(list("a", "b"));
    w.retell((s) => ({ ...inSpace(s, { selectedTab: "a" }), panes: undefined }));
    expect(edges()).toEqual([]);
    w.pageHas({ link: { url: "https://a.example/", title: "A" } });
    expect(edges()).toEqual([expect.stringContaining("width: 60px"), expect.stringContaining("width: 60px"), expect.stringContaining("height: 60px"), expect.stringContaining("height: 60px")]);
    expect(core("SplitDropProposal")).toContain("linkEdgeBand: CGFloat = 60");
    const edge = document.querySelector(".linkEdge")!;
    expect(w.fire(edge, "dragover", { clientX: 900, clientY: 300 }, { dataTransfer: link }).defaultPrevented).toBe(true);
    expect(w.last("paneDrag")).toEqual({ do: "paneDrag", url: "https://a.example/", x: 900, y: 300 });
    // On to the page's middle, whose engine says so again.
    w.fire(edge, "dragleave", {}, { dataTransfer: link, relatedTarget: null });
    expect([edges(), w.last("paneDrag")]).toEqual([[], { do: "paneDrag", url: "https://a.example/" }]);
    w.pageHas({ link: { url: "https://a.example/", title: "A" } });
    w.fire(document.querySelector(".linkEdge")!, "dragover", { clientX: 900, clientY: 300 }, { dataTransfer: link });
    w.fire(document.querySelector(".linkEdge")!, "drop", {}, { dataTransfer: link });
    expect([edges(), w.last("paneDrop")]).toEqual([[], expect.objectContaining({ do: "paneDrop", url: "https://a.example/" })]);
  });
  it("covers the page for a row of another window, until it is gone (13)", () => {
    vi.useFakeTimers();
    show(list("a", "b"));
    w.pageHas({ row: "b" });
    expect(document.querySelector("main .over")).not.toBeNull();
    w.pageHas({ gone: true });
    w.fire(document.querySelector("main .over")!, "dragover", { clientX: 900, clientY: 300 }, { dataTransfer: data() });
    vi.advanceTimersByTime(150); flushSync();
    expect(w.last("paneDrag"), "it went to the interface").toMatchObject({ id: "b" });
    w.pageHas({ gone: true });
    vi.advanceTimersByTime(150); flushSync();
    expect(document.querySelector("main .over"), "out of the window").toBeNull();
    vi.useRealTimers();
  });
  it("is drawn here where the engine takes the system's picture away, and only there (3, 17, 22)", () => {
    const told = { active: true, maximized: false, hovered: "", pressed: "" }, ghost = () => document.querySelector<HTMLElement>(".ghost.drawn"), carry = () => w.sent.filter((c) => c.do === "carry").map((c) => (c as { on: boolean }).on);
    const begins = () => { w.sent = []; w.fire(w.row("a"), "dragstart", { clientX: 28, clientY: rowTop(0) + 20 }, { dataTransfer: data() }); };
    const on = (e: Element, x: number, y: number) => w.fire(e, "dragover", { clientX: x, clientY: y }, { dataTransfer: data() }), nav = () => document.querySelector(`${section}nav`)!;
    show(list("a", "b"));
    begins(); on(nav(), 100, 400);
    expect([ghost(), carry()], "an engine that can't").toEqual([null, []]);
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    w.place({ ...told, carries: true });
    begins(); on(nav(), 100, 400);
    expect([ghost()?.style.translate, carry()]).toEqual(["72px 372px", [true]]);
    on(nav(), 101, 402);
    expect(ghost()?.style.translate).toBe("73px 374px");
    w.fire(document.body, "dragleave", {}, { dataTransfer: data(), relatedTarget: null });
    expect([ghost(), carry()], "out of the window it is the system's").toEqual([null, [true, false]]);
    on(nav(), 100, 400);
    w.pageHas({ stays: true });
    expect([ghost(), carry()], "nor one that failed").toEqual([null, [true, false, true, false]]);
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: data() });
    // The dark card over the room it opens, and the tile over the empty favorites.
    const tell = w.retell((s) => ({ ...inSpace(s, { favorites: [], favoritesCard: true }) }));
    w.place({ ...told, carries: true });
    begins(); on(nav(), 100, 400);
    expect(document.querySelector(".ghost .dragCard, .ghost .favorite")).toBeNull();
    tell({ ...w.now, panes: { panes: [], pins: [], dividers: [], pill: 0, pillHover: 0, glow: false, region: { frame: { x: 0, y: 0, width: 100, height: 100 } } } });
    expect(document.querySelector(".ghost .dragCard")?.textContent).toBe("a");
    tell({ ...w.now, panes: undefined });
    on(document.querySelector("aside .card")!, 100, 100);
    expect([document.querySelector(".ghost .dragCard"), !!document.querySelector(".ghost .favorite")]).toEqual([null, true]);
    expect(mac("Sidebar/List/SpaceColumnView")).toContain("NSColor.white.withAlphaComponent(0.47).setFill()");
    expect(css("Ghost.svelte", ".favorite")).toContain("rgb(255 255 255 / 0.47)");
  });
  it("slides a space's icon back that was let go near its place, and opens it (28)", () => {
    const cell = (n: number) => document.querySelectorAll<HTMLElement>(".dock .space")[n]!;
    const id = w.now.spaces[0]!.id;
    vi.useFakeTimers();
    cell(0).setPointerCapture = () => {};
    cell(0).getBoundingClientRect = () => new DOMRect(0, 0, 34, 34);
    w.fire(cell(0), "pointerdown", { clientX: 10, clientY: 10 });
    w.fire(cell(0), "pointermove", { clientX: 16, clientY: 10 });
    expect(cell(0).style.translate).not.toBe("");
    w.fire(cell(0), "pointerup");
    w.fire(cell(0), "click");
    expect([cell(0).style.translate, cell(0).classList.contains("slides")]).toEqual(["0px", true]);
    expect(w.last("focusSpace")).toEqual({ do: "focusSpace", id });
    vi.advanceTimersByTime(151); flushSync();
    expect(cell(0).style.translate).toBe("");
    vi.useRealTimers();
  });
  it("goes nowhere beside itself, but a copy of it does", () => {
    show(list("a", "b"));
    const at = (how: MouseEventInit) => { w.fire(w.row("b"), "dragover", { clientX: 60, clientY: rowTop(1) + 4, ...how }, { dataTransfer: data() }); flushSync(); };
    lift("a");
    at({});
    expect(line()).toBeUndefined();
    at({ ctrlKey: true });
    w.fire(w.row("b"), "drop", { ctrlKey: true }, { dataTransfer: data() });
    expect(w.last("moveItem")).toMatchObject({ id: "a", n: 1, on: true });
  });
  it("leaves the list on cards, where a gap opens in its size, and floats over the pointer (7)", () => {
    const top = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "offsetTop"), high = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "offsetHeight");
    Object.defineProperty(HTMLElement.prototype, "offsetParent", { configurable: true, get() { return nav(); } });
    Object.defineProperty(HTMLElement.prototype, "offsetTop", { configurable: true, get(this: HTMLElement) { const i = rows().indexOf(this); return i < 0 ? this.matches(".fold.card") ? 41 * rows().indexOf(this.querySelector("[data-row]")!) : this.matches(".line, .new") ? -50 : 0 : 41 * i; } });
    Object.defineProperty(HTMLElement.prototype, "offsetHeight", { configurable: true, get(this: HTMLElement) { return rows().includes(this) ? 40 : this.matches(".fold.card") ? 41 * this.querySelectorAll("[data-row]").length : 0; } });
    const styled = window.getComputedStyle;
    window.getComputedStyle = ((e: Element) => ({ marginBottom: e.matches("[data-row]") ? "1px" : "0px", getPropertyValue: (n: string) => (n === "--indent" ? "16px" : "") })) as never;
    try {
      const folder = row("f", "f", { children: list("f1", "f2") });
      w.retell((s) => ({ ...inSpace(s, { today: [...list("a", "b", "c"), folder], pinned: [], favorites: [] }), cards: true }));
      const by = () => Object.fromEntries(rows().map((r) => [r.dataset.row, r.style.visibility || r.style.translate.replace("0px ", "0 ") || "0"]));
      const at = (y: number) => { const e = w.fire(nav(), "dragover", { clientX: 60, clientY: y }, { dataTransfer: data() }); flushSync(); return e; };
      lift("a");
      at(110);
      expect(by(), "its own place").toEqual({ a: "hidden", b: "0", c: "0", f: "0", f1: "0", f2: "0" });
      expect([line(), document.querySelector(`${section}.toPin`)], "no line").toEqual([undefined, expect.anything()]);
      // The lower part of c, at rest: it goes after it, and stays there though c is drawn 41 higher.
      at(rowTop(2) + 35); at(rowTop(2) + 35);
      expect(by()).toEqual({ a: "hidden", b: "0 -41px", c: "0 -41px", f: "0", f1: "0", f2: "0" });
      // In the open folder, whose card grows.
      at(rowTop(4) + 35);
      expect(by()).toMatchObject({ f1: "0 -41px", f2: "0" });
      expect(document.querySelector<HTMLElement>(`${section}[data-box]`)!.style.top).toBe("-41px");
      w.fire(nav(), "drop", {}, { dataTransfer: data() });
      expect(w.last("moveItem")).toEqual({ do: "moveItem", id: "a", url: "f", n: 1 });
      expect(by(), "until the shell has moved it").toMatchObject({ a: "hidden", f1: "0 -41px" });
      // A closed folder a rest opens under it: its card is where the gap has it, without a move of the pointer.
      const state = (expanded: boolean) => ({ ...inSpace(w.now, { today: [...list("a", "b", "c"), { ...folder, id: "g", title: "g", expanded }], pinned: [], favorites: [] }), cards: true });
      const tell = w.retell(() => state(false));
      lift("a");
      at(rowTop(3) + 20);
      tell(state(true));
      expect(document.querySelector<HTMLElement>(`${section}[data-box=g]`)!.style.top).toBe("-41px");
    } finally {
      window.getComputedStyle = styled;
      delete (HTMLElement.prototype as { offsetParent?: unknown }).offsetParent;
      if (top) Object.defineProperty(HTMLElement.prototype, "offsetTop", top);
      if (high) Object.defineProperty(HTMLElement.prototype, "offsetHeight", high);
    }
  });
  it("opens a tab whose click slipped into a drag of its own row (#7)", () => {
    show(list("a", "b"));
    lift("b");
    over("b", 0.6);
    w.fire(w.face("b"), "drop", {}, { dataTransfer: data() });
    expect([w.last("selectTab"), w.last("moveItem")]).toEqual([{ do: "selectTab", id: "b" }, undefined]);
  });
  it("lights no row under the pointer that carries it (21)", async () => {
    show(list("a", "b"));
    lift("a");
    await new Promise((r) => setTimeout(r));
    flushSync();
    expect(w.row("a").classList.contains("dragged")).toBe(true);
    expect(css("TabRow.svelte", ".row.dragged")).toBe("scale: 1;");
    expect(css("TabRow.svelte", ".dragged:not(.selected):hover > .close, .dragged:hover .region, .dragged:hover .tabs")).toBe("display: none;");
    // Off the lists it is whole again.
    over("b", 0.9);
    expect(w.row("a").classList.contains("dim")).toBe(true);
    w.fire(document.querySelector(".spaces")!, "dragleave", {}, { dataTransfer: data() });
    expect(w.row("a").classList.contains("dim")).toBe(false);
  });
});

describe("a press on a tab [SidebarRowPress]", () => {
  const w = theWindow();
  const press = (title: string, at: MouseEventInit = { detail: 1 }) => { w.sent = []; w.fire(w.face(title), "mousedown", at); return w.sent.filter((c) => c.do !== "sidebarHold"); };
  it("opens it before it is let go, once", () => {
    w.retell((s) => inSpace(s, { today: [row("a", "a"), row("b", "b")] }));
    expect(press("b")).toEqual([{ do: "selectTab", id: "b", title: "press" }]);
    w.sent = [];
    w.fire(w.face("b"), "click", { detail: 1 });
    expect(w.sent).toEqual([]);
    // From the keyboard there is no press.
    w.fire(w.face("b"), "click", { detail: 0 });
    expect(w.sent).toEqual([{ do: "selectTab", id: "b" }]);
  });
  it("waits for the release where a click does something else, or a drag may", () => {
    w.retell((s) => ({ ...inSpace(s, { today: [row("a", "a"), row("b", "b"), row("c", "c")] }), picks: { ids: ["a", "b"], today: [], pinned: [] } }));
    for (const held of [{ ctrlKey: true }, { shiftKey: true }, { altKey: true }]) expect(press("c", { detail: 1, ...held })).toEqual([]);
    expect([press("c", { detail: 2 }), press("c", { detail: 1, button: 2 }), press("a")]).toEqual([[], [], []]);
    expect(press("c")).toHaveLength(1);
  });
  it("leaves the split on screen where it is, for a drag into it", () => {
    const frame = { x: 0, y: 0, width: 1, height: 1 }, pane = (id: string) => ({ id, title: id, frame, focused: id === "a", empty: false, options: [] });
    w.retell((s) => ({ ...inSpace(s, { today: [row("a", "a"), row("b", "b"), row("c", "c")] }), panes: { panes: [pane("a"), pane("b")], pins: [], dividers: [], pill: 1, pillHover: 1, glow: false } }));
    expect([press("c"), press("a").length]).toEqual([[], 1]);
    w.fire(w.face("c"), "mousedown", { detail: 1 });
    w.fire(w.face("c"), "click", { detail: 1 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: "c" });
  });
});

describe("the room a tab opens over the page [ShellView.setDropPreview]", () => {
  const w = theWindow();
  it("grows from a sliver at its middle, along the split, and slides", () => {
    const pane = { id: "a", title: "a", frame: { x: 0, y: 0, width: 100, height: 300 }, focused: true, empty: false, options: [] };
    w.retell((s) => ({ ...s, panes: { panes: [pane], pins: [], dividers: [], pill: 1, pillHover: 1, glow: false, region: { frame: { x: 110, y: 0, width: 100, height: 300 }, label: "Add Right Split", sideways: true } } }));
    const room = document.querySelector<HTMLElement>(".panes > .region")!;
    expect([room.classList.contains("sideways"), room.style.getPropertyValue("--midX"), room.textContent]).toEqual([true, "160px", "Add Right Split"]);
    const from = core("SplitPaneLayout"), [ms, curve] = [number(from, "dropSlotDuration"), from.match(/dropSlotCurve[^=]*= \[([^\]]*)\]/)![1]];
    expect(readFileSync("src/Panes.svelte", "utf8")).toContain(`.panes > .region { transition: left ${ms}s, top ${ms}s, width ${ms}s, height ${ms}s, opacity ${ms}s; transition-timing-function: cubic-bezier(${curve})`);
  });
});
