// Small things of the sidebar that show all day, next to the Mac's.
import { flushSync, tick } from "svelte";
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Row, ShellState } from "../src/host";
import { cells, cut, cutMask } from "../src/favorites";
import { comes, peekSpring } from "../src/motion";
import { core, css, mac, number } from "./mac";
import { inSpace, row, theWindow } from "./window";

const w = theWindow();
const one = (selector: string) => document.querySelector<HTMLElement>(selector);
const moving = () => { window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList; };
afterEach(() => { vi.useRealTimers(); });

describe("the row of arrows", () => {
  it("↻ turns to ✕ half a second into a load, and stops it", () => {
    vi.useFakeTimers();
    const tell = w.retell((s) => ({ ...s, loading: true })), last = () => one("aside .nav")!.lastElementChild as HTMLElement;
    vi.advanceTimersByTime(499);
    flushSync();
    expect(last().getAttribute("aria-label")).toBe("Reload");
    vi.advanceTimersByTime(2);
    flushSync();
    expect(last().getAttribute("aria-label")).toBe("Stop");
    w.fire(last(), "click");
    expect(w.last("perform")).toEqual({ do: "perform", title: "stop" });
    tell({ ...w.now, loading: false });
    expect(last().getAttribute("aria-label")).toBe("Reload");
    w.fire(last(), "click");
    expect(w.last("perform")).toEqual({ do: "perform", title: "reload" });
    expect(number(core("RefreshButton"), "stopDelay")).toBe(0.5);
  });
});

describe("the dock", () => {
  it("rests at the Mac's ink, and takes all of it under the pointer", () => {
    expect(mac("Sidebar/List/SidebarView")).toContain("let opacity = 0.45 + 0.55 * ink");
    expect(css("Dock.svelte", ".space")).toContain("--ink: 0; filter: saturate(calc(0.2 + 0.8 * var(--ink))); opacity: calc(0.45 + 0.55 * var(--ink))");
    expect(css("Dock.svelte", ".space:hover")).toContain("--ink: 1");
    expect(css("Dock.svelte", ".space.current")).toContain("--ink: 1");
  });
  it("the space two fingers bring takes the ink of the one they leave", () => {
    w.retell((s) => s);
    const over = one("aside")!, ink = () => [...document.querySelectorAll<HTMLElement>(".dock .space")].map((e) => e.style.getPropertyValue("--ink"));
    expect(ink()).toEqual(["", ""]);
    w.fingers({ phase: "began", touch: true });
    for (let i = 0; i < 10; i++) over.dispatchEvent(new WheelEvent("wheel", { deltaX: 10, deltaY: 0, bubbles: true, cancelable: true }));
    flushSync();
    const [left, came] = ink().map(Number);
    expect(came).toBeGreaterThan(0.05);
    expect(left! + came!).toBeCloseTo(1);
  });
});

describe("a favorite", () => {
  const mail = (more: Partial<Row>) => (s: ShellState) => inSpace(s, { favorites: [row("mail", "Mail", more)] });
  it("has a dot while something in it is unread, but not open or counting down", () => {
    const tell = w.retell(mail({ unread: true }));
    expect(one(".favorites .unread")).toBeTruthy();
    tell(inSpace(mail({ unread: true })(w.now), { selectedTab: "mail" }));
    expect(one(".favorites .unread")).toBeNull();
    tell(inSpace(mail({ unread: true, countdown: "3m" })(w.now), { selectedTab: undefined }));
    expect(one(".favorites .unread")).toBeNull();
  });
});

describe("a split kept as a favorite", () => {
  it("is cut into its panes' cells, as the Mac's tile", () => {
    expect(core("FavoriteTileCells")).toContain(`cut: CGFloat = ${cut}`);
    expect(cells(100, 3)).toEqual([[0, 32], [34, 66], [68, 100]]);
    expect(cells(47, 2)).toEqual([[0, 23], [25, 47]]);
    expect(cutMask(cells(47, 2), true)).toBe("linear-gradient(180deg, #000 0px 23px, transparent 23px 25px, #000 25px)");
  });
  it("shows each page's icon, opens the pane pressed, and is lit with either", () => {
    w.retell((s) => inSpace(s, { selectedTab: "p2", favorites: [{ ...row("s", "Two"), url: undefined, split: { vertical: false, named: false, full: false }, children: [row("p1", "One"), row("p2", "Other")] }] }));
    const tile = one("[data-tile=s]")!;
    expect(tile.classList.contains("selected")).toBe(true);
    expect(tile.style.getPropertyValue("--openFill")).not.toBe("");
    expect([...tile.querySelectorAll<HTMLElement>("[data-pane]")].map((e) => e.dataset.pane)).toEqual(["p1", "p2"]);
    w.fire(tile.querySelector("[data-pane=p1]")!, "click");
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: "p1" });
  });
});

describe("a tab whose page opened a Peek", () => {
  it("wears its page's icon: over a favorite's corner, a split's too, and at a row's end", () => {
    expect(peekSpring.outMs / 1000).toBe(number(core("FavoritePeekBadgeMotion"), "outDuration"));
    expect(core("FavoritePeekBadgeMotion")).toContain("inResponse: Double = 0.4");
    expect(core("FavoritePeekBadgeMotion")).toContain("inDampingRatio: Double = 0.6");
    const peek = "https://b.example/", split = { ...row("s", "Two"), url: undefined, split: { vertical: false, named: false, full: false }, children: [row("p1", "One"), { ...row("p2", "Other"), peek }] };
    const tell = w.retell((s) => inSpace(s, { favorites: [{ ...row("f", "F"), peek }, split, row("g", "G")], today: [{ ...row("t", "T"), peek }] }));
    expect([...document.querySelectorAll("section:not([inert]) [data-tile]")].map((e) => !!e.querySelector(".peek"))).toEqual([true, true, false]);
    expect(document.querySelectorAll("section:not([inert]) nav .row .peek")).toHaveLength(1);
    tell(inSpace(w.now, { favorites: [row("f", "F")], today: [row("t", "T")] }));
    expect(one("section:not([inert]) .peek")).toBeNull();
  });
});

describe("the address", () => {
  it("slides its words as the magnifier comes or goes", () => {
    moving();
    expect(core("SidebarAddressField")).toContain("slideDuration = 0.11");
    const tell = w.retell((s) => inSpace(s, { selectedTab: "a", today: [row("a", "A")] })), ran: unknown[] = [];
    const animate = vi.spyOn(Element.prototype, "animate").mockImplementation((frames, how) => { ran.push([frames, how]); return {} as Animation; });
    try {
      tell(inSpace(w.now, { selectedTab: undefined }));
      expect(ran).toContainEqual([[{ translate: "-21px 0" }, { translate: "0 0" }], { duration: 110, easing: "ease-out" }]);
    } finally { animate.mockRestore(); }
  });
  it("its magnifier alone fades: it comes in dimmed, and is gone halfway through the slide", async () => {
    moving();
    const said = /static let (\w+) = GlassFade\(from: ([\d.]+), to: ([\d.]+), seconds: ([\w./ ]+)\)/g, fades = Object.fromEntries([...core("SidebarAddressField").matchAll(said)].map(([, name, from, to, s]) => [name, { from: Number(from), to: Number(to), ms: s === "slideDuration / 2" ? 55 : Number(s) * 1000 }]));
    const ran: { of: string; first: Keyframe; last: Keyframe; ms: unknown }[] = [];
    const tell = w.retell((s) => inSpace(s, { selectedTab: "a", today: [row("a", "A")] }));
    const animate = vi.spyOn(Element.prototype, "animate").mockImplementation(function (this: Element, frames, how) {
      const all = frames as Keyframe[];
      if (all.some((f) => "opacity" in f)) ran.push({ of: this.className.toString(), first: all[0]!, last: all.at(-1)!, ms: (how as KeyframeAnimationOptions).duration });
      return { cancel() {}, set onfinish(then: (() => void) | null) { if (then) queueMicrotask(then); } } as unknown as Animation;
    });
    try {
      tell(inSpace(w.now, { selectedTab: undefined }));
      expect(ran.map((r) => [r.of.split(" ")[0], Number(r.first.opacity), Number(r.last.opacity), r.ms])).toEqual([["glass", fades.glassArrives!.from, fades.glassArrives!.to, fades.glassArrives!.ms]]);
      ran.length = 0;
      tell(inSpace(w.now, { selectedTab: "a" }));
      await tick();
      const out = ran.filter((r) => r.of.startsWith("glass") && r.ms === fades.glassLeaves!.ms);
      expect(out.map((r) => [Number(r.first.opacity), Number(r.last.opacity), r.last.translate])).toEqual([[fades.glassLeaves!.from, fades.glassLeaves!.to, "-21px 0"]]);
    } finally { animate.mockRestore(); }
  });
  it("its magnifier called back while it leaves is in its place again", async () => {
    moving();
    const tell = w.retell((s) => inSpace(s, { selectedTab: undefined, today: [row("a", "A")] }));
    // It never ends: the way out lasts until the next state.
    const animate = vi.spyOn(Element.prototype, "animate").mockImplementation(() => ({ cancel() {}, currentTime: 20 }) as unknown as Animation);
    const glass = one("[data-address] .glass")!;
    try {
      tell(inSpace(w.now, { selectedTab: "a" }));
      await tick();
      expect([glass.isConnected, glass.style.position]).toEqual([true, "absolute"]);
      tell(inSpace(w.now, { selectedTab: undefined }));
      await tick();
      expect([one("[data-address] .glass") === glass, glass.style.position, glass.style.left]).toEqual([true, "", ""]);
    } finally { animate.mockRestore(); }
  });
});

describe("pinned extensions, with the address in the sidebar", () => {
  const tile = (id: string) => ({ id, name: id, icon: "AAAA", pinned: true, ringed: false, menu: [[{ action: "unpin", title: "Unpin" }]] });
  it("are in its field while they fit, before its link", () => {
    w.retell((s) => ({ ...s, sidePins: { tiles: [tile("Buoy"), tile("Anchor")] } }));
    const field = one("[data-address]")!, pins = [...field.querySelectorAll<HTMLElement>(".pin")];
    expect(pins.map((e) => e.getAttribute("aria-label"))).toEqual(["Buoy", "Anchor"]);
    expect(pins[1]!.compareDocumentPosition(field.querySelector(".link")!) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    w.fire(pins[0]!, "click");
    expect(w.last("extensionAct")).toEqual({ do: "extensionAct", url: "Buoy", title: "run" });
    expect(w.last("address")).toBeUndefined();
    expect(w.last("popupAt")).toBeTruthy();
    expect(w.menu(pins[0]!)).toEqual(["Unpin"]);
  });
  it("are else a grid over the favorites", () => {
    w.retell((s) => ({ ...s, sidePins: { tiles: [tile("Buoy"), tile("Anchor")], grid: { columns: 2, gap: 8, icon: 18 } } }));
    expect(one("[data-address] .pin")).toBeNull();
    const grid = one("section .tools")!;
    expect(grid.style.gridTemplateColumns).toBe("repeat(2, 1fr)");
    expect(grid.querySelectorAll(".pin.tiled")).toHaveLength(2);
    expect(grid.parentElement!.firstElementChild).toBe(grid);
  });
});

describe("the list", () => {
  it("has a thin knob while it scrolls, and a line at each edge rows are hidden past", () => {
    vi.useFakeTimers();
    try {
      w.retell((s) => inSpace(s, { palette: { ...s.spaces[0]!.palette, dark: false } }));
      const list = one("section:not([inert]) nav")!, knob = () => list.parentElement!.querySelector<HTMLElement>(".knob")!, line = (edge: string) => list.parentElement!.querySelector(`[data-edge=${edge}]`)!.classList.contains("past");
      Object.defineProperties(list, { clientHeight: { value: 100 }, scrollHeight: { value: 424 }, offsetTop: { value: 50 }, offsetWidth: { value: 240 } });
      Object.defineProperty(list.querySelector(".rest")!, "offsetTop", { value: 400 });
      const to = (y: number) => { list.scrollTop = y; list.dispatchEvent(new Event("scroll")); flushSync(); };
      expect(knob().classList.contains("shown")).toBe(false);
      to(150);
      expect(knob().classList.contains("shown") && line("top") && line("bottom")).toBe(true);
      expect(knob().style.left).toBe("233px");
      to(300);
      expect(line("top") && !line("bottom")).toBe(true);
      to(0);
      expect(!line("top") && line("bottom")).toBe(true);
      vi.advanceTimersByTime(600);
      flushSync();
      expect(knob().classList.contains("shown")).toBe(false);
      const scroller = mac("Sidebar/List/SpaceListView");
      expect(scroller).toContain("x: bounds.maxX - 7, y: knob.minY + 2, width: 4");
      expect(css("ScrollEdge.svelte", ".knob")).toContain("rgb(0 0 0 / 0.3)");
      expect(css("ScrollEdge.svelte", ".knob.dark")).toContain("rgb(255 255 255 / 0.49)");
    } finally { vi.useRealTimers(); }
  });
  it("goes to a tab out of view in the rows' time, as little as it takes", () => {
    moving();
    const frames: FrameRequestCallback[] = [];
    vi.stubGlobal("requestAnimationFrame", (f: FrameRequestCallback) => frames.push(f));
    try {
      const list = document.createElement("nav"), tab = list.appendChild(document.createElement("div"));
      Object.defineProperties(list, { clientHeight: { value: 100 }, scrollHeight: { value: 400 } });
      list.getBoundingClientRect = () => ({ top: 0, bottom: 100 }) as DOMRect;
      tab.getBoundingClientRect = () => ({ top: 150, bottom: 190 }) as DOMRect;
      const start = performance.now();
      comes(tab);
      frames.shift()!(start + 60);
      expect(list.scrollTop).toBeGreaterThan(0);
      expect(list.scrollTop).toBeLessThan(90);
      frames.shift()!(start + 1000);
      expect(list.scrollTop).toBe(90);
      expect(frames).toHaveLength(0);
      tab.getBoundingClientRect = () => ({ top: 20, bottom: 60 }) as DOMRect;
      expect(comes(tab)).toBeUndefined();
    } finally { vi.unstubAllGlobals(); }
  });
});

describe("what answers the press", () => {
  it("is a tab's row, not a folder's, nor the row whose ✕ is held", () => {
    expect(css("TabRow.svelte", ".row:not(.folder):has(> .open:active, > :global(.split) :is(:global(.open), :global(.named)):active)")).toBe(`scale: ${/row == .favorite \? 0.99 : ([\d.]+)/.exec(core("SidebarRowPress"))![1]};`);
    expect(css("TabRow.svelte", ".row:active")).toBe("");
    expect(css("Sidebar.svelte", ".new:active")).toBe("scale: 0.992;");
  });
  it("and a row's small buttons, the fill giving under the glyph", () => {
    const plain = [...document.querySelectorAll("aside nav .close, aside .more, aside .sound")];
    expect(plain.length).toBeGreaterThan(2);
    expect(plain.filter((b) => !b.classList.contains("presses"))).toEqual([]);
  });
  it("Alt makes a split's ✕ the button that takes the tab out of it", () => {
    const panes = [row("p", "P"), row("q", "Q")];
    w.retell((s) => inSpace(s, { today: [{ ...row("s", "S", { children: panes }), folder: false, split: {} } as Row], selectedTab: "p" }));
    expect(one("[data-mark=separate]")).toBeNull();
    w.key("Alt", 18, { altKey: true });
    expect(document.querySelectorAll("[data-mark=separate]")).toHaveLength(2);
    window.dispatchEvent(new KeyboardEvent("keyup", { key: "Alt" }));
    flushSync();
    expect(one("[data-mark=separate]")).toBeNull();
  });
});

describe("the Library", () => {
  it("has the caret in its search as it comes in", () => {
    w.tell({ do: "library", title: "open" });
    expect(document.activeElement).toBe(one(".search input"));
  });
  it("the + of its spaces trades its colours", () => {
    expect(css("SpaceCards.svelte", ".plus:hover")).toContain("background: var(--addInk); color: var(--addFill)");
  });
});

describe("looks", () => {
  it("an icon's corners are 22 % of its side", () => {
    expect(mac("Sidebar/List/SidebarRowViews")).toMatch(/0\.22/);
    expect(css("Favicon.svelte", "img")).toBe("border-radius: 22%;");
  });
  it("the address's buttons fade both ways", () => {
    expect(css("Address.svelte", ".link, .sites")).toContain("opacity: 0; transition: opacity 0.15s, display 0.15s allow-discrete");
  });
  it("the page's shadow is one, with a bar or without, with a page or none", () => {
    expect(css("App.svelte", "main")).toContain("box-shadow: 0 0.8px 7.2px rgb(0 0 0 / 0.26)");
    expect(css("Panes.svelte", ".pane.empty")).not.toContain("box-shadow");
  });
});

describe("the sidebar player's controls", () => {
  it("are where Arc has them across the card, whatever its width [PlayerControlsRow]", () => {
    const source = core("PlayerControlsRow"), slots = /slots: \[Double\] = \[([^\]]*)\]/.exec(source)![1]!.split(",").map(Number), leading = number(source, "leading"), trailing = number(source, "trailing");
    const left = (of: string) => /(?:^|; )left: ([^;]+);/.exec(css("Player.svelte", of))![1]!;
    for (const width of [164, 282, 400]) {
      const gap = (width - leading - trailing - slots.reduce((a, b) => a + b)) / (slots.length - 1);
      const middles = slots.map((slot, i) => leading + slots.slice(0, i).reduce((a, b) => a + b, 0) + i * gap + slot / 2);
      const at = (of: string) => Number(new Function(`return ${left(of).replace(/calc/g, "").replace(/100%/g, String(width)).replace(/px/g, "")}`)());
      expect([at(".icon") + 8, at(".previous"), at(".play"), at(".next"), at(".loud")].map((x) => x.toFixed(3)), `${width}`).toEqual(middles.map((x) => x.toFixed(3)));
    }
  });
});
