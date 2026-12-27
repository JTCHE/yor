import { EditorView } from "@codemirror/view";
import { flushSync, mount, unmount } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { addressFor, shownAddress } from "../src/address";
import App from "../src/App.svelte";
import { codeReady } from "../src/BoostEditor.svelte";
import { demoHost, demoPlayer } from "../src/demo";
import { callCentres, islandPlaces, openLayout, places, progress, restCall, restHeight } from "../src/player";
import islandSamples from "./island-samples.json";
import switcherText from "../src/Switcher.svelte?raw";
import { favoriteColumns, favoriteGrid } from "../src/favorites";
import { engineHost, type Command, type HomeState, type Host, type LittleState, type PeekState, type Row, type ShellState, type WindowTold } from "../src/host";
import { arc, look as boostLook, sparkAt, star } from "../src/boosts";
import { rightAlt, shellKey } from "../src/keys";
import { layBar } from "../src/toolbar";
import type { BarItem } from "../src/host";
import { icon as mediaIcon, inPanel, inTile, look as mediaLook, onto, overhang, panelIn, tileSide } from "../src/media";
import { cardSlot, cardsWidth, column, GlyphMotion, libraryWidth, pageWidth, rail } from "../src/library";
import { css } from "./mac";
import { bezier, springAt } from "../src/motion";
import { type Box, buttonsBeside, cardIn, closing, look, type Moment, opening, popAt, pulled, settling, springEase, standing, stands, still, swipedAway, Tug } from "../src/peek";
import { under } from "../src/hangs";
import { frame as introAt } from "../src/intro";
import introSamples from "./intro-samples.json";
import samples from "./peek-samples.json";
import { colours as oneColour } from "../src/picture";
import { landed, mean, tabsOrFile } from "../src/home";
import { order, pieces } from "../src/mark";
import { hole, shape, turned } from "../src/folder";
import { found, known, more, search, suggestions } from "../src/symbols";
import symbolSamples from "./symbol-samples.json";

/** Svelte keeps the first it makes. `tell` says an element's size changed. */
class Sizes {
  private static made = new Set<Sizes>();
  private on = new Set<Element>();
  constructor(private then: ResizeObserverCallback) { Sizes.made.add(this); }
  observe(e: Element) { this.on.add(e); }
  unobserve(e: Element) { this.on.delete(e); }
  disconnect() { this.on.clear(); }
  static tell(e: Element) { for (const s of this.made) if (s.on.has(e)) s.then([{ target: e }] as unknown as ResizeObserverEntry[], s as unknown as ResizeObserver); }
}

describe("addressFor", () => {
  it.each([
    ["example.com", "https://example.com"], ["example.com/a b", "https://www.google.com/search?q=example.com%2Fa%20b"],
    ["localhost:5173", "http://localhost:5173"], ["192.168.1.1/admin", "http://192.168.1.1/admin"],
    ["https://a.b/c", "https://a.b/c"], ["chrome://extensions", "chrome://extensions"],
    ["chat noir", "https://www.google.com/search?q=chat%20noir"], ["3.14", "https://www.google.com/search?q=3.14"],
    ["moi@example.com", "https://www.google.com/search?q=moi%40example.com"], ["été.fr", "https://été.fr"],
  ])("%s", (typed, url) => expect(addressFor(typed)).toBe(url));
  it("nothing typed opens nothing", () => expect(addressFor("  ")).toBeUndefined());
  it("shows the site", () => {
    expect(shownAddress("https://www.example.com/a?b")).toBe("example.com");
    expect(shownAddress(undefined)).toBe("");
    expect(shownAddress("chrome://settings/privacy")).toBe("yor://settings");
  });
});

describe("the first launch's intro", () => {
  // The Mac's beats, stage and cover, from CraCore's own frames (DesktopIntro.samples); what plays in them is Yor's mark.
  it.each(introSamples.map((s) => [s.t, s.skippedAt, s] as const))("%f s, skipped at %s", (t, skipped, s) => {
    const f = introAt(t, skipped ?? undefined), near = (a: number, b: number) => expect(Math.abs(a - b)).toBeLessThan(0.002);
    expect([f.dots.length > 0, f.pieces.length > 0, f.ended]).toEqual([s.dots.length > 0, s.strokes.length > 0, s.ended]);
    near(f.stage, s.stage); near(f.show, s.show);
    [f.cover.mark, f.cover.title, f.cover.body, f.cover.button].forEach((v, i) => near(v, s.cover[i]!));
    if (f.dots.length) order.forEach((k, i) => { const d = f.dots[k]!, w = s.dots[i]!; near(d.size, w.size); near(d.opacity, w.opacity); near(d.ripple, w.ripple); near(d.rippleOpacity, w.rippleOpacity); });
  });
  it("brings the arms in, then the foot, and leaves the mark on the cover", () => {
    const [stem, left, right] = [0, 1, 2].map((i) => introAt(3).pieces[i]!.grown) as [number, number, number];
    expect(left >= right && right > stem).toBe(true);
    // Whole: every piece in the mark's own place, 168 px in the middle, then the cover's 56.
    for (const [t, x, y, size] of [[3.5, 464, 272, 168], [5, 60, 178, 56]] as const) for (const p of introAt(t).pieces) {
      expect(p.grown).toBe(1);
      expect([p.x, p.y, p.scale * 64].map((v) => Math.round(v))).toEqual([x - size / 2, y - size / 2, size]);
    }
  });
});

describe("a folder's glyph", () => {
  it("turns about its bottom left as the Mac's does", () => {
    expect(turned(false, true)).toBe("perspective(343.295px) translateX(3px) rotateY(32deg) rotateX(-30deg)");
    expect(turned(true, true)).toContain("rotateX(28deg)");
    expect(turned(true, false)).toContain("translateX(0px) rotateY(0deg) rotateX(0deg)");
    expect(shape(1).line).toBe(1); expect(shape(2).line).toBe(1.5);
  });
  it("cuts its front out of a see-through back", () => {
    const at = (open: boolean) => hole(open).split(", ").slice(6, -1).map((p) => p.split(" ").map(parseFloat));
    // Shut: the front, 16 × 12 at the bottom.
    const [xs, ys] = [0, 1].map((k) => at(false).map((p) => p[k]!));
    expect([Math.min(...xs!), Math.max(...xs!), Math.min(...ys!), Math.max(...ys!)]).toEqual([0, 16, 4, 16]);
    expect(at(true)).toHaveLength(at(false).length);
    // Open: 3 pt on, narrower, and lower.
    const open = at(true); expect(Math.max(...open.map((p) => p[0]!))).toBeLessThan(20); expect(Math.min(...open.map((p) => p[1]!))).toBeGreaterThan(5);
  });
});

describe("symbols", () => {
  it("draws every icon the picker offers, each its own way", async () => {
    expect(suggestions).toHaveLength(120);
    expect(suggestions.filter((s) => !known(s)?.[1].includes("<"))).toEqual([]);
    expect(new Set(suggestions.map((s) => known(s)![1])).size).toBe(120);
    // One of the Mac's own that no other set has is drawn by what comes close, and an unknown one by something.
    const all = await more();
    expect(found(all, "folder.fill.badge.gearshape")).not.toEqual(found(all, "nonsense"));
    // An older space's icon, which the picker no longer has.
    expect(all.near["archivebox.fill"]).toBe("archive|fill");
    expect(found(all, "nonsense")[1]).toContain("<");
  });
  it.each(symbolSamples.map((s) => [s.query, s.scope, s.found] as const))("finds “%s” in %s as the Mac does", async (query, scope, want) => {
    const all = await more(), drawn = new Set([...suggestions, ...all.rows.map(([n]) => n)]);
    expect(search(all, query, scope)).toEqual(want.filter((n) => drawn.has(n)));
  });
  it("tells a picture of one colour", () => {
    expect(oneColour([10, 10, 10, 255, 30, 12, 9, 200, 255, 0, 0, 20])).toBe(true);
    expect(oneColour([10, 10, 10, 255, 60, 12, 9, 200])).toBe(false);
    expect(oneColour([10, 10, 10, 0])).toBe(false);
  });
});

describe("favorites", () => {
  // The cases FavoritesLayout documents from Arc: one fills the row, five go 3 + 2, nine 3 × 3, four at 200 pt 2 × 2.
  it.each([[1, 312, 1], [4, 312, 4], [5, 312, 3], [9, 312, 3], [4, 200, 2], [0, 312, 4], [3, 40, 1]])(
    "%i in %i pt: %i across", (count, width, columns) => expect(favoriteColumns(count, width)).toBe(columns));
  // FavoritesLayout's: a 230 pt sidebar fits five of eight, 32 pt at least and square.
  it("puts more in a row than Arc, and stretches a short last one", () => {
    expect(favoriteColumns(3, 214, 8)).toBe(5);
    expect(favoriteGrid(8, 484, 8)).toEqual({ tracks: 8, gap: 6, height: 47, span: 1, short: 8, wide: 1 });
    expect(favoriteGrid(8, 214, 5).height).toBe(38);
    expect(favoriteGrid(10, 312, 4, true)).toEqual({ tracks: 8, gap: 8, span: 2, short: 8, wide: 4 });
    expect(favoriteGrid(8, 312, 4, true)).toMatchObject({ tracks: 4, span: 1, wide: 1 });
  });
});

describe("the engine", () => {
  it("gets commands and tells the state", () => {
    const got: string[] = [];
    window.craEngine = { send: (json) => got.push(json) };
    try {
      const host = engineHost()!;
      let state: ShellState | undefined;
      host.listen((s) => { state = s; });
      expect(got).toEqual(['{"do":"ready"}']);
      window.craEngine.onState!('{"focusedSpace":"x","spaces":[]}');
      expect(state?.focusedSpace).toBe("x");
    } finally { delete window.craEngine; }
  });
});

describe("motion", () => {
  it("starts and ends in place", () => {
    for (const ease of [bezier(0.25, 0.1, 0.25, 1)]) { expect(ease(0)).toBe(0); expect(ease(1)).toBe(1); }
  });
});

describe("the window", () => {
  let app: Record<string, unknown>;
  let sent: Command[];
  let shell: Host;
  beforeEach(() => {
    // Reduced motion on, so a row that goes is gone at once.
    window.matchMedia = (query: string) => ({ matches: query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
    window.ResizeObserver = Sizes as unknown as typeof ResizeObserver;
    // Nor a canvas to draw on.
    HTMLCanvasElement.prototype.getContext = () => null;
    // jsdom has no animations: each is over as it starts.
    Element.prototype.animate = () => {
      const animation = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0, startTime: 0, effect: null };
      queueMicrotask(() => animation.onfinish?.());
      return animation as unknown as Animation;
    };
    sent = [];
    const demo = demoHost();
    const host: Host = { listen: demo.listen, send: (c) => { if (c.do !== "sidebarHold") sent.push(c); demo.send(c); } };
    shell = demo;
    app = mount(App, { target: document.body, props: { host } });
    flushSync();
  });
  afterEach(() => unmount(app));

  const press = (key: string, keyCode: number, more: KeyboardEventInit = {}, on: EventTarget = document.body) => {
    const event = new KeyboardEvent("keydown", { key, keyCode, bubbles: true, cancelable: true, ...more });
    on.dispatchEvent(event);
    flushSync();
    return event;
  };
  /** The space left is off the screen. */
  const gone = () => vi.waitFor(() => { flushSync(); expect(document.querySelectorAll("section")).toHaveLength(1); });
  const titles = () => [...document.querySelectorAll("nav .title")].map((e) => e.textContent);
  const field = () => document.querySelector<HTMLInputElement>(".bar input")!;
  const type = (text: string, input = field(), inputType = "insertText") => {
    input.value = text;
    input.dispatchEvent(new InputEvent("input", { bubbles: true, inputType }));
    flushSync();
  };
  const click = (name: string) => { document.querySelector<HTMLElement>(`[aria-label="${name}"]`)!.click(); flushSync(); };
  const choose = (title: string) => { [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].find((e) => e.textContent!.trim() === title)!.click(); flushSync(); };
  const menuOn = (selector: string) => { document.querySelector(selector)!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync(); };

  /** The window as the shell would tell it, changed. */
  const retell = (change: (s: ShellState) => ShellState) => {
    let now: ShellState | undefined, told: ((s: ShellState) => void) | undefined;
    unmount(app);
    const host: Host = { listen: (t) => { told = t; shell.listen((s) => { now = s; }); t(change(now!)); }, send: (c) => sent.push(c) };
    app = mount(App, { target: document.body, props: { host } });
    flushSync();
    return told!;
  };

  describe("a live folder", () => {
    const story = (n: number): Row => ({ id: `story-${n}`, title: `Story ${n}`, url: `https://news.example/${n}`, folder: false, children: [], liveIcon: "cra.rss", ...(n === 1 ? { subtitle: "alice" } : {}) });
    const live: NonNullable<Row["live"]> = { icon: "cra.rss", help: "Refresh · Updated just now", menuTitle: "RSS Feed", menu: [
      [{ title: "Updated just now", note: true }, { title: "Fetch Interval", under: [[{ title: "5 minutes", action: "interval", value: "300.0" }, { title: "15 minutes", action: "interval", value: "900.0", on: true }]] }, { title: "Refresh", action: "refresh" }],
      [{ title: "Repositories", under: [[{ title: "Where from", note: true }], [{ title: "a/b", action: "repository", name: "a/b", on: true }]] }],
    ] };
    const folder = (more: Partial<Row> = {}, of: Partial<NonNullable<Row["live"]>> = {}): Row => ({ id: "news", title: "The News", folder: true, expanded: true, children: [story(1), story(2)], live: { ...live, ...of }, ...more });
    const tell = (row: Row) => retell((s) => ({ ...s, pluginIcons: { "cra.rss": "<svg xmlns='http://www.w3.org/2000/svg'><script>alert(1)</script></svg>" },
      spaces: s.spaces.map((x, i) => i ? x : { ...x, pinned: [...x.pinned, row], liveFolders: [{ title: "Documents", action: "add", name: "cra.documents" }, { title: "The News", action: "delete", id: "news", on: true }, { title: "RSS Feed…", action: "add", name: "cra.rss" }] }) }));
    const header = () => [...document.querySelectorAll<HTMLElement>("nav .row.folder")].find((e) => e.textContent!.includes("The News"))!;
    const row = (title: string) => [...document.querySelectorAll<HTMLElement>("nav .row")].find((e) => e.querySelector(".title")?.textContent === title)!;
    const asked = () => sent.filter((c) => ["liveFolder", "act", "moveItem", "combine"].includes(c.do));
    const marked = () => [...document.querySelectorAll<HTMLElement>("[role=menuitem]:has(.on)")].map((e) => e.textContent!.replace("✓", "").trim());

    it("shows its plugin's icon on the folder and its tabs, never as markup", () => {
      tell(folder());
      expect(header().querySelector(".front [data-plugin='cra.rss']")).not.toBeNull();
      expect(row("Story 2").querySelector("[data-plugin='cra.rss']")!.getAttribute("data-icon")).toBe("sidebar story-2");
      expect(document.querySelector("nav script")).toBeNull();
      expect(row("Story 1").querySelector("small")!.textContent).toBe("alice");
      expect(row("Story 2").querySelector("small")).toBeNull();
    });
    it("refreshes, spins meanwhile, and warns in place of both", () => {
      tell(folder());
      click("Refresh · Updated just now");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "refresh" });
      tell(folder({}, { busy: true, warning: { symbol: "key", help: "Sign back in to GitHub." } }));
      expect(header().querySelector("[role=progressbar]")).not.toBeNull();
      expect(header().querySelectorAll("button")).toHaveLength(1);
      tell(folder({}, { warning: { symbol: "exclamationmark.triangle", help: "Sign back in to GitHub." } }));
      click("Sign back in to GitHub.");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "warning" });
      expect(sent.some((c) => c.do === "toggleFolder")).toBe(false);
    });
    it("says why it is empty, and goes where that leads", () => {
      tell(folder({ children: [] }, { status: { text: "Nothing new" } }));
      const line = () => document.querySelector<HTMLElement>("nav .status")!;
      const before = asked().length;
      expect(line().textContent).toBe("Nothing new");
      line().click();
      expect(asked()).toHaveLength(before);
      tell(folder({ children: [] }, { status: { text: "Sign back in", url: "https://github.com/login" } }));
      line().click();
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "status" });
      tell(folder({ children: [], expanded: false }));
      expect(line()).toBeNull();
    });
    it("has the Mac's menu", () => {
      tell(folder());
      const open = () => { header().dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync(); };
      open();
      expect([...document.querySelectorAll(".veil > .menu > .rows > button, .veil > .menu > .rows > .sub > button")].map((e) => e.textContent!.trim())).toEqual(
        ["RSS Feed", "Move to", "Icon Color", "Rename…", "Copy All Links as Markdown", "Delete Live Folder"]);
      expect(document.querySelector(".menu [data-plugin='cra.rss']")).not.toBeNull();
      choose("RSS Feed");
      expect(document.querySelector(".menu .under p")!.textContent).toBe("Updated just now");
      choose("Fetch Interval");
      expect(marked()).toEqual(["15 minutes"]);
      choose("5 minutes");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "interval", url: "300.0" });
      expect(document.querySelector(".menu")).toBeNull();
      open(); choose("RSS Feed"); choose("Repositories"); choose("a/b✓");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "repository", name: "a/b" });
      open(); choose("Move to"); choose("🌙Nuit");
      expect(asked().at(-1)).toEqual({ do: "act", id: "news", title: "moveToSpace", url: "nuit" });
      open(); choose("Delete Live Folder");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "delete" });
      tell(folder({ children: [] })); open();
      expect([...document.querySelectorAll<HTMLButtonElement>(".menu button")].find((e) => e.textContent!.includes("Copy All"))!.disabled).toBe(true);
    });
    it("is made from the space's menu, where one there asks to go", () => {
      tell(folder());
      menuOn("h1");
      expect([...document.querySelectorAll(".veil > .menu > .rows > button, .veil > .menu > .rows > .sub > button")].map((e) => e.textContent!.trim()).slice(5, 8)).toEqual(["New Folder", "Live Folders", "Export “Studio” into Folder"]);
      choose("Live Folders");
      expect(marked()).toEqual(["The News"]);
      choose("RSS Feed…");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "studio", title: "add", name: "cra.rss" });
      menuOn("h1"); choose("Live Folders"); choose("The News✓");
      expect(asked().at(-1)).toEqual({ do: "liveFolder", id: "news", title: "delete" });
    });
    it("takes nothing from outside", () => {
      tell(folder());
      const fire = (on: Element, type: string, share = 0.1) => {
        on.getBoundingClientRect = () => ({ x: 0, y: 0, width: 300, height: 40, right: 300, bottom: 40, left: 0, top: 0 }) as DOMRect;
        on.dispatchEvent(Object.assign(new MouseEvent(type, { bubbles: true, cancelable: true, clientY: share * 40, clientX: 10 }), { dataTransfer: null })); flushSync();
      };
      const drop = (from: string, on: Element, share?: number) => {
        const before = asked().length;
        fire(row(from), "dragstart"); fire(on, "dragover", share); fire(document.querySelector(".spaces")!, "drop"); fire(row(from), "dragend");
        return asked().slice(before);
      };
      expect(drop("Hacker News", row("Story 1"))).toEqual([]);
      expect(drop("Hacker News", header(), 0.5)).toEqual([]);
      expect(drop("Yor — A calmer way to browse", header())).toEqual([expect.objectContaining({ do: "moveItem", url: "studio-pinned" })]);
      expect(drop("Story 2", row("Story 1"))).toEqual([{ do: "moveItem", id: "story-2", url: "news", n: 0 }]);
    });
    it("asks for its address with an example in the field", () => {
      retell((s) => ({ ...s, dialog: { title: "Add an RSS Live Folder", message: "", lines: [], icon: "none", input: "", placeholder: "https://example.com/feed.xml", requiresInput: false, held: false, spacing: [38.5, 16, 18, 30],
        width: 496, outset: 0, buttons: [{ n: 0, title: "Add Folder", key: "↩", style: "accent", leading: false }] } }));
      expect(document.querySelector<HTMLInputElement>("[role=alertdialog] input")!.placeholder).toBe("https://example.com/feed.xml");
    });
  });

  it("shows a tab another window has as its dimmed picture, and asks for it", () => {
    retell((s) => ({ ...s, elsewhere: [s.spaces[0]!.selectedTab!] }));
    const card = document.querySelector<HTMLElement>("main .elsewhere")!;
    // Nothing over it [PageElsewhere.look]: any use of the window brings the page.
    expect(card.textContent!.trim()).toBe("");
    expect(card.getAttribute("aria-label")).toBe("Open in another window");
    expect(card.querySelector("img")!.getAttribute("src")).toMatch(/^\.\/away\/W\/.+\.jpg/);
    card.dispatchEvent(new MouseEvent("pointerdown", { bubbles: true }));
    expect(sent).toContainEqual({ do: "activateWindow" });
  });

  describe("the home page", () => {
    const home = () => document.querySelector<HTMLElement>("main .home")!;
    beforeEach(() => { shell.send({ do: "openSettings", title: "general" }); shell.send({ do: "setSetting", title: "newTabOpens", url: "homePage" }); shell.send({ do: "closeSettings" }); press("t", 84, { ctrlKey: true }); sent = []; });

    it("is a New Tab with its search in the page, and the mark in its row", () => {
      expect(home().querySelector(".bar input")).toBe(document.activeElement);
      expect(field().placeholder).toBe("Search or enter address");
      expect(document.querySelectorAll(".bar")).toHaveLength(1);
      expect(home().querySelector(".rows")).toBeNull();
      expect(home().querySelector<HTMLElement>(".bar")!.style.height).toBe("117px");
      expect(home().querySelector<HTMLButtonElement>(".go")!.disabled).toBe(true);
      expect([...document.querySelectorAll("nav svg[data-icon] path")].map((p) => p.getAttribute("d"))).toEqual(order.map((i) => pieces[i]));
      // The bar fills this tab: the New Tab row isn't the one it makes.
      expect(document.querySelector("nav .new.active")).toBeNull();
      expect(document.querySelector("main")!.style.background).toBe("rgba(255, 255, 255, 0.8)");
    });
    it("is its search alone in a window with no tab", () => {
      retell((s) => ({ ...s, home: { ...s.home!, alone: true, sites: [], ask: undefined, tip: undefined } }));
      expect(home().querySelector(".bar input")).not.toBeNull();
      expect(home().querySelectorAll(".mark, .corner, .tip, .ask, .site")).toHaveLength(0);
      home().dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync();
      expect(document.querySelector("[role=menu]")).toBeNull();
    });
    it("sets what a row is of apart from its title", () => {
      const rows = [{ id: "one", kind: "tab" as const, title: "One", trailing: "Personal", detail: "one.example" }, { id: "go", kind: "tab" as const, title: "Go to", space: { emoji: "🌙" }, pill: "Nuit" }, { id: "after", kind: "tab" as const, title: "", space: { emoji: "🌙" }, pill: "Gece", tail: "Alanına Odaklan" }];
      const titles = () => [...document.querySelectorAll(".bar .row .title")].map((e) => e.textContent);
      retell((s) => ({ ...s, bar: { ...s.bar!, rows } as ShellState["bar"] }));
      expect(titles()).toEqual(["One — Personal", "Go to 🌙 Nuit", " 🌙 Gece Alanına Odaklan"]);
    });
    it("lists what is found in the bar, and its cards step back", () => {
      type("arch");
      expect(sent).toContainEqual({ do: "barQuery", title: "arch", on: true });
      expect(home().querySelectorAll(".row").length).toBeGreaterThan(0);
      const n = home().querySelectorAll(".row").length;
      expect(home().querySelector<HTMLElement>(".bar")!.style.height).toBe(`${117 + n * 40 - 4 + 12}px`);
      expect(home().querySelectorAll(".site.back")).toHaveLength(3);
      home().querySelector<HTMLElement>(".go")!.click();
      expect(sent).toContainEqual({ do: "barReturn", on: false });
    });
    it("opens another tab, or a file", () => {
      const chip = home().querySelector<HTMLElement>(".chip")!;
      chip.click(); flushSync();
      const rows = () => [...document.querySelectorAll<HTMLElement>(".menu > .rows > *")];
      expect(rows().slice(-2).map((r) => r.textContent)).toEqual(["", "Open File…"]);
      expect(rows().length).toBeGreaterThan(2);
      expect(rows().at(-1)!.querySelector("svg")).not.toBeNull();
      rows().at(-1)!.click(); flushSync();
      expect(sent).toContainEqual({ do: "home", title: "openFile" });
      expect(tabsOrFile({ tabs: [] } as unknown as HomeState).map((r) => r !== "line" && r.title)).toEqual(["Open File…"]);
    });
    it("closes its search by a click elsewhere, and a key starts it again", () => {
      home().dispatchEvent(new MouseEvent("pointerdown", { bubbles: true }));
      flushSync();
      expect(sent).toContainEqual({ do: "barClose" });
      expect(field()).toBeNull();
      expect(home().querySelector(".rest")!.textContent).toBe("Search or enter address");
      press("a", 65);
      expect(sent).toContainEqual({ do: "home", title: "type", name: "a" });
      expect(field().value).toBe("a");
      shell.send({ do: "barClose" }); flushSync(); sent = [];
      press("Enter", 13);
      expect(sent).toContainEqual({ do: "home", title: "search" });
      shell.send({ do: "barClose" }); flushSync(); sent = [];
      press("Shift", 16, { shiftKey: true }); press(" ", 32); press("a", 65, { altKey: true });
      expect(sent.filter((c) => c.do === "home")).toEqual([]);
    });
    it("opens its cards here, behind with Ctrl or the middle button, and does what their menu says", () => {
      const card = home().querySelector<HTMLElement>(".site .card")!;
      card.click();
      expect(sent).toContainEqual({ do: "home", title: "site", url: "github.com", on: false });
      card.dispatchEvent(new MouseEvent("click", { bubbles: true, ctrlKey: true }));
      expect(sent).toContainEqual({ do: "home", title: "site", url: "github.com", on: true });
      menuOn(".home .site");
      expect([...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent!.trim())).toEqual(["Open in New Tab", "Copy Link", "Edit…", "Move Left", "Move Right", "Remove “Github”", "Add Website…"]);
      expect(document.querySelectorAll<HTMLButtonElement>("[role=menuitem]")[3]!.disabled).toBe(true);
      choose("Move Right");
      expect(sent).toContainEqual({ do: "home", title: "moveSite", url: "github.com", n: 1 });
      click("Hide Figma");
      expect(sent).toContainEqual({ do: "home", title: "removeSite", url: "figma.com" });
    });
    it("moves a card dragged to where it is let go, and doesn't open it", () => {
      const site = home().querySelector<HTMLElement>(".site")!, from = parseFloat(site.style.left);
      const pointer = (type: string, clientX: number) => { site.dispatchEvent(Object.assign(new MouseEvent(type, { bubbles: true, clientX, clientY: 5 }), { pointerId: 1 })); flushSync(); };
      site.setPointerCapture = () => {};
      pointer("pointerdown", 5); pointer("pointermove", 7);
      expect(site.classList).not.toContain("held");
      pointer("pointermove", 185);
      expect(parseFloat(site.style.left) - from).toBe(180);
      expect(parseFloat(home().querySelectorAll<HTMLElement>(".site")[1]!.style.left)).toBe(from);
      pointer("pointerup", 185);
      site.querySelector<HTMLElement>(".card")!.click();
      expect(sent.filter((c) => c.do === "home")).toEqual([{ do: "home", title: "reorder", url: "figma.com,notion.so,github.com" }]);
    });
    it("has the page's menu by a right-click, and the space's rows over it by the corner button", () => {
      menuOn(".home");
      expect([...document.querySelectorAll("[role=menuitem].indent")].map((e) => e.textContent!.trim())).toEqual(["Add Website…", "Sites for This Space Only"]);
      choose("Greeting✓");
      expect(sent).toContainEqual({ do: "home", title: "act", url: "toggle.greeting" });
      click("Customize New Tab");
      const background = [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].find((e) => e.textContent!.includes("Background"))!;
      background.click(); flushSync();
      choose("Dusk");
      expect(sent).toContainEqual({ do: "home", title: "act", url: "background.dusk" });
      expect(home().querySelector("[data-background=dusk] canvas")).not.toBeNull();
    });
    it("asks for a site's name and address in a sheet, the address first", () => {
      shell.send({ do: "home", title: "act", url: "addWebsite" }); flushSync();
      const [name, address] = [...document.querySelectorAll<HTMLInputElement>("[role=alertdialog] input")];
      expect(document.activeElement).toBe(address);
      expect([name!.placeholder, address!.placeholder]).toEqual(["Optional", "example.com"]);
      type("Docs", name); type("docs.example", address);
      press("Enter", 13, {}, address);
      expect(sent).toContainEqual({ do: "dialog", n: 0, title: "Docs", url: "docs.example" });
    });
    it("lands a card on the nearest place, and has no mean without a canvas", () => {
      const at = (x: number) => [x, 0, 84, 86], shown = ["a", "b", "c"].map((host, i) => ({ host, url: "", title: host, at: at(i * 92) }));
      expect(landed("a", 42 + 92 * 1.4, shown)).toEqual(["b", "a", "c"]);
      expect(landed("c", -500, shown)).toEqual(["c", "a", "b"]);
      expect(landed("b", 134, shown)).toEqual(["a", "b", "c"]);
      expect(mean(100, 100, () => {})).toBeUndefined();
    });
  });

  describe("a Little Window", () => {
    const tones = Object.fromEntries(["left", "right", "pill", "pillHover", "text", "icon", "iconHot", "iconHover", "label", "button", "buttonBorder", "buttonHover", "badge", "badgeText", "menuGlyph",
      "menuPlaceholder", "menuTitle", "spaceName", "padlock", "padlockTile", "highlight"].map((k) => [k, "rgb(1 2 3)"]));
    const row = (id: string, title: string) => ({ id, title, emoji: "🎨", fill: "#112233", ink: "#ffffff" });
    const little = (more: Partial<LittleState> = {}) => (s: ShellState): ShellState => ({ ...s, back: false, standalone: true, little: {
      id: "L", url: "https://www.other.test/page", card: false, host: "other.test", insecure: false, space: "Studio", keys: "Ctrl+O", chevron: true, tones: { light: false, ...tones },
      extensions: [], extensionsOpen: false, backKeys: "Alt+Left", copyKeys: "Ctrl+Shift+C", ...more } });
    const did = (title: string, more = {}) => expect(sent.at(-1)).toEqual({ do: "little", title, ...more });

    it("is a strip over its page, and no sidebar", () => {
      retell(little());
      expect(document.querySelector("nav, .sidebar")).toBeNull();
      expect(document.querySelector<HTMLElement>("header")!.style.height).toBe("46px");
      expect(document.querySelector(".address")!.textContent).toBe("other.test");
      expect(document.querySelector<HTMLElement>(".pill")!.style.marginLeft).toBe("83px");
      expect(document.querySelector(".open")!.textContent).toMatch(/^Open in StudioCtrl\+O\s*$/);
      expect(document.querySelector("[aria-label='Go Back'], [aria-label=Extensions]")).toBeNull();
    });
    it("does what its buttons say, each only that", () => {
      retell((s) => ({ ...little()(s), back: true }));
      expect(document.querySelector<HTMLElement>(".pill")!.style.marginLeft).toBe("113px");
      sent = [];
      for (const [name, title] of [["Go Back", "goBack"], ["Copy URL", "copyURL"], ["Edit address", "editURL"], ["More Spaces", "menu"]]) { click(name!); did(title!); }
      document.querySelector<HTMLElement>(".in")!.click();
      did("open");
      expect(sent.filter((c) => c.do === "little")).toHaveLength(5);
    });
    it("marks a page not served over https, and has no arrow with one space", () => {
      retell(little({ insecure: true, chevron: false }));
      expect(document.querySelector("[aria-label='Not secure']")).not.toBeNull();
      expect(document.querySelector("[aria-label='More Spaces']")).toBeNull();
    });
    it("sends its page to a space of the menu, found by name", () => {
      retell(little({ menu: [row("a", "Studio"), row("b", "Personal"), row("c", "Work")] }));
      const search = document.querySelector<HTMLInputElement>("[aria-label='Search Spaces']")!;
      expect(document.activeElement).toBe(search);
      press("ArrowDown", 40, {}, search);
      press("Enter", 13, {}, search);
      did("openIn", { url: "b" });
      type("wor", search);
      expect([...document.querySelectorAll("[role=option]")].map((e) => e.textContent)).toEqual(["🎨Work"]);
      press("Enter", 13, {}, search);
      did("openIn", { url: "c" });
      type("nothing", search);
      expect(document.querySelector(".menu")!.textContent).toContain("No results");
      press("Escape", 27, {}, search);
      did("closeMenus");
    });
    it("runs an extension from the puzzle piece's list", () => {
      const extensions = [{ id: "x", name: "Alpha" }, { id: "y", name: "Beta" }];
      const tell = retell(little({ extensions }));
      click("Extensions");
      did("extensions");
      let now: ShellState | undefined;
      shell.listen((s) => { now = s; });
      tell(little({ extensions, extensionsOpen: true })(now!));
      flushSync();
      [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].find((e) => e.textContent!.includes("Beta"))!.click();
      expect(sent.at(-1)).toEqual({ do: "extensionAct", title: "run", url: "y" });
    });
    it("tells after 0.4 s what a button does, with its keys", () => {
      vi.useFakeTimers();
      try {
        retell(little());
        document.querySelector("[aria-label='Copy URL']")!.dispatchEvent(new PointerEvent("pointerenter"));
        vi.advanceTimersByTime(399);
        flushSync();
        expect(document.querySelector("[role=tooltip]")).toBeNull();
        vi.advanceTimersByTime(1);
        flushSync();
        expect([...document.querySelectorAll("[role=tooltip] kbd")].map((e) => e.textContent)).toEqual(["Ctrl", "Shift", "C"]);
      } finally { vi.useRealTimers(); }
    });
    it("shows its page's download over it, where there is room", () => {
      const download = { id: "live-4", name: "big.zip", line: "1 MB of 9 MB", progress: 0.1 } as unknown as LittleState["download"];
      retell(little({ download }));
      const card = document.querySelector<HTMLElement>(".down")!;
      expect([card.style.left, card.style.bottom, card.style.height]).toEqual(["25px", "25px", "56px"]);
      click("Cancel Download");
      expect(sent.at(-1)).toEqual({ do: "downloadAct", title: "cancel", url: "live-4" });
    });
    it("is only its command bar as a card, which closes by its ×", () => {
      retell((s) => ({ ...little({ card: true, id: undefined, url: "", host: undefined })(s), bar: { placeholder: "Search or Enter URL…", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 0, selection: "#123456", fieldSelection: "#123456" } }));
      expect(document.querySelector("header")).toBeNull();
      expect(document.querySelector(".bar.card")).not.toBeNull();
      click("Close");
      expect(sent.at(-1)).toEqual({ do: "barClose" });
    });
    it("opened in Light, the card is light, and what is over its colours reads", () => {
      const card = { bar: "rgb(1 1 1)", border: "rgb(2 2 2)", close: "rgb(3 3 3)", secondary: "rgb(4 4 4)", glyph: "rgb(5 5 5)", selected: "rgb(6 6 6)" };
      const bar = { placeholder: "Search or Enter URL…", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 0, selection: "#123456", fieldSelection: "#123456" };
      const open = (light: boolean) => retell((s) => { const now = little({ card: true, id: undefined, url: "", host: undefined })(s); return { ...now, little: { ...now.little!, tones: { ...now.little!.tones, light } }, bar: { ...bar, ...(light && { card }) } }; });
      open(true);
      const panel = () => document.querySelector<HTMLElement>(".bar.card")!;
      expect([panel().classList.contains("lit"), panel().style.colorScheme, panel().style.getPropertyValue("--litBar"), panel().style.getPropertyValue("--litSelected")]).toEqual([true, "light", "rgb(1 1 1)", "rgb(6 6 6)"]);
      expect(document.querySelector(".little.card")!.classList.contains("light")).toBe(true);
      open(false);
      expect([panel().classList.contains("lit"), panel().style.colorScheme, document.querySelector(".little.card")!.classList.contains("light")]).toEqual([false, "dark", false]);
    });
  });

  describe("a Peek", () => {
    const image = globalThis.Image;
    beforeEach(() => { globalThis.Image = class { src = ""; decode() { return Promise.resolve(); } } as unknown as typeof Image; });
    afterEach(() => { globalThis.Image = image; });
    const shown = (more: Partial<PeekState> = {}): PeekState => ({ id: "P", url: "https://www.other.test/page", title: "Other", phase: "shown", fill: "rgb(1 2 3)", ink: "rgb(4 5 6)", ...more });
    const over = (more?: Partial<PeekState>) => (s: ShellState): ShellState => ({ ...s, peek: shown(more) });
    const places = () => sent.filter((c) => c.do === "peekPlace").map((c) => (c as { on: boolean }).on);
    const later = (test: () => void) => vi.waitFor(() => { flushSync(); test(); }, { interval: 1 });

    it("is a card with its page's hole over the page, and the sidebar has its address", () => {
      retell(over());
      const card = document.querySelector<HTMLElement>("[data-peek]")!;
      // The window is 1024 × 768 and the sidebar 328 wide.
      expect([card.style.left, card.style.top, card.style.width, card.style.height]).toEqual(["398px", "12px", "557px", "744px"]);
      expect(sent).toContainEqual({ do: "peekPlace", id: "P", at: [[398, 12, 557, 744]], on: true });
      expect(document.querySelector<HTMLElement>(".grounds")!.style.clipPath).toContain("M 406 12 h 541");
      expect(card.querySelector("header, .page")).toBeNull();
      expect(document.querySelector(".address")!.textContent).toContain("other.test");
      expect(document.querySelector<HTMLElement>(".veil .ground")!.style.opacity).toBe("0.7");
    });
    it("leaves the page its own size, drawn smaller or not", () => {
      // The page's card as a browser lays it out, drawn at its scale.
      const real = Element.prototype.getBoundingClientRect;
      Element.prototype.getBoundingClientRect = function (this: HTMLElement) {
        if (this.tagName !== "MAIN") return real.call(this);
        const [x = 1, y = 1] = (this.style.transform.match(/[\d.]+/g) ?? []).map(Number);
        return new DOMRect(338 + 430 * (1 - x), 10 + 370 * (1 - y), 860 * x, 740 * y);
      };
      try {
        sent = [];
        let now: ShellState;
        const tell = retell((s) => (now = over()(s)));
        // Something else moves while it stands back, then the Peek is expanded.
        tell({ ...now!, sidebarWidth: 300 });
        flushSync();
        expect(document.querySelector("main")!.style.transform).toContain("scale(0.979");
        tell({ ...now!, peek: undefined, pops: 1 });
        flushSync();
        expect(document.querySelector("main")!.style.transform).toBe("");
        const bounds = sent.filter((c) => c.do === "pageBounds");
        expect(bounds.length).toBeGreaterThan(0);
        for (const b of bounds) expect(b).toEqual({ do: "pageBounds", x: 338, y: 10, width: 860, height: 740, corner: 6 });
      } finally { Element.prototype.getBoundingClientRect = real; }
    });
    it("closes, expands and joins a split by its buttons, and closes on the page behind", () => {
      retell(over());
      for (const [name, title] of [["Close", "close"], ["Expand", "expand"], ["Add To Split", "split"]]) {
        [...document.querySelectorAll<HTMLElement>(".buttons button")].find((b) => b.ariaLabel === name)!.click();
        expect(sent.at(-1)).toMatchObject({ do: "peek", id: "P", title });
      }
      document.querySelector(".buttons [aria-label=Expand]")!.dispatchEvent(new MouseEvent("click", { bubbles: true, ctrlKey: true }));
      expect(sent.at(-1)).toMatchObject({ title: "expand", on: true });
      document.querySelector<HTMLElement>(".dismiss")!.click();
      expect(sent.at(-1)).toMatchObject({ title: "background" });
      // A right click there does nothing (#2320).
      sent.length = 0;
      document.querySelector(".dismiss")!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, button: 2 }));
      expect([sent, document.querySelector(".menu")]).toEqual([[], null]);
      press("Escape", 27);
      expect(sent.at(-1)).toEqual({ do: "key", code: 27, modifiers: 0 });
    });
    it("asks with the Confirm pill", () => {
      retell(over({ hold: { call: true, help: "Hang up" } }));
      const pill = document.querySelector<HTMLElement>(".buttons button")!;
      expect([pill.ariaLabel, pill.title, pill.querySelector<HTMLElement>(".face")!.style.background]).toEqual(["Confirm", "Hang up", "rgb(245, 55, 20)"]);
    });
    it("has its own bar where the address isn't in the sidebar", () => {
      const nav = (kind: BarItem["kind"]): BarItem => ({ kind, enabled: true, onHover: false });
      retell(over({ bar: { left: [nav("back"), nav("forward"), nav("reload")], right: [], lead: "", host: "other.test", path: "/page", loading: false, fill: "#204060" } }));
      const card = document.querySelector("[data-peek]")!;
      expect(card.textContent).toContain("other.test/page");
      card.querySelector<HTMLElement>("[aria-label='Go Back']")!.click();
      expect(sent.at(-1)).toEqual({ do: "peek", id: "P", title: "goBack" });
      expect(sent).toContainEqual({ do: "peekPlace", id: "P", at: [[398, 44, 557, 712]], on: true });
    });
    it("shows its page once it has landed, and its picture as it goes", async () => {
      let now: ShellState;
      const tell = retell((s) => (now = { ...s, peek: shown({ phase: "finding" }) }));
      expect(document.querySelector("[data-peek]")).toBeNull();
      expect(places()).toEqual([false]);
      tell({ ...now!, peek: shown({ phase: "opening", origin: [420, 300, 90, 24] }) });
      flushSync();
      expect(document.querySelector("[data-peek] .page")).not.toBeNull();
      await later(() => expect(sent).toContainEqual(expect.objectContaining({ do: "peek", title: "landed" })));
      expect(places().at(-1)).toBe(true);
      expect(document.querySelector("[data-peek] .page")).toBeNull();
      tell({ ...now!, peek: shown({ phase: "leaving", target: [420, 300, 90, 24] }) });
      await later(() => expect(document.querySelector("[data-peek] img")!.getAttribute("src")).toBe("./peek/P.jpg"));
      await later(() => expect(sent).toContainEqual(expect.objectContaining({ do: "peek", title: "gone" })));
      expect(places().at(-1)).toBe(false);
      tell({ ...now!, peek: undefined });
      flushSync();
      expect(document.querySelector(".veil, [data-peek], .dismiss")).toBeNull();
      expect(document.querySelector<HTMLElement>(".grounds")!.style.clipPath).toBe("");
    });
  });

  it("the command bar sets a row's address apart from its title", () => {
    press("t", 84, { ctrlKey: true });
    retell((s) => ({ ...s, bar: { ...s.bar!, rows: [{ id: "one", kind: "page", title: "One", detail: "one.example", arrow: false, deletable: false }] } }));
    expect(document.querySelector(".bar .row .title")!.textContent).toBe("One — one.example");
  });
  it("brings the hidden sidebar over the page, which it covers only there", () => {
    const floating = { placed: false, edge: 0.3, spring: [1134, 54, 9.1], margin: 5, corner: 12 };
    const tell = retell((s) => ({ ...s, sidebar: false, sidebarWidth: 264, floating }));
    const aside = document.querySelector<HTMLElement>("aside.floating")!;
    expect(aside.style.width).toBe("264px");
    expect(aside.querySelector(".ground")).toBeTruthy();
    expect(document.querySelector<HTMLElement>(".out")!.style.width).toBe("269px");
    expect(sent.some((c) => c.do === "notice" && c.at.length === 1)).toBe(true);
    let state: ShellState;
    shell.listen((s) => { state = s; });
    tell({ ...state!, sidebar: false });
    flushSync();
    return vi.waitFor(() => expect(document.querySelector("aside, .out")).toBeNull());
  });

  it("keeps the hidden sidebar in front of the page until it has slid back", async () => {
    const still = window.matchMedia;
    window.matchMedia = (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as unknown as typeof window.matchMedia;
    const floating = { placed: false, edge: 0.3, spring: [1134, 54, 9.1], margin: 5, corner: 12 };
    const tell = retell((s) => ({ ...s, sidebar: false, sidebarWidth: 264, floating }));
    let state: ShellState;
    shell.listen((s) => { state = s; });
    // The shell may tell more while it slides.
    for (const _ of [1, 2]) {
      tell({ ...state!, sidebar: false });
      flushSync();
      expect(document.querySelector("aside.floating .ground")).toBeTruthy();
      expect(document.querySelector(".out")).toBeTruthy();
    }
    await vi.waitFor(() => expect(document.querySelector("aside, .out")).toBeNull(), 2000);
    window.matchMedia = still;
  });

  it("drags the sidebar's edge, and two clicks give it its own width", () => {
    const handle = document.querySelector<HTMLElement>(".handle")!;
    handle.setPointerCapture = () => {};
    const at = (type: string, x: number) => handle.dispatchEvent(new MouseEvent(type, { bubbles: true, clientX: x }));
    at("pointerdown", 328); at("pointermove", 300); at("pointerup", 300); at("dblclick", 300);
    expect(sent.filter((c) => c.do === "sidebarResize").map((c) => [c.title, c.x])).toEqual([["begin", undefined], ["drag", -28], ["end", undefined], ["reset", undefined]]);
  });

  it("walks the sidebar's rows with the keyboard", () => {
    retell((s) => ({ ...s, ring: "newTab" }));
    expect(document.querySelectorAll(".ringed")).toHaveLength(1);
    expect(document.querySelector(".address")!.textContent).toContain("Search...");
    press("ArrowDown", 40); press("t", 84, { ctrlKey: true });
    expect(sent.filter((c) => ["ring", "key"].includes(c.do))).toEqual([{ do: "ring", title: "ArrowDown" }, { do: "key", code: 84, modifiers: 1 }]);
    document.querySelector("nav")!.dispatchEvent(new MouseEvent("pointerdown", { bubbles: true }));
    expect(sent).toContainEqual({ do: "ringEnd" });
  });

  it("Change Space Icon… picks an emoji, a symbol, or none", async () => {
    const picker = () => document.querySelector<HTMLElement>("[role=dialog][aria-label='Space icon']"), tap = (e: Element | null | undefined) => { (e as HTMLElement).click(); flushSync(); };
    const item = (title: string) => [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent!.trim() === title);
    const open = () => { menuOn("h1"); tap(item("Change Space Icon…")); };
    const type = (label: string, value: string) => { const f = document.querySelector<HTMLInputElement>(`[aria-label="${label}"]`)!; f.value = value; f.dispatchEvent(new Event("input", { bubbles: true })); flushSync(); return f; };
    open();
    expect(document.querySelectorAll(".grid.emoji button").length).toBeGreaterThan(1800);
    expect(document.querySelector(".grid .current")?.textContent).toBe("🎨");
    type("Search emoji", "rocket");
    // Esc empties the search, then closes.
    press("Escape", 27);
    expect(document.querySelector<HTMLInputElement>("[aria-label='Search emoji']")!.value).toBe("");
    type("Search emoji", "rocket");
    tap(document.querySelector(".grid.emoji button"));
    expect(sent.findLast((c) => c.do === "setIcon")).toEqual({ do: "setIcon", id: "studio", emoji: "🚀" });
    // It stays, to try another (#2320), with this one ringed.
    expect(document.querySelector(".grid .current")?.textContent).toBe("🚀");
    press("Escape", 27); press("Escape", 27);
    expect(picker()).toBeNull();
    expect(document.querySelector("h1 .emoji")!.textContent).toBe("🚀");
    // The dock's own menu, then a symbol by the first one found.
    document.querySelector("footer .space")!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync();
    tap(item("Change Space Icon…"));
    expect(picker()!.classList.contains("up")).toBe(true);
    tap([...picker()!.querySelectorAll("[role=radio]")].find((e) => e.textContent === "Icon"));
    await more(); await Promise.resolve(); flushSync();
    expect(picker()!.querySelectorAll(".grid button")).toHaveLength(120);
    tap(picker()!.querySelector(".grid button"));
    expect(picker()).not.toBeNull();
    press("Enter", 13, {}, type("Search icons", "star"));
    expect(picker()).toBeNull();
    expect(sent.findLast((c) => c.do === "setIcon")).toEqual({ do: "setIcon", id: "studio", title: "star" });
    await vi.waitFor(() => { flushSync(); expect(document.querySelector("h1 .emoji path")).not.toBeNull(); });
    open();
    tap(document.querySelector("[aria-label='Remove Icon']"));
    expect(sent.findLast((c) => c.do === "setIcon")).toEqual({ do: "setIcon", id: "studio" });
    expect(document.querySelector("footer .space")!.classList.contains("dot")).toBe(true);
    open();
    press("Escape", 27);
    expect(picker()).toBeNull();
  });

  it("a folder takes one of Arc's glyphs, and shut keeps the open tab in sight", async () => {
    const tap = (e: Element | null | undefined) => { (e as HTMLElement).click(); flushSync(); };
    menuOn("nav .folder");
    tap([...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent!.trim() === "Change Icon…"));
    const picker = document.querySelector("[aria-label='Space icon']")!;
    expect(picker.querySelector("[role=radio]")).toBeNull();
    expect(picker.querySelector("[aria-label='Remove Icon']")).toBeNull();
    expect(picker.querySelectorAll(".grid button")).toHaveLength(24 + 116);
    tap(picker.querySelector(".grid [aria-label=Lightning]"));
    const set = sent.findLast((c) => c.do === "setIcon")!;
    expect(set).toMatchObject({ do: "setIcon", title: "folder:bolt" });
    expect(document.querySelector("nav .folder .front .mark path")).not.toBeNull();
    let id = "";
    retell((s) => ({ ...s, spaces: s.spaces.map((sp, i) => i ? sp : { ...sp, pinned: sp.pinned.map((r) => r.folder ? (id = r.children[1]!.id, { ...r, expanded: false, look: {}, peeked: [{ row: r.children[1]!, list: r.id, index: 1 }] }) : r) }) }));
    expect(document.querySelectorAll("nav .folder .dots circle")).toHaveLength(3);
    expect([...document.querySelectorAll("nav .title")].map((e) => e.textContent)).toContain("Release checklist");
    expect(id).not.toBe("");
  });

  it("a tab with its own icon and name can go back to the page's", () => {
    let id = "";
    retell((s) => ({ ...s, spaces: s.spaces.map((sp, i) => i ? sp : { ...sp, today: sp.today.map((r, n) => n ? r : (id = r.id, { ...r, icon: "iVBORw0KGgo=", inked: true, renamed: true })) }) }));
    expect(document.querySelector(`[data-icon="sidebar ${id}"]`)!.classList.contains("inked")).toBe(true);
    const row = document.querySelector(`[data-icon="sidebar ${id}"]`)!.closest(".row")!;
    const choose = (title: string) => { row.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync();
      ([...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent!.trim() === title) as HTMLElement).click(); flushSync(); };
    choose("Use Site Icon");
    expect(sent.findLast((c) => c.do === "setIcon")).toEqual({ do: "setIcon", id });
    choose("Use Page Title");
    expect(sent.findLast((c) => c.do === "act")).toEqual({ do: "act", id, title: "usePageTitle" });
  });

  it("\"/\" opens Settings' search, but not from a field (#2568)", () => {
    press(",", 188, { ctrlKey: true });
    const field = () => document.querySelector<HTMLInputElement>("input[aria-label='Search every setting']");
    press("/", 191, { ctrlKey: true });
    expect(field()).toBeNull();
    const typed = document.querySelector("[aria-label=Settings]")!.appendChild(document.createElement("input"));
    press("/", 191, {}, typed);
    expect(field()).toBeNull();
    press("/", 191, { shiftKey: true });
    expect(document.activeElement).toBe(field());
  });

  it("Settings' search takes the tabs' place, and lights the row picked", () => {
    press(",", 188, { ctrlKey: true });
    const settings = () => document.querySelector<HTMLElement>("[aria-label=Settings]")!;
    press("f", 70, { ctrlKey: true });
    const input = settings().querySelector<HTMLInputElement>("input[aria-label='Search every setting']")!;
    expect(document.activeElement).toBe(input);
    expect(settings().querySelector("[role=tablist]")).toBeNull();
    expect(settings().querySelector("strong")!.textContent).toBe("Search Settings");
    expect(settings().querySelector(".none")!.textContent).toBe("Type what you’re looking for: a setting, a switch or a tab.");
    type("zzz", input);
    expect(sent).toContainEqual({ do: "settingsSearch", title: "zzz" });
    expect(settings().querySelector(".none")!.textContent).toBe("No settings match “zzz”.");
    type("block", input);
    const chosen = () => [...settings().querySelectorAll("[role=option]")].map((o) => o.getAttribute("aria-selected"));
    expect(chosen().slice(0, 2)).toEqual(["true", "false"]);
    press("ArrowDown", 40, {}, input);
    expect(chosen().slice(0, 2)).toEqual(["false", "true"]);
    press("ArrowUp", 38, {}, input);
    press("Enter", 13, {}, input);
    expect(sent).toContainEqual({ do: "settingsSearch", title: "block", n: 0 });
    expect(settings().querySelector(".lit")!.getAttribute("data-row")).toBe("blocksAdsAndTrackers");
    expect(settings().querySelector("[role=tablist]")).not.toBeNull();
    // Esc closes the search, then Settings.
    click("Search Settings");
    press("Escape", 27, {}, settings().querySelector(".seek input")!);
    expect(settings().querySelector("[role=tablist]")).not.toBeNull();
    press("Escape", 27);
    expect(settings()).toBeNull();
  });
  it("Settings' slider sets a number", () => {
    retell((s) => ({ ...s, settings: { page: "sidebar", tab: "design", tabs: [{ id: "design", title: "Design", first: "sidebar", pages: [{ id: "sidebar", title: "Sidebar" }] }], sections: [{ title: "Favorites", rows: [{ id: "favoritesPerRow", title: "Favorites per row", detail: "", value: "5", range: [4, 8] }] }] } }));
    const slider = document.querySelector<HTMLInputElement>("[type=range]")!;
    expect([slider.min, slider.max, slider.value, slider.nextElementSibling!.textContent]).toEqual(["4", "8", "5", "5"]);
    slider.value = "7";
    slider.dispatchEvent(new Event("input", { bubbles: true }));
    expect(sent).toContainEqual({ do: "setSetting", title: "favoritesPerRow", url: "7" });
  });
  it("lent to a dragged-out window open as its tabs, and are changed where they live", () => {
    // promise: #2589
    retell((s) => ({ ...s, spaces: s.spaces.map((x) => ({ ...x, lent: { lit: x.favorites.at(-1)?.id } })) }));
    const tiles = () => [...document.querySelectorAll<HTMLElement>("section:not([inert]) [data-tile]")];
    expect(tiles().map((e) => e.classList.contains("selected"))).toEqual(tiles().map((_, i, all) => i === all.length - 1));
    expect(tiles().length > 1 && tiles().every((e) => e.getAttribute("draggable") === "false")).toBe(true);
    const id = tiles()[0]!.dataset.tile!;
    tiles()[0]!.dispatchEvent(new MouseEvent("click", { bubbles: true, ctrlKey: true })); flushSync();
    expect(sent.at(-1)).toEqual({ do: "selectTab", id });
    tiles()[0]!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync();
    expect([...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent!.trim())).toEqual(["Copy Link"]);
    choose("Copy Link");
    expect(sent).toContainEqual({ do: "act", id, title: "copyLink" });
  });
  it("the New Tab row goes under the tabs, and favorites fill their row", () => {
    const rows = () => [...document.querySelectorAll("nav .new, nav .row")].map((e) => e.textContent!.trim());
    expect(rows().at(-1)).not.toBe("New Tab");
    retell((s) => ({ ...s, newTabBelow: true, favoritesPerRow: 5, stretchesFavorites: true, spaces: s.spaces.map((x) => ({ ...x, favorites: [...x.favorites, ...x.favorites.map((f) => ({ ...f, id: `${f.id}-2` }))].slice(0, 7) })) }));
    expect(rows().at(-1)).toBe("New Tab");
    const tiles = [...document.querySelectorAll<HTMLElement>(".favorites button")];
    expect(document.querySelector<HTMLElement>(".favorites")!.style.gridTemplateColumns).toBe("repeat(10, 1fr)");
    expect(tiles.map((t) => t.style.gridColumn)).toEqual([...Array(5).fill("span 2"), ...Array(2).fill("span 5")]);
  });
  it("Settings' pictures choose what a new tab opens, and its page is typed", () => {
    press(",", 188, { ctrlKey: true });
    const settings = document.querySelector<HTMLElement>("[aria-label=Settings]")!;
    const tiles = () => [...settings.querySelectorAll<HTMLElement>("[role=radiogroup][aria-label='New tab opens'] [role=radio]")];
    expect(tiles().map((t) => [t.querySelector("b")!.textContent, t.getAttribute("aria-checked"), !!t.querySelector("svg")])).toEqual([["Command Bar", "true", true], ["Home Page", "false", true], ["Web Page", "false", true]]);
    tiles()[2]!.click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "newTabOpens", url: "webPage" });
    expect(tiles().map((t) => t.getAttribute("aria-checked"))).toEqual(["false", "false", "true"]);
    const field = settings.querySelector<HTMLInputElement>("[aria-label='Web page']")!;
    expect(field.placeholder).toBe("chrome://newtab/");
    field.value = "example.com"; field.dispatchEvent(new Event("change", { bubbles: true })); flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "newTabPageAddress", url: "example.com" });
  });

  it("Settings says how sync goes, and asks for a folder", () => {
    press(",", 188, { ctrlKey: true });
    document.querySelector<HTMLElement>("[role=tab][aria-label=Yor]")!.click(); flushSync();
    const settings = document.querySelector<HTMLElement>("[aria-label=Settings]")!;
    expect(settings.textContent).toContain("Synced 2 minutes ago");
    expect(settings.textContent).toContain("Also on Studio");
    settings.querySelector<HTMLElement>("[aria-label='Settings file: Import…']")!.click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "syncImport", url: "" });
    settings.querySelector<HTMLElement>("[aria-label='Sync folder: Stop Syncing']")!.click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "syncStop", url: "" });
  });

  it("Set Profile names the profiles, ticks the space's, and makes a new one in two steps", () => {
    const tap = (e: Element | null | undefined) => { (e as HTMLElement).click(); flushSync(); };
    const item = (title: string) => [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent!.trim() === title);
    retell((s) => ({ ...s, profiles: [{ name: "Default" }, { id: "P1", name: "Work" }], spaces: s.spaces.map((x, i) => (i ? x : { ...x, profile: "P1" })) }));
    const open = () => { menuOn("h1"); tap(item("Set Profile")); };
    open();
    const under = () => [...document.querySelectorAll<HTMLElement>(".under [role=menuitem]")];
    expect(under().map((e) => e.textContent!.trim())).toEqual(["Default", "Work✓", "New Profile…"]);
    tap(under()[0]!);
    expect(sent).toContainEqual({ do: "setProfile", id: "studio" });
    open(); tap(under()[2]!);
    expect(sent).toContainEqual({ do: "profileDialog", on: true, id: "studio" });

    retell((s) => ({ ...s, profileDialog: { change: false, space: "studio", note: ["Profiles are ", "not synced", " between computers."] } }));
    const button = (name: string) => document.querySelector<HTMLButtonElement>(`[role=dialog] [aria-label="${name}"]`)!;
    expect(document.querySelector("[role=dialog] small b")!.textContent).toBe("not synced");
    expect(button("Next").disabled).toBe(true);
    const field = document.querySelector<HTMLInputElement>("#profile-name")!;
    field.value = " Office "; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    tap(button("Next"));
    expect([...document.querySelectorAll("[role=checkbox]")].map((e) => e.getAttribute("aria-checked"))).toEqual(["true", "false"]);
    tap(button("Nuit")); tap(button("Create Profile"));
    expect(sent.at(-1)).toEqual({ do: "newProfile", title: "Office", ids: ["studio", "nuit"] });
  });

  it("Change Profile starts at the space's own and changes nothing when it stays", () => {
    const tap = (e: Element | null | undefined) => { (e as HTMLElement).click(); flushSync(); };
    retell((s) => ({ ...s, profiles: [{ name: "Default" }, { id: "P1", name: "Work" }], profileDialog: { change: true, space: "studio", note: ["", "", ""] } }));
    const card = () => document.querySelector<HTMLElement>("[role=dialog]")!, button = (name: string) => card().querySelector<HTMLElement>(`[aria-label="${name}"]`)!;
    expect(card().querySelector(".pill")!.textContent).toBe("Default");
    tap(button("Change Profile"));
    expect(sent.at(-1)).toEqual({ do: "profileDialog", on: false });
    tap(card().querySelector<HTMLElement>(".pill")!);
    tap([...card().querySelectorAll<HTMLElement>("[role=menuitem]")][1]!);
    tap(button("Change Profile"));
    expect(sent.at(-1)).toEqual({ do: "setProfile", id: "studio", title: "P1" });
  });

  it("an incognito window has no spaces to go to, no + and a dark bar", () => {
    const rows = [["changeIcon", "rename", "editTheme", "searchEngine"], ["newFolder"]];
    retell((s) => ({ ...s, incognito: true, standalone: true, spaces: [{ ...s.spaces[0]!, menu: { ...s.spaces[0]!.menu!, header: rows } }] }));
    expect(document.querySelectorAll("footer .space, footer .add")).toHaveLength(0);
    menuOn("h1");
    expect([...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent!.trim())).toEqual(["Change Space Icon…", "Rename Space…", "Edit Theme Color…", "Search Engine", "New Folder"]);
  });

  const items = (within = "") => [...document.querySelectorAll<HTMLButtonElement>(`${within} [role=menuitem]`)].map((e) => e.textContent!.trim());
  it("a space's menu is the Mac's, and says where it was opened", () => {
    menuOn("h1");
    expect(items()).toEqual(["Change Space Icon…", "Rename Space…", "Edit Theme Color…", "Set Profile", "Search Engine", "New Folder", "Export “Studio” into Folder", "Manage Spaces…", "Delete Space"]);
    choose("Rename Space…");
    expect(sent).toContainEqual({ do: "act", id: "studio", title: "header.rename" });
    menuOn("nav .rest"); choose("Rename Space…");
    expect(sent).toContainEqual({ do: "act", id: "studio", title: "list.rename" });
    menuOn("footer .space:last-child"); choose("New Folder");
    expect(sent).toContainEqual({ do: "act", id: "nuit", title: "dock.newFolder" });
    menuOn("h1"); choose("Export “Studio” into Folder");
    const spaces = [...document.querySelectorAll<HTMLButtonElement>(".under [role=menuitem]")];
    expect(spaces.map((e) => [e.textContent!.trim(), e.disabled])).toEqual([["🎨Studio", true], ["🌙Nuit", false]]);
    spaces[1]!.click(); flushSync();
    expect(sent).toContainEqual({ do: "act", id: "studio", title: "header.export", url: "nuit" });
  });

  it("a space picks its search engine, or goes back to the usual one", () => {
    const open = () => { menuOn("h1"); choose("Search Engine"); };
    open();
    expect(items(".under")).toEqual(["Default (Google)✓", "Google", "DuckDuckGo"]);
    choose("DuckDuckGo");
    expect(sent).toContainEqual({ do: "spaceEngine", id: "studio", title: "duckduckgo.com" });
    open();
    expect(items(".under")).toEqual(["Default (Google)", "Google", "DuckDuckGo✓"]);
    choose("Default (Google)");
    expect(sent).toContainEqual({ do: "spaceEngine", id: "studio" });
  });

  it("a long name keeps 24 characters in a menu, all of it in its tip", () => {
    const name = "Home".repeat(8);
    retell((s) => ({ ...s, cards: true, spaces: [{ ...s.spaces[0]!, title: name }, s.spaces[1]!] }));
    menuOn("h1");
    const row = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent!.startsWith("Export"))!;
    expect([row.textContent!.trim(), row.getAttribute("title")]).toEqual([`Export “${"Home".repeat(6)}…” into Group`, `Export “${name}” into Group`]);
    expect(items()).toContain("New Group");
  });

  it("hides the space's name, and its icon with one space, but keeps the menu", () => {
    const hidden = (s: ShellState): ShellState => { const one = s.spaces[0]!; return { ...s, hidesDock: true, spaces: [{ ...one, favorites: [], headerHidden: true, menu: { ...one.menu!, header: [["rename"], ["manageSpaces", "showSpaceHeader"], ["delete"]] } }] }; };
    retell(hidden);
    expect(document.querySelector("h1")).toBeNull();
    expect(document.querySelectorAll("footer .space")).toHaveLength(0);
    expect(document.querySelector("nav")!.className).toContain("bare");
    menuOn("nav .rest");
    expect(items()).toEqual(["Rename Space…", "Manage Spaces…", "Show Space Header", "Delete Space"]);
    choose("Show Space Header");
    expect(sent).toContainEqual({ do: "act", id: "studio", title: "list.showSpaceHeader" });
  });

  it("a Blank Window's header has only Move to…, which names the spaces", () => {
    retell((s) => ({ ...s, standalone: true, focusedSpace: "own", moveTo: s.spaces.map(({ id, title, emoji }) => ({ id, title, emoji })), spaces: [{ ...s.spaces[0]!, id: "own", title: "This Window", emoji: "", favorites: [], pinned: [] }] }));
    expect(document.querySelector("h1")!.textContent!.replace(/\s+/g, " ").trim()).toBe("This WindowMove to…");
    document.querySelector<HTMLElement>("h1 .moveTo")!.click(); flushSync();
    expect(items()).toEqual(["🎨Studio", "🌙Nuit"]);
    choose("🌙Nuit");
    expect(sent).toContainEqual({ do: "act", id: "own", title: "moveTo", url: "nuit" });
    menuOn("nav .rest");
    expect(items()).toEqual(["🎨Studio", "🌙Nuit"]);
  });

  it("tells the engine the page's place at once, and again only when it moves", () => {
    const places = () => sent.filter((c) => c.do === "pageBounds");
    expect(places()).toHaveLength(1); // no ResizeObserver ever answers here: a covered window's doesn't either
    press("t", 84, { ctrlKey: true });
    type("gi");
    expect(places()).toHaveLength(1);
  });
  it("lists the space's tabs, folders open", () => {
    expect(titles()).toEqual(["Launch", "Roadmap", "Release checklist", "Hacker News", "Yor — A calmer way to browse", "OKLCH Color Picker & Converter"]);
    expect(document.querySelector("[aria-current=page]")?.textContent).toContain("Yor");
  });
  it("shows the address in the sidebar and no bar over the page", () => {
    expect(document.querySelector("aside .address")?.textContent).toContain("yorbrowser.com");
    expect(document.querySelector("main")!.children).toHaveLength(0);
  });
  it("Ctrl+T opens an address, Ctrl+W closes it, Ctrl+Shift+T brings it back", () => {
    press("t", 84, { ctrlKey: true });
    expect(sent).toContainEqual({ do: "overlay", on: true });
    type("example.com");
    press("Enter", 13, {}, field());
    expect(sent).toContainEqual({ do: "barReturn", on: false });
    expect(titles()).toContain("https://example.com");
    expect(document.querySelector(".bar")).toBeNull();
    expect(sent.at(-1)).toEqual({ do: "overlay", on: false });
    press("w", 87, { ctrlKey: true });
    expect(titles()).not.toContain("https://example.com");
    press("T", 84, { ctrlKey: true, shiftKey: true });
    expect(titles()).toContain("https://example.com");
  });
  it("completes what is typed, selected, and takes it with Tab", () => {
    press("t", 84, { ctrlKey: true });
    type("gi");
    expect(field().value).toBe("github.com");
    expect([field().selectionStart, field().selectionEnd]).toEqual([2, 10]);
    press("Tab", 9, {}, field());
    expect(sent.at(-1)).toEqual({ do: "barQuery", title: "github.com", on: false });
    expect(field().selectionStart).toBe(10);
  });
  it("completes nothing after a deletion", () => {
    press("t", 84, { ctrlKey: true });
    type("gi", field(), "deleteContentBackward");
    expect(sent.at(-1)).toEqual({ do: "barQuery", title: "gi", on: false });
    expect(field().value).toBe("gi");
    // Tab before a hint is shown: the shell knows whether the word is a search engine's.
    press("Tab", 9, {}, field());
    expect(sent.at(-1)).toEqual({ do: "barTab" });
  });
  it("goes down the rows and switches to a tab; Escape closes", () => {
    press("t", 84, { ctrlKey: true });
    type("hacker");
    press("ArrowDown", 40, {}, field());
    expect(document.querySelector(".bar .selected")?.textContent).toContain("Hacker News");
    press("Enter", 13, {}, field());
    expect(document.querySelector("[aria-current=page]")?.textContent).toContain("Hacker News");
    press("l", 76, { ctrlKey: true });
    expect(field().value).toBe("https://news.ycombinator.com");
    press("Escape", 27, {}, field());
    expect(document.querySelector(".bar")).toBeNull();
  });
  it("Alt+2 goes to the second space", async () => {
    press("é", 50, { altKey: true });
    await gone();
    expect(document.querySelector("h1")?.textContent).toContain("Nuit");
    expect(titles()).toEqual(["Arch Linux"]);
  });
  it("makes a space from the + menu", async () => {
    click("Create");
    choose("New Space");
    type("Travail", document.querySelector<HTMLInputElement>("form input")!);
    document.querySelector("form")!.dispatchEvent(new SubmitEvent("submit", { bubbles: true, cancelable: true }));
    flushSync();
    await gone();
    expect(document.querySelector("h1")?.textContent).toContain("Travail");
  });
  it("renames from a tab's menu, and archives", () => {
    menuOn("nav .row:not(.folder)");
    expect([...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent!.trim())).toContain("Remove Pin");
    choose("Rename…");
    expect(document.querySelector("[role=menu]")).toBeNull();
    const name = document.querySelector<HTMLInputElement>("nav input")!;
    name.value = "Plan";
    press("Enter", 13, {}, name);
    expect(titles()).toContain("Plan");
    menuOn("nav .row:not(.folder)");
    choose("Remove Pin");
    expect(titles()).not.toContain("Plan");
  });
  it("Settings ▸ Profiles: the list, its tools, the chosen one's cards and pages", () => {
    press(",", 188, { ctrlKey: true });
    [...document.querySelectorAll<HTMLElement>("[role=tab]")].find((e) => e.textContent === "Profiles")!.click();
    flushSync();
    const names = [...document.querySelectorAll<HTMLElement>("[role=option]")];
    expect(names.map((e) => [e.textContent, e.getAttribute("aria-selected")])).toEqual([["Default2 Spaces", "false"], ["Studio0 Spaces", "true"]]);
    names[0]!.click();
    expect(sent.at(-1)).toEqual({ do: "profile", title: "choose" });
    click("Rename Profile…");
    expect(sent.at(-1)).toEqual({ do: "profile", title: "rename", id: "P1" });
    click("Delete Profile…");
    expect(sent.at(-1)).toEqual({ do: "profile", title: "delete", id: "P1" });
    click("Create Profile…");
    expect(sent.at(-1)).toEqual({ do: "profileDialog", on: true });
    [...document.querySelectorAll<HTMLElement>(".data button")][0]!.click();
    expect(sent.at(-1)).toEqual({ do: "profile", title: "page", id: "P1", url: "chrome://password-manager/passwords" });
    // The engines added come right under the engine, before "Manage search".
    const card = document.querySelector(".cards .card")!.textContent!;
    expect(card.indexOf("Dictionary")).toBeLessThan(card.indexOf("Manage search"));
    // Other… only asks for a folder: the menu goes on showing the one set.
    const folder = document.querySelector<HTMLSelectElement>("select[aria-label='Download location']")!;
    expect(folder.querySelector("hr")!.nextElementSibling!.textContent).toBe("Ask Where to Save Each File");
    folder.value = "other";
    folder.dispatchEvent(new Event("change", { bubbles: true }));
    flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "downloadLocation", url: "other" });
    expect(folder.value).toBe("folder");
    expect(document.querySelector<HTMLButtonElement>("[aria-label='Website languages: Change…']")!.disabled && document.querySelector<HTMLInputElement>("[role=switch]")!.disabled).toBe(true);
  });
  it("adds, changes and removes a search engine", () => {
    press(",", 188, { ctrlKey: true });
    [...document.querySelectorAll<HTMLElement>("[role=tab]")].find((e) => e.textContent === "Profiles")!.click();
    flushSync();
    const input = (name: string) => document.querySelector<HTMLInputElement>(`input[aria-label="${name}"]`)!;
    const button = (text: string) => [...document.querySelectorAll<HTMLButtonElement>("[role=dialog] button")].find((e) => e.textContent!.trim() === text)!;
    type("https://a.example/", input("Address"));
    expect(button("Add").disabled).toBe(true);
    expect(document.querySelector("[role=dialog]")!.textContent).toContain("Put %s where the search words go");
    type("https://a.example/?q=%s", input("Address"));
    button("Add").click();
    expect(sent.at(-1)).toEqual({ do: "engine", title: "add", url: "https://a.example/?q=%s" });
    click("Edit Dictionary");
    type("words", input("Keyword"));
    button("Save").click();
    expect(sent.at(-1)).toEqual({ do: "engine", title: "edit", id: "dict", name: "Dictionary", keyword: "words" });
    press("Escape", 27, {}, input("Keyword"));
    expect(document.querySelector("[role=dialog]")).toBeTruthy();
    click("Remove Dictionary");
    expect(sent.at(-1)).toEqual({ do: "engine", title: "remove", id: "dict" });
    // The sites Tab searches, each at an address of one's own (Discussion #2190).
    expect(document.querySelector("[aria-label='Edit Amazon']")).toBeNull();
    button("Site shortcuts").click(); flushSync();
    expect(document.querySelector("[aria-label='Reset Amazon to default']")).toBeNull();
    click("Reset YouTube to default");
    expect(sent.at(-1)).toEqual({ do: "engine", title: "siteReset", keyword: "youtube.com" });
    click("Edit Amazon");
    const place = [...document.querySelectorAll<HTMLInputElement>("input[aria-label=Address]")].at(-1)!;
    expect(place.value).toBe("https://www.amazon.com/s?k=%s");
    type("https://www.amazon.de/s?k=%s", place);
    button("Save").click();
    expect(sent.at(-1)).toEqual({ do: "engine", title: "site", url: "https://www.amazon.de/s?k=%s", keyword: "amazon.com" });
  });
  it("Ctrl+, opens Settings: a menu, a switch, a recorded shortcut", () => {
    press(",", 188, { ctrlKey: true });
    [...document.querySelectorAll<HTMLElement>("[role=tab]")].find((e) => e.textContent === "Profiles")!.click();
    flushSync();
    const engine = document.querySelector<HTMLSelectElement>(".setting select")!;
    engine.value = "duckduckgo";
    engine.dispatchEvent(new Event("change", { bubbles: true }));
    flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "searchEngine", url: "duckduckgo" });
    const tab = (title: string) => { [...document.querySelectorAll<HTMLElement>("[role=tab]")].find((e) => e.textContent === title)!.click(); flushSync(); };
    tab("Tabs & Links");
    expect([...document.querySelectorAll("[role=dialog] nav button")].map((e) => [e.textContent, e.getAttribute("aria-current")])).toEqual([["New tabs", "page"], ["Views", null]]);
    document.querySelector<HTMLInputElement>("[role=switch]")!.click();
    flushSync();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "newTabsAtTop", url: "on" });
    expect(document.querySelector<HTMLInputElement>("[role=switch]")!.checked).toBe(true);
    tab("Shortcuts");
    const line = [...document.querySelectorAll<HTMLElement>(".line")].find((e) => e.textContent!.includes("Pin Tab"))!, caps = () => [...document.querySelectorAll(".caps .cap")].map((e) => e.textContent);
    expect([caps()[0], !!document.querySelector(".caps .face")]).toEqual(["Ctrl", true]);
    [...document.querySelectorAll("button")].find((b) => b.textContent === "Learn the Essential Shortcuts")!.click();
    expect(sent.at(-1)).toEqual({ do: "perform", title: "essentialShortcuts" });
    const more = (title: string) => [...document.querySelectorAll<HTMLButtonElement>(".ends [role=menuitem]")].find((b) => b.textContent === title)!;
    expect(more("Remove Shortcut").disabled).toBe(true);
    line.querySelector<HTMLElement>(".command")!.click();
    flushSync();
    expect(document.querySelector(".detail p")!.textContent).toBe("Pin Tab.");
    const record = line.querySelector<HTMLElement>(".chip")!, up = (key: string, init: KeyboardEventInit = {}) => { record.dispatchEvent(new KeyboardEvent("keyup", { key, bubbles: true, cancelable: true, ...init })); flushSync(); };
    expect([caps(), record.textContent, record.classList.contains("on")]).toEqual([["Ctrl", "D"], "Ctrl+D", false]);
    record.click();
    flushSync();
    // The keys show the shortcut until a modifier is held, then those held, and none once they are let go.
    expect([caps(), record.classList.contains("on")]).toEqual([["Ctrl", "D"], true]);
    press("Control", 17, { ctrlKey: true }, record);
    press("Shift", 16, { ctrlKey: true, shiftKey: true }, record);
    expect(caps()).toEqual(["Ctrl", "Shift"]);
    up("Shift", { ctrlKey: true });
    expect(caps()).toEqual(["Ctrl"]);
    up("Control");
    expect(caps()).toEqual([]);
    press("Escape", 27, {}, record);
    expect([caps(), record.classList.contains("on"), !!document.querySelector("[role=dialog]")]).toEqual([["Ctrl", "D"], false, true]);
    record.click();
    flushSync();
    press("t", 84, { ctrlKey: true }, record);
    expect(sent.at(-1)).toEqual({ do: "setShortcut", title: "pinTab", n: 84, x: 1 });
    more("Extension Shortcuts…").click();
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "extensionShortcuts", url: "" });
    more("Remove Shortcut").click();
    flushSync();
    expect([sent.at(-1), more("Remove Shortcut").disabled]).toEqual([{ do: "setShortcut", title: "pinTab" }, true]);
    expect(document.querySelector(".bar")).toBeNull();
    press("Escape", 27, {}, document.querySelector("[role=dialog]")!);
    expect(document.querySelector("[role=dialog]")).toBeNull();
  });
  it("Privacy: the blocking level, and the block lists' own sheet", () => {
    press(",", 188, { ctrlKey: true });
    const by = (label: string) => document.querySelector<HTMLElement>(`[aria-label=${JSON.stringify(label)}]`)!;
    const tap = (e: HTMLElement) => { e.click(); flushSync(); };
    const push = (title: string) => tap([...document.querySelectorAll<HTMLElement>("[aria-label='Block lists'] button")].find((b) => b.textContent === title)!);
    tap([...document.querySelectorAll<HTMLElement>("[role=tab]")].find((e) => e.textContent === "Privacy")!);
    tap([...document.querySelectorAll<HTMLElement>("[role=radio]")].find((e) => e.textContent === "Strict")!);
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "adBlockingLevel", url: "strict" });
    tap(by("Block lists: Advanced…"));
    expect(sent.at(-1)).toEqual({ do: "setSetting", title: "blockLists", url: "" });
    const sheet = by("Block lists");
    expect(sheet.textContent).toContain("41,670 rules");
    expect(by("EasyList Cookie")).toBeNull();
    tap(by("Cookie notices, 0 of 1 selected"));
    tap(by("EasyList Cookie"));
    expect(sent.at(-1)).toEqual({ do: "blockLists", title: "turn", url: "https://lists.example/cookies.txt", on: true });
    // A list of one's own: refused, then taken.
    push("Add List…");
    const type = (label: string, value: string) => { const f = by(label) as HTMLInputElement; f.value = value; f.dispatchEvent(new Event("input", { bubbles: true })); flushSync(); return f; };
    press("Enter", 13, {}, type("List address", "nonsense"));
    expect(sheet.querySelector("[role=alert]")?.textContent).toContain("Enter the list’s web address");
    press("Enter", 13, {}, type("List address", "https://mine.example/list.txt"));
    expect(by("List address")).toBeNull();
    tap(by("Remove https://mine.example/list.txt"));
    expect(sent.at(-1)).toEqual({ do: "blockLists", title: "remove", url: "https://mine.example/list.txt" });
    push("Edit…");
    type("Custom filters", "||ads.example^");
    push("Save Changes");
    expect(sent.at(-1)).toEqual({ do: "blockLists", title: "personal", url: "||ads.example^" });
    expect(by("Custom filters")).toBeNull();
    // Esc shuts the sheet, then Settings.
    press("Escape", 27, {}, sheet);
    expect(sent.at(-1)).toEqual({ do: "blockLists", title: "close" });
    expect(by("Block lists")).toBeNull();
    expect(by("Settings")).not.toBeNull();
    press("Escape", 27, {}, by("Settings"));
    expect(by("Settings")).toBeNull();
  });
  it("Import goes through its steps", async () => {
    const box = () => document.querySelector<HTMLElement>("[role=dialog][aria-label=Import]")!;
    const step = (heading: string) => vi.waitFor(() => { flushSync(); expect([...box().querySelectorAll("h1")].map((e) => e.textContent)).toEqual([heading]); });
    const tap = (e: Element) => { (e as HTMLElement).click(); flushSync(); };
    const button = (title: string) => [...box().querySelectorAll<HTMLButtonElement>("button")].find((b) => b.textContent!.trim() === title)!;
    const open = () => { shell.send({ do: "perform", title: "importData" }); flushSync(); };
    open();
    await step("Import now to get connected");
    const card = (name: string) => box().querySelector<HTMLButtonElement>(`[role=radio][aria-label="${name}"]`)!;
    expect([...box().querySelectorAll("[role=radio]")].map((e) => e.getAttribute("aria-label"))).toEqual(["Arc Data Export", "Zen", "Chrome", "Firefox", "Brave", "Vivaldi", "Opera", "Bookmarks File"]);
    expect(card("Brave").disabled).toBe(true);
    expect(card("Brave").textContent).toContain("Not on this computer");
    expect(card("Chrome").querySelector("img")!.getAttribute("src")).toContain("chrome");
    expect(button("Continue").disabled).toBe(true);
    tap(card("Chrome"));
    expect(card("Chrome").getAttribute("aria-checked")).toBe("true");
    expect(card("Chrome").textContent).toContain("2 of 2 spaces");
    // Return is Continue.
    press("Enter", 13, {}, box());
    await step("Unlock your data for import");
    tap(button("Back"));
    await step("Import now to get connected");
    tap(button("Continue"));
    await step("Unlock your data for import");
    tap(button("Skip"));
    await step("Select spaces to import");
    expect(box().querySelector(".mock")!.textContent).toContain("Personal");
    // A folder opens in the preview, on what is in it.
    const inside = () => [...box().querySelectorAll(".mock li")].map((e) => e.textContent!.replace(/\s+/g, " ").trim());
    expect(inside()).toEqual(["Reading3", "Docs", "News", "Mail + Calendar"]);
    tap(box().querySelector(".mock li button")!);
    expect(sent.at(-1)).toEqual({ do: "importing", title: "folder", url: "0.0" });
    expect(inside()).toEqual(["Reading3", "One", "Two", "Three", "Docs", "News", "Mail + Calendar"]);
    tap(box().querySelector(".mock li button")!);
    expect(inside().length).toBe(4);
    const rows = () => [...box().querySelectorAll<HTMLElement>("[role=checkbox]")];
    expect(rows().map((r) => r.querySelector("small")!.textContent)).toEqual(["12 tabs", "1 tab", "34 tabs", "Search engine"]);
    tap(rows()[1]!);
    expect(sent.at(-1)).toEqual({ do: "importing", title: "space", n: 1, on: false });
    tap(rows()[2]!);
    expect(sent.at(-1)).toEqual({ do: "importing", title: "archive", on: false });
    tap(button("Continue"));
    // Its extensions, one by one, and a look at them.
    await step("Import your extensions");
    expect(rows().map((r) => r.querySelector("b")!.textContent)).toEqual(["Dark Reader", "uBlock Origin Lite", "Vimium"]);
    expect(box().querySelectorAll(".tiles span").length).toBe(2);
    tap(rows()[2]!);
    expect(sent.at(-1)).toEqual({ do: "importing", title: "extension", url: "extension2", on: true });
    expect(box().querySelectorAll(".tiles span").length).toBe(3);
    tap(button("Import 3 Extensions"));
    await step("Importing from Chrome");
    // Not to be shut half-way; what stayed behind can be read.
    expect(box().querySelector("[aria-label=Close]")).toBeNull();
    press("Escape", 27, {}, box());
    expect(box()).not.toBeNull();
    tap(box().querySelector("[aria-label='Tabs & Folders, 13 tabs']")!);
    expect(box().querySelector("[aria-label='Not imported']")!.textContent).toContain("data:text/html,x");
    press("Escape", 27, {}, box());
    expect(box().querySelector("[aria-label='Not imported']")).toBeNull();
    // And out by the button once it can.
    retell((s) => ({ ...s, importing: { ...s.importing!, step: "result", succeeded: false, ready: true } }));
    await step("Something went wrong");
    expect(button("Try Again")).toBeTruthy();
    press("Escape", 27, {}, box());
    expect(sent.at(-1)).toEqual({ do: "importing", title: "close" });
  });
  it("Essential Keyboard Shortcuts come over the page", async () => {
    sent.length = 0;
    retell((s) => ({ ...s, essentials: [{ title: "Open a New Tab", detail: "Open the Command Bar", keys: ["Ctrl", "T"] }] }));
    await vi.waitFor(() => { flushSync(); expect(sent).toContainEqual({ do: "overlay", on: true }); });
    retell((s) => ({ ...s, essentials: undefined }));
    await vi.waitFor(() => { flushSync(); expect(sent).toContainEqual({ do: "overlay", on: false }); });
  });
  it("a sheet takes Return, Esc and nothing from under it", () => {
    const box = () => document.querySelector<HTMLElement>("[role=alertdialog]"), buttons = () => [...box()!.querySelectorAll<HTMLButtonElement>("footer button")];
    const show = (id: string) => { shell.send({ do: "perform", title: id }); flushSync(); };
    show("quit");
    expect(sent).toContainEqual({ do: "overlay", on: true });
    expect(buttons().map((b) => b.getAttribute("aria-label"))).toEqual(["Quit, and don’t ask again", "Cancel", "Quit"]);
    expect(document.activeElement).toBe(box());
    press("Escape", 27, {}, box()!); flushSync();
    expect(sent.at(-2)).toEqual({ do: "dialog", n: 1 });
    expect(box()).toBeNull();
    show("quit"); press("Enter", 13, {}, box()!); flushSync();
    expect(sent.at(-2)).toEqual({ do: "dialog", n: 0 });

    show("install");
    expect(box()!.querySelector(".box")!.textContent).toContain("Display notifications");
    expect(buttons().map((b) => b.disabled)).toEqual([false, true]);
    press("Enter", 13, {}, box()!); flushSync();
    expect(box()).not.toBeNull();
    show("installReady");
    buttons()[1]!.click(); flushSync();
    expect(sent.filter((c) => c.do === "dialog").at(-1)).toEqual({ do: "dialog", n: 0 });

    show("renameFavorite");
    const field = box()!.querySelector("input")!;
    expect([field.value, field.selectionStart, field.selectionEnd]).toEqual(["Mail", 0, 4]);
    field.value = "Post"; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    field.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", isComposing: true, bubbles: true })); flushSync();
    expect(box()).not.toBeNull();
    press("Enter", 13, {}, field); flushSync();
    expect(sent.filter((c) => c.do === "dialog").at(-1)).toEqual({ do: "dialog", n: 0, title: "Post" });
  });
  it("the first launch goes from its cover to the first page", async () => {
    shell.send({ do: "perform", title: "firstLaunch" }); flushSync();
    const box = () => document.querySelector<HTMLElement>("[role=dialog][aria-label=Import]")!;
    const at = (text: string) => vi.waitFor(() => { flushSync(); const all = [...box().querySelectorAll("section")]; expect(all).toHaveLength(1); expect(all[0]!.querySelector("h1")!.textContent).toBe(text); });
    const tap = (e: Element) => { (e as HTMLElement).click(); flushSync(); };
    const button = (title: string) => tap([...box().querySelectorAll<HTMLButtonElement>("button")].find((b) => b.textContent!.trim() === title)!);
    const labelled = (label: string) => box().querySelector<HTMLElement>(`[aria-label="${label}"]`)!;
    // Esc ends the show; it doesn't shut the window, which has no ×.
    press("Escape", 27, {}, box());
    await vi.waitFor(() => { flushSync(); expect(sent).toContainEqual({ do: "importing", title: "introOver" }); });
    await vi.waitFor(() => { flushSync(); expect(box().querySelector("canvas")).toBeNull(); });
    press("Escape", 27, {}, box());
    expect(labelled("Close")).toBeNull();
    expect(sent).not.toContainEqual({ do: "importing", title: "close" });
    button("Get Started");
    await at("Fast, secure, and packed with all your browser essentials");
    const rows = () => [...box().querySelectorAll<HTMLElement>("[role=checkbox]")];
    expect(rows().map((r) => r.getAttribute("aria-checked"))).toEqual(["true", "false"]);
    tap(rows()[1]!);
    expect(sent.at(-1)).toEqual({ do: "importing", title: "atLogin", on: true });
    button("Continue");
    await at("Privacy in Yor,you're in control");
    expect(rows().map((r) => r.querySelector("b")!.textContent)).toEqual(["Standard ad blocking", "Strict ad blocking"]);
    // One at a time, or neither (#2694).
    expect(rows().map((r) => r.getAttribute("aria-checked"))).toEqual(["true", "false"]);
    tap(rows()[1]!);
    expect(sent.at(-1)).toEqual({ do: "importing", title: "strict", on: true });
    expect(rows().map((r) => r.getAttribute("aria-checked"))).toEqual(["false", "true"]);
    tap(rows()[1]!);
    expect(rows().map((r) => r.getAttribute("aria-checked"))).toEqual(["false", "false"]);
    button("Continue");
    await at("Import now to get connected");
    button("Skip");
    await at("Keep your favorites handy");
    tap(labelled("Gmail"));
    expect(sent.at(-1)).toEqual({ do: "importing", title: "pin", url: "gmail.example", on: false });
    button("Pin 1");
    await at("Make it yours");
    tap(labelled("Color 2"));
    tap(labelled("Toolbar: the address bar in a toolbar above the page"));
    expect(box().querySelector(".toolbar")!.textContent).toBe("yorbrowser.com");
    button("Continue");
    await at("Welcome to your newhome on the internet");
    button("Start browsing");
    expect(box()).toBeNull();
  });
  it("Import takes a file, dropped or chosen", async () => {
    shell.send({ do: "perform", title: "importData" });
    shell.send({ do: "importing", title: "pick", url: "zen" });
    shell.send({ do: "importing", title: "next" });
    flushSync();
    const well = document.querySelector<HTMLElement>("[aria-label=File]")!;
    expect(document.querySelector<HTMLInputElement>("input[type=file]")!.accept).toBe(".csv");
    const drop = async (name: string) => {
      const event = new Event("drop", { bubbles: true, cancelable: true }) as Event & { dataTransfer?: object };
      event.dataTransfer = { files: [Object.assign(new File(["url"], name), { text: async () => "url,username,password" })] };
      well.dispatchEvent(event);
      await vi.waitFor(() => expect(sent.at(-1)).toEqual({ do: "importing", title: "file", name, url: "url,username,password" }));
      flushSync();
    };
    await drop("notes.txt");
    expect(document.querySelector("[role=alert]")!.textContent).toContain("The selected file is invalid");
    await drop("logins.csv");
    expect(well.textContent).toContain("logins.csv");
    document.querySelector<HTMLElement>("[aria-label='Remove the file']")!.click(); flushSync();
    expect(well.textContent).toContain("Choose .csv file or drag it here");
  });
  it("Import takes the file Arc left, above the browsers'", async () => {
    const box = () => document.querySelector<HTMLElement>("[role=dialog][aria-label=Import]")!;
    shell.send({ do: "perform", title: "importData" }); flushSync();
    const cards = [...box().querySelectorAll<HTMLButtonElement>("[role=radio]")];
    const card = cards[0]!;
    expect(card.getAttribute("aria-label")).toBe("Arc Data Export");
    expect(card.disabled).toBe(false);
    expect(card.querySelector("small")!.textContent).toBe("An .md file");
    expect(card.querySelector("b, .name")!.textContent).toContain("Arc's file");
    expect(card.querySelector("img")!.getAttribute("src")).toMatch(/arc.*png|^data:image\/png/);
    card.click();
    shell.send({ do: "importing", title: "next" });
    await vi.waitFor(() => { flushSync(); expect(box().querySelector("h1")!.textContent).toBe("Import Arc's exported file"); });
    expect(box().querySelector(".subtitle")!.textContent).toContain("so all tabs come pinned");
    expect(document.querySelector<HTMLInputElement>("input[type=file]")!.accept).toBe(".md,.markdown,.txt");
    const well = document.querySelector<HTMLElement>("[aria-label=File]")!;
    expect(well.textContent).toContain("Choose .md file or drag it here");
    const event = new Event("drop", { bubbles: true, cancelable: true }) as Event & { dataTransfer?: object };
    event.dataTransfer = { files: [Object.assign(new File([""], "Arc Data Export.md"), { text: async () => "# Home" })] };
    well.dispatchEvent(event);
    await vi.waitFor(() => expect(sent.at(-1)).toEqual({ do: "importing", title: "file", name: "Arc Data Export.md", url: "# Home" }));
    flushSync();
    expect(well.textContent).toContain("Arc Data Export.md");
    shell.send({ do: "importing", title: "next" });
    await vi.waitFor(() => { flushSync(); expect(box().querySelector(".subtitle")!.textContent).toContain("Each space comes as a new one"); });
  });
  it("Import says what a browser keeps to itself, and what else to do", async () => {
    const box = () => document.querySelector<HTMLElement>("[role=dialog][aria-label=Import]")!;
    shell.send({ do: "perform", title: "importData" });
    shell.send({ do: "importing", title: "pick", url: "chrome" });
    const kept = "Chrome keeps 12 passwords and 340 cookies to itself: no other app can open them.";
    retell((s) => ({ ...s, importing: { ...s.importing!, name: "Chrome", step: "unlock", ready: true, problem: "Chrome is open and has its cookies locked. Close it, then try again." } }));
    await vi.waitFor(() => { flushSync(); expect(box().querySelector("[role=alert]")?.textContent).toContain("Close it, then try again."); });
    retell((s) => ({ ...s, importing: { ...s.importing!, step: "file", takes: "csv", problem: undefined, kept } }));
    await vi.waitFor(() => { flushSync(); expect(box().querySelector(".subtitle")?.textContent).toBe(`${kept} To bring its passwords, in Chrome, open Settings ▸ Passwords ▸ ⋯ ▸ Export Passwords, then drop the file here.`); });
    retell((s) => ({ ...s, importing: { ...s.importing!, step: "result", succeeded: true, kept } }));
    await vi.waitFor(() => { flushSync(); expect(box().querySelector(".result p")?.textContent).toBe(`${kept} You'll sign in to those sites again in Yor.`); });
    retell((s) => ({ ...s, importing: { ...s.importing!, step: "result", succeeded: true } }));
    await vi.waitFor(() => { flushSync(); expect(box().querySelector(".result p")?.textContent).toContain("you'll be signed in to your sites"); });
  });
  it("Ctrl+Tab shows the recent tabs and letting go of Ctrl picks one", () => {
    press("Tab", 9, { ctrlKey: true });
    press("Tab", 9, { ctrlKey: true });
    expect(document.querySelector("[role=option][aria-selected=true]")?.textContent).toContain("Linear");
    expect(sent).toContainEqual({ do: "overlay", on: true });
    document.body.dispatchEvent(new KeyboardEvent("keyup", { key: "Control", keyCode: 17, bubbles: true }));
    flushSync();
    expect(sent).toContainEqual({ do: "key", code: 17, modifiers: 0, up: true });
    expect(document.querySelector("[role=option]")).toBeNull();
    expect(document.querySelector(".favorites .selected")?.getAttribute("aria-label")).toBe("Linear");
  });
  it("Edit Theme Color… sends what the pad, the swatches and the field do", () => {
    menuOn("h1");
    choose("Edit Theme Color…");
    const card = document.querySelector("[aria-label='Edit Theme Color']")!;
    card.querySelectorAll<HTMLElement>(".swatch")[7]!.click(); flushSync();
    expect(sent).toContainEqual({ do: "theme", title: "swatch", n: 7 });
    expect(card.querySelector("input")!.value).toBe("#6CBAD9");
    const pad = card.querySelector<HTMLElement>(".pad")!;
    pad.setPointerCapture = () => {}; // no pointer of that id here
    for (const [type, x] of [["pointerdown", 40], ["pointermove", 60], ["pointerup", 60]] as const) pad.dispatchEvent(new MouseEvent(type, { clientX: x, clientY: 50, bubbles: true }));
    flushSync();
    expect(sent.slice(-3)).toEqual([{ do: "theme", title: "press", x: 40, y: 50 }, { do: "theme", title: "drag", x: 60, y: 50 }, { do: "theme", title: "release" }]);
    click("Remove a color");
    expect(card.textContent).toContain("Tap to pick a color for this space");
    expect(card.querySelector(".lit")).toBeNull();
    press("Escape", 27);
    expect(sent).toContainEqual({ do: "closeTheme" });
  });
  it("a toast comes over the page without its keys, the next one too", async () => {
    press("C", 67, { ctrlKey: true, shiftKey: true });
    expect(document.querySelector("output")?.textContent).toBe("Copied Current URL");
    expect(sent.at(-1)).toMatchObject({ do: "notice", at: [[0, 0, 0, 0]] });
    expect(sent).not.toContainEqual({ do: "overlay", on: true });
    press("C", 67, { ctrlKey: true, shiftKey: true });
    await vi.waitFor(() => { flushSync(); expect(document.querySelectorAll("output")).toHaveLength(1); });
    expect(sent.at(-1)).toMatchObject({ do: "notice", at: [[0, 0, 0, 0]] });
  });
  const paged = (page: ShellState["page"]) => { retell((s) => ({ ...s, page })); flushSync(); };
  const tabHere = () => { let id = ""; retell((s) => { id = s.spaces.find((p) => p.id === s.focusedSpace)!.selectedTab!; return s; }); return id; };
  it("the link under the pointer is named a moment later, and takes neither the page's keys nor its clicks", async () => {
    paged({ link: { page: tabHere(), address: "https://a.test/", lead: "Open ", emphasis: "https://a.test", trail: " in Peek", fill: "rgb(1 2 3)" } });
    const words = () => document.querySelector("[role=status].link")?.textContent;
    expect(words()).toBeUndefined();
    await vi.waitFor(() => { flushSync(); expect(words()).toBe("Open https://a.test in Peek"); });
    expect(sent.at(-1)).toMatchObject({ do: "notice", at: [[0, 0, 0, 0]] });
    expect(sent).not.toContainEqual({ do: "overlay", on: true });
    paged(undefined);
    await vi.waitFor(() => { flushSync(); expect(words()).toBeUndefined(); });
  });
  it("find in page types, steps and closes", () => {
    const page = tabHere(), bar = () => document.querySelector<HTMLElement>("[role=search]")!;
    paged({ find: { page, query: "crab", matches: "1/3", focus: 1 } });
    const field = bar().querySelector("input")!;
    expect(document.activeElement).toBe(field);
    expect([field.value, bar().querySelector(".count")!.textContent]).toEqual(["crab", "1/3"]);
    const push = (key: string, shiftKey = false) => { bar().querySelector("input")!.dispatchEvent(new KeyboardEvent("keydown", { key, shiftKey, bubbles: true, cancelable: true })); return (sent.at(-1) as { title?: string }).title; };
    expect([push("Enter"), push("Enter", true), push("ArrowUp"), push("ArrowDown")]).toEqual(["findNext", "findPrevious", "findPrevious", "findNext"]);
    field.value = "crabs"; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    expect(sent.at(-1)).toEqual({ do: "page", title: "find", text: "crabs" });
    paged({ find: { page, query: "crabs", none: true, focus: 1 } });
    expect(bar().textContent).toContain("NOT FOUND");
    expect(bar().querySelector("[aria-label=Next]")).toBeNull();
    push("Escape");
    expect(sent).toContainEqual({ do: "page", title: "findClose" });
    expect(sent).not.toContainEqual(expect.objectContaining({ do: "key", code: 27 }));
    paged(undefined);
    expect(bar()).toBeNull();
  });
  it("Back held or right-clicked lists its history; Ctrl opens a row in a new tab", () => {
    const back = document.querySelector<HTMLButtonElement>(".nav [aria-label=Back]")!;
    back.disabled = false;
    vi.useFakeTimers();
    back.dispatchEvent(new MouseEvent("pointerdown", { button: 0 }));
    vi.advanceTimersByTime(800);
    vi.useRealTimers();
    expect(sent.at(-1)).toEqual({ do: "page", title: "history", on: false });
    const count = sent.length;
    back.click();
    expect(sent.length).toBe(count);
    back.dispatchEvent(new MouseEvent("contextmenu", { cancelable: true }));
    expect(sent.length).toBe(count + 1);
    paged({ history: { n: 1, page: tabHere(), forward: false, rows: [{ n: 7, title: "One", url: "https://a.test/" }, { n: 5, title: "Two", url: "https://b.test/" }], fill: "red", hover: "blue", ink: "white" } });
    expect(sent).toContainEqual({ do: "overlay", on: true });
    const rows = [...document.querySelectorAll<HTMLElement>(".history [role=menuitem]")];
    expect(rows.map((r) => r.textContent)).toEqual(["One", "Two"]);
    rows[1]!.dispatchEvent(new MouseEvent("click", { ctrlKey: true, bubbles: true }));
    expect(sent.at(-1)).toEqual({ do: "page", title: "goTo", n: 5, on: true });
    document.querySelector(".history")!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    expect(sent.at(-1)).toEqual({ do: "page", title: "historyClosed" });
    paged(undefined);
  });
  const asking = (over: Partial<import("../src/host").DialogState> = {}): import("../src/host").DialogState => ({ title: "a.test says", message: "One\nTwo", lines: [], icon: "none", requiresInput: false, held: false, spacing: [38.5, 10, 16, 26], width: 450, outset: 10.5,
    buttons: [{ n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "OK", key: "↩", style: "accent", leading: false }], ...over });
  it("a page's own dialog is over that page, and leaves the window its keys", () => {
    const page = tabHere(), sheet = () => document.querySelector<HTMLElement>("[role=alertdialog]");
    paged({ asks: [{ page, n: 3, dialog: asking({ input: "Crab" }) }] });
    expect(sheet()!.getAttribute("aria-label")).toBe("a.test says");
    expect(document.querySelector(".veil.within")).toBeTruthy();
    const field = sheet()!.querySelector("input")!;
    expect([document.activeElement, field.value]).toEqual([field, "Crab"]);
    const count = sent.length;
    document.body.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }));
    expect(sent.slice(count)).not.toContainEqual(expect.objectContaining({ title: "answer" }));
    field.value = "Lobster"; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    field.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }));
    expect(sent.at(-1)).toEqual({ do: "page", title: "answer", id: page, n: 0, text: "Lobster" });
    field.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }));
    expect(sent.at(-1)).toMatchObject({ title: "answer", n: 1 });
    expect(sent.slice(count)).not.toContainEqual({ do: "overlay", on: true });
    paged({ asks: [{ page: "elsewhere", n: 4, dialog: asking() }] });
    expect(document.querySelectorAll(".veil.within").length).toBeLessThanOrEqual(1);
    paged(undefined);
    expect(sheet()).toBeNull();
  });
  it("an http page has the red lock before its address, and a certificate opens from its badge", () => {
    const lock = () => document.querySelector(".address [aria-label='Not Secure']");
    paged({ insecure: true });
    expect(lock()).toBeTruthy();
    paged(undefined);
    expect(lock()).toBeNull();
    const controls = { tiles: [], more: [], settings: [], canBoost: false, boosts: [], secure: true };
    retell((s) => ({ ...s, siteControls: { ...controls, certificate: true } })); flushSync();
    document.querySelector<HTMLElement>("button.secure")!.click();
    expect(sent.at(-1)).toEqual({ do: "siteAct", title: "certificate" });
    retell((s) => ({ ...s, siteControls: controls })); flushSync();
    expect(document.querySelector("button.secure")).toBeNull();
    retell((s) => ({ ...s, siteControls: undefined })); flushSync();
  });
  it("Ctrl-click on Back asks for the page before in a new tab, and a plain one goes back", () => {
    retell((s) => ({ ...s, back: true })); flushSync();
    const back = document.querySelector<HTMLElement>("[aria-label=Back]")!;
    back.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, ctrlKey: true, detail: 1 }));
    expect(sent.at(-1)).toEqual({ do: "page", title: "historyTab", on: false });
    back.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, detail: 1 }));
    expect(sent.at(-1)).toMatchObject({ do: "perform", title: "goBack" });
  });
  it("over a page that has the screen only a toast shows", () => {
    paged({ full: true });
    retell((s) => ({ ...s, page: { full: true }, toast: { n: 900, text: "To exit full screen, press Esc." } })); flushSync();
    expect(document.querySelector(".window.full > output")?.textContent).toContain("press Esc");
    paged(undefined);
    expect(document.querySelector(".window.full")).toBeNull();
  });
  it("the sites that open links are listed, and removed one by one", () => {
    const list = (groups: import("../src/host").LinkHandlersState["groups"]) => { retell((s) => ({ ...s, settings: { page: "views", tab: "tabs", tabs: [{ id: "tabs", title: "Tabs", first: "views", pages: [] }], sections: [], linkHandlers: { groups } } })); flushSync(); };
    const by = (name: string) => document.querySelector<HTMLElement>(`[aria-label="${name}"]`);
    list([]);
    expect(by("Websites that open links")!.textContent).toContain("When a website like Gmail");
    list([{ id: "Default", rows: [{ n: 0, host: "mail.test", detail: "Opens email links", scheme: "mailto", tip: "Stop it opening these links" }] }]);
    by("Remove mail.test")!.click();
    expect(sent.at(-1)).toEqual({ do: "linkHandlers", title: "remove", url: "Default", n: 0 });
    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }));
    expect(sent.at(-1)).toEqual({ do: "linkHandlers", title: "close" });
    retell((s) => ({ ...s, settings: undefined })); flushSync();
  });
  it("pop-ups held back are offered from the address field", () => {
    const page = tabHere();
    paged({ popups: [{ page, title: "Pop-ups Blocked", heading: "2 Pop-ups Blocked on This Page", rows: [{ n: 1, title: "pop.test/1", url: "https://pop.test/1" }, { n: 2, title: "pop.test/2", url: "https://pop.test/2" }], all: "Open All 2 Pop-ups", allow: "Always Allow Pop-ups from a.test" }] });
    const open = () => { document.querySelector<HTMLElement>("[aria-label='Pop-ups Blocked']")!.click(); flushSync(); };
    open(); choose("pop.test/2");
    expect(sent).toContainEqual({ do: "page", title: "popup", id: page, n: 2 });
    open(); choose("Always Allow Pop-ups from a.test");
    expect(sent).toContainEqual({ do: "page", title: "allowPopups", id: page, on: true });
    paged(undefined);
  });
  it("a page's permission request leaves the page usable: under the address field, or a card without the sidebar", async () => {
    const ask = () => { shell.send({ do: "perform", title: "askPermission" }); flushSync(); return document.querySelector<HTMLElement>("[role=dialog]")!; };
    expect(ask().textContent).toContain("Allow meet.example.com to access your camera, microphone?");
    expect(document.querySelector("[data-name='camera.fill']")).not.toBeNull();
    expect(sent.at(-1)).toMatchObject({ do: "notice", at: [[0, 0, 0, 0]] });
    expect(sent).not.toContainEqual({ do: "overlay", on: true });
    [...document.querySelectorAll<HTMLElement>("[role=dialog] button")].find((b) => b.textContent === "Allow")!.click();
    flushSync();
    expect(sent).toContainEqual({ do: "permission", n: 1, on: true });
    await vi.waitFor(() => { flushSync(); expect(document.querySelector("[role=dialog]")).toBeNull(); });
    await vi.waitFor(() => expect(sent.at(-1)).toEqual({ do: "notice", at: [] }));
    press("s", 83, { ctrlKey: true });
    expect(ask().textContent).toContain("wants to use your camera and microphone");
    ask().querySelector<HTMLElement>("button")!.click();
    expect(sent).toContainEqual({ do: "permission", n: 1, on: false });
  });
  it("a press on the page beside the Library leaves it, when Settings says so", () => {
    press("l", 76, { ctrlKey: true, shiftKey: true });
    const beside = () => document.querySelectorAll<HTMLElement>("[data-beside]");
    expect(beside().length).toBe(0);
    retell((s) => ({ ...s, library: { ...s.library!, besideLeaves: true } }));
    expect(beside().length).toBe(1);
    const down = (button: number) => { beside()[0]!.dispatchEvent(new MouseEvent("pointerdown", { button, bubbles: true })); flushSync(); };
    sent.length = 0;
    down(2);
    expect(sent).not.toContainEqual({ do: "library", title: "leave" });
    down(0);
    expect(sent).toContainEqual({ do: "library", title: "leave" });
  });
  it("hovering the Library button lists the downloads, and leaving closes them", async () => {
    const aside = document.querySelector<HTMLElement>("aside")!, library = document.querySelector<HTMLElement>("[aria-label=Library]")!;
    library.getBoundingClientRect = () => new DOMRect(10, 700, 32, 32);
    const move = (x: number, y: number) => { aside.dispatchEvent(new MouseEvent("pointermove", { clientX: x, clientY: y, bubbles: true })); flushSync(); };
    const list = () => document.querySelector("ul[aria-label=Downloads]")!;
    move(20, 300);
    move(20, 710);
    expect(sent).not.toContainEqual({ do: "downloadsOpen", on: true }); // 0.2 s first
    await vi.waitFor(() => { flushSync(); expect(list().classList).toContain("shown"); });
    expect([...list().querySelectorAll(".row")].map((r) => r.textContent!.trim().replace(/\s+/g, " "))).toEqual(["Papers.zip6 minutes ago", "Film.mp44.7/24.0 MB · 12s"]);
    expect(library.querySelector("[role=progressbar]")?.getAttribute("aria-valuenow")).toBe("20");
    list().querySelector("img")!.dispatchEvent(new Event("error"));
    flushSync();
    expect(list().querySelector("img")).toBeNull();
    list().querySelector<HTMLElement>(".row")!.click();
    expect(sent.at(-1)).toEqual({ do: "downloadAct", title: "open", url: "a" });
    list().querySelector<HTMLElement>("[aria-label='Cancel Download']")!.click();
    expect(sent.at(-1)).toEqual({ do: "downloadAct", title: "cancel", url: "live-1" });
    list().querySelector(".row")!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }));
    flushSync();
    choose("Hide from Yor");
    expect(sent).toContainEqual({ do: "downloadAct", title: "hide", url: "a" });
    move(20, 300);
    await vi.waitFor(() => { flushSync(); expect(list().classList).not.toContain("shown"); });
  });
  it("opens the Library in the sidebar's place: searches, filters and restores", async () => {
    const shelf = () => document.querySelector<HTMLElement>("aside[aria-label=Library]"), rows = () => [...shelf()!.querySelectorAll(".row .title")].map((e) => e.textContent);
    const button = (name: string) => [...shelf()!.querySelectorAll<HTMLElement>("button")].find((b) => b.textContent === name || b.getAttribute("aria-label") === name)!;
    click("Library");
    expect(shelf()!.style.width).toBe("417px");
    expect(document.querySelector("main")!.style.width).toBe(`${innerWidth - 328 - 10}px`);
    expect(document.querySelector<HTMLElement>(".side")!.inert).toBe(true);
    expect(rows()).toEqual(["Papers.zip", "Film.mp4"]);
    button("Archived Tabs").click();
    flushSync();
    expect(sent.at(-1)).toEqual({ do: "library", title: "show", url: "archive" });
    expect(rows()).toEqual(["Weather in Paris", "Arch Wiki"]);
    type("zzz", shelf()!.querySelector("input")!);
    expect(shelf()!.querySelector(".empty")!.textContent).toBe("No matches");
    type("arch", shelf()!.querySelector("input")!);
    expect(rows()).toEqual(["Arch Wiki"]);
    button("Filter").click();
    flushSync();
    button("Manually Closed").click();
    flushSync();
    expect(button("Manually Closed").getAttribute("aria-pressed")).toBe("true");
    press("Escape", 27);
    expect(shelf()!.querySelector(".filter")!.classList).toContain("on");
    shelf()!.querySelector<HTMLElement>(".row .open")!.click();
    expect(sent.at(-1)).toEqual({ do: "library", title: "preview", id: "old-2" }); // only the arrow restores
    shelf()!.querySelector<HTMLElement>(".row [aria-label=Restore]")!.click();
    flushSync();
    expect(shelf()).toBeTruthy(); // it stays; the toast goes to the tab
    document.querySelector<HTMLElement>("output button")!.click();
    flushSync();
    expect(shelf()).toBeNull();
    expect(document.querySelector("[aria-current=page]")?.textContent).toContain("Arch Wiki");
    click("Library");
    press("Escape", 27);
    expect(shelf()).toBeNull();
    expect(document.querySelector("main")!.style.width).toBe("");
  });
  it("never has a cloud's file read for its icon", () => {
    const asked = (file: { path: string; cloud?: boolean }) => new URL(mediaIcon(file)).searchParams.get("path");
    expect(asked({ path: "C:/Users/ada/Downloads/setup.exe" })).toBe("C:/Users/ada/Downloads/setup.exe");
    expect(asked({ path: "C:/Users/ada/OneDrive/Down.loads/setup.EXE", cloud: true })).toBe("cloud.EXE");
    expect(asked({ path: "C:/Users/ada/OneDrive/Down.loads/folder", cloud: true })).toBe("cloud");
  });
  it("leaves Media open and empty when its introduction is closed (#2320)", () => {
    const shelf = () => document.querySelector<HTMLElement>("aside[aria-label=Library]")!;
    click("Library");
    shelf().querySelector<HTMLElement>("[role=tab][aria-label=Media]")!.click(); flushSync();
    shelf().querySelector<HTMLElement>(".card .shut")!.click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "library", title: "mediaClosed" });
    expect([shelf().querySelector(".card"), shelf().querySelector(".none strong")?.textContent]).toEqual([null, "Nothing here yet!"]);
  });
  it("shows the computer's media once asked, previews them and steps through them", async () => {
    const shelf = () => document.querySelector<HTMLElement>("aside[aria-label=Library]")!, tiles = () => [...shelf().querySelectorAll<HTMLElement>(".tile[title]:not([role])")];
    const over = () => document.querySelector<HTMLElement>("[role=dialog]"), name = () => over()?.querySelector("strong")!.textContent;
    const closed = () => vi.waitFor(() => { flushSync(); expect(over()).toBeNull(); });
    const menu = (on: Element) => { on.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync(); return [...document.querySelectorAll(".menu > .rows > *")].map((e) => e.tagName === "HR" ? "—" : e.textContent!.trim()); };
    click("Library");
    const tab = shelf().querySelector<HTMLElement>("[role=tab][aria-label=Media]")!;
    expect(menu(tab)).toEqual(["Show media", "Documents✓", "Desktop✓", "Screenshots✓", "Downloads✓"]);
    choose("Desktop✓");
    expect(sent).toContainEqual({ do: "library", title: "mediaFolder", url: "desktop" });
    tab.click();
    flushSync();
    expect(shelf().querySelector(".card strong")!.textContent).toBe("Your Media in the Library");
    expect(shelf().querySelector<HTMLInputElement>("input")!.placeholder).toBe("Search Media…");
    expect(shelf().querySelector(".filter")).toBeNull();
    [...shelf().querySelectorAll("button")].find((b) => b.textContent === "Show Media")!.click();
    flushSync();
    expect(sent).toContainEqual({ do: "library", title: "mediaOn", on: true });
    expect(tiles().map((t) => t.title)).toEqual(["Sunset.png", "Holiday.mp4", "Chart.webp"]);
    expect(tiles().map((t) => !!t.querySelector(".play"))).toEqual([false, true, false]);
    // The engine draws the file; a picture it can't draw has the system's icon, then nothing.
    const picture = () => tiles()[0]!.querySelector("img");
    expect(picture()!.getAttribute("src")).toBe("./media/thumb.png?size=276&t=1000&path=%2Fhome%2Fme%2FPictures%2FSunset.png");
    // A video's is its own first frame.
    const video = tiles()[1]!.querySelector("video")!;
    expect([video.getAttribute("src"), video.muted, video.autoplay, video.controls]).toEqual(["cra-media:file?t=999&path=%2Fhome%2Fme%2FPictures%2FHoliday.mp4", true, false, false]);
    Object.defineProperties(video, { videoWidth: { value: 200 }, videoHeight: { value: 100 } });
    video.dispatchEvent(new Event("loadedmetadata")); flushSync();
    const shape = tiles()[1]!.querySelector<HTMLElement>(".picture")!.style;
    expect(parseFloat(shape.width) / parseFloat(shape.height)).toBeCloseTo(2, 0);
    picture()!.dispatchEvent(new Event("error")); flushSync();
    expect(picture()!.getAttribute("src")).toContain("chrome://fileicon/?path=%2Fhome");
    picture()!.dispatchEvent(new Event("error")); flushSync();
    expect(picture()).toBeNull();
    expect(menu(tab)).toEqual(["Show media", "Documents✓", "Desktop", "Screenshots✓", "Downloads✓", "—", "Hide Media"]);
    document.querySelector("[role=menu]")!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true })); flushSync();
    expect(menu(tiles()[1]!)).toEqual(["Copy Video", "—", "Show in Folder", "—", "Hide from Yor"]);
    choose("Copy Video");
    expect(sent).toContainEqual({ do: "library", title: "mediaCopy", url: "/home/me/Pictures/Holiday.mp4" });

    tiles()[0]!.click(); flushSync();
    expect(name()).toBe("Sunset.png");
    expect(over()!.querySelector("header span")!.textContent).toBe("2 minutes ago");
    expect(sent).toContainEqual({ do: "overlay", on: true });
    expect(over()!.querySelector<HTMLButtonElement>("[aria-label=Previous]")!.disabled).toBe(true);
    press("ArrowLeft", 37); expect(name()).toBe("Sunset.png");
    press("ArrowRight", 39); expect(name()).toBe("Holiday.mp4");
    expect(over()!.querySelector("video[controls]")!.getAttribute("src")).toBe("cra-media:file?t=999&path=%2Fhome%2Fme%2FPictures%2FHoliday.mp4");
    press(" ", 32); expect(name()).toBe("Holiday.mp4"); // the video's
    over()!.querySelector<HTMLElement>("[aria-label=More]")!.click(); flushSync();
    choose("Hide from Yor");
    expect(name()).toBe("Chart.webp"); // the next one
    press("ArrowLeft", 37); expect(name()).toBe("Sunset.png");
    press(" ", 32); await closed();
    expect(shelf()).toBeTruthy(); // the Library stays
    tiles()[1]!.click(); flushSync();
    press("Escape", 27); await closed();
    expect(shelf()).toBeTruthy();
    tiles()[1]!.click(); flushSync();
    over()!.querySelector<HTMLElement>(".open")!.click(); flushSync();
    expect(sent).toContainEqual({ do: "library", title: "mediaOpen", url: "/home/me/Pictures/Chart.webp" });
    await closed();
    type("zzz", shelf().querySelector("input")!);
    expect(shelf().querySelector(".none")!.textContent!.trim()).toBe("No matches");
  });
  it("places the media as the Mac does", () => {
    expect([tileSide(304), tileSide(80), overhang(132)]).toEqual([132, 60, 5]);
    expect(inTile(132)).toEqual({ x: 13, y: 26, w: 106, h: 80 });
    expect(inTile(132, { w: 100, h: 200 })).toEqual({ x: 40, y: 13, w: 53, h: 106 });
    const panel = panelIn(1728, 1084); // Arc's
    expect(panel).toEqual({ x: 199, y: 133, w: 1330, h: 818 });
    const media = inPanel({ w: 1600, h: 900 }, panel);
    expect(media).toEqual({ x: 15, y: 67, w: 1300, h: 731 });
    expect(mediaLook.preview.header).toBe(46);
    // The panel put on a thumbnail: its picture lies on it.
    const thumb = { x: 20, y: 300, w: 130, h: 73.1 }, [dx, dy, sx, sy] = onto(thumb, panel, media)!.match(/-?[\d.]+/g)!.map(Number) as [number, number, number, number];
    const mx = panel.x + panel.w / 2, my = panel.y + panel.h / 2;
    expect(mx + dx + (panel.x + media.x - mx) * sx).toBeCloseTo(20, 3);
    expect(my + dy + (panel.y + media.y - my) * sy).toBeCloseTo(300, 3);
    expect(onto(undefined, panel, media)).toBeUndefined();
  });
  it("shows the spaces as cards, renamed and moved in place", () => {
    click("Library");
    document.querySelector<HTMLElement>("[role=tab][aria-label=Spaces]")!.click();
    flushSync();
    const cards = () => [...document.querySelectorAll<HTMLElement>(".card")], named = () => cards().map((c) => c.getAttribute("aria-label"));
    expect(cards().map((c) => c.style.left)).toEqual(["27px", "291px"]);
    expect(cards()[1]!.textContent).toContain("Arch Linux");
    cards()[0]!.querySelector<HTMLElement>(".name")!.click();
    flushSync();
    const name = cards()[0]!.querySelector<HTMLInputElement>("header input")!;
    name.value = "Atelier";
    name.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true }));
    flushSync();
    expect(sent).toContainEqual({ do: "renameItem", id: "studio", title: "Atelier", on: true });
    const handle = cards()[0]!.querySelector<HTMLElement>(".move")!;
    handle.setPointerCapture = () => {};
    const at = (type: string, x: number) => { handle.dispatchEvent(new MouseEvent(type, { clientX: x, clientY: 700, bubbles: true })); flushSync(); };
    at("pointerdown", 160);
    at("pointermove", 460);
    expect(cards()[1]!.style.left).toBe("27px");
    at("pointerup", 460);
    expect(sent).toContainEqual({ do: "library", title: "moveSpace", id: "studio", n: 1 });
    expect(named()[0]).toBe("Nuit");
    cards()[0]!.querySelector<HTMLElement>("[aria-label='Clear Today']")!.click();
    expect(sent).toContainEqual({ do: "act", id: expect.any(String), title: "clearToday" });
  });
  const boostMenuOn = (on: Element) => { on.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync(); return [...document.querySelectorAll(".menu > .rows > *")].map((e) => e.tagName === "HR" ? "—" : e.textContent!.trim()); };
  it("lists the Library's Boosts: visits, turns, renames, shares and deletes them", () => {
    const shelf = () => document.querySelector<HTMLElement>("aside[aria-label=Library]")!, rows = () => [...shelf().querySelectorAll<HTMLElement>(".row")];
    const part = (i: number, of: string) => rows()[i]!.querySelector<HTMLElement>(of)!;
    click("Library");
    shelf().querySelector<HTMLElement>("[role=tab][aria-label=Boosts]")!.click(); flushSync();
    expect(shelf().querySelector<HTMLInputElement>("input")!.placeholder).toBe("Search Boosts…");
    expect(shelf().querySelector(".filter")).toBeNull();
    expect(rows().map((r) => r.querySelector(".open")!.getAttribute("aria-label"))).toEqual(["Ink, example.com", "Calm, news.example, off", "Tidy, video.example"]);
    expect(rows().map((r) => !!r.querySelector(".tile > svg"))).toEqual([false, true, false]); // off: struck through
    part(1, "[role=switch]").click(); flushSync();
    expect(sent).toContainEqual({ do: "boost", title: "toggle", id: "b-calm" });
    expect(part(1, "[role=switch]").getAttribute("aria-checked")).toBe("true");
    // Its own boosts can only be turned off.
    expect(boostMenuOn(rows()[2]!)).toEqual(["Turn Off"]);
    choose("Turn Off");
    expect(sent).toContainEqual({ do: "boost", title: "toggle", id: "b-own" });
    expect(boostMenuOn(rows()[1]!)).toEqual(["Edit Boost…", "Rename", "Share Boost…", "Delete"]);
    expect([...document.querySelectorAll<HTMLButtonElement>("[role=menuitem]")].map((b) => b.disabled)).toEqual([false, false, true, false]);
    choose("Rename");
    const field = () => rows()[1]!.querySelector<HTMLInputElement>("input")!;
    expect(field().value).toBe("Calm");
    field().dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true })); flushSync();
    expect(field()).toBeNull();
    expect(sent.some((c) => c.do === "boost" && c.title === "rename")).toBe(false);
    boostMenuOn(rows()[1]!); choose("Rename");
    field().value = "Quiet"; field().dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true })); flushSync();
    expect(sent.filter((c) => c.do === "boost" && c.title === "rename")).toEqual([{ do: "boost", title: "rename", id: "b-calm", url: "Quiet" }]);
    expect(part(1, ".title").textContent).toBe("Quiet");
    boostMenuOn(rows()[0]!); choose("Share Boost…");
    expect(sent).toContainEqual({ do: "boost", title: "share", id: "b-ink" });
    boostMenuOn(rows()[1]!); choose("Delete");
    expect(rows()).toHaveLength(2);
    part(0, ".open").click(); flushSync();
    expect(sent).toContainEqual({ do: "boost", title: "visit", id: "b-ink" });
    type("zzz", shelf().querySelector("input")!);
    expect(shelf().querySelector(".empty strong")!.textContent!.trim()).toBe("No matches");
  });
  it("edits a Boost beside the page", async () => {
    await codeReady();
    const panel = () => document.querySelector<HTMLElement>(".place [role=dialog]"), labelled = (l: string) => panel()!.querySelector<HTMLElement>(`[aria-label="${l}"]`)!;
    const press = (l: string) => { labelled(l).click(); flushSync(); }, named = (t: string) => { [...panel()!.querySelectorAll("button")].find((b) => b.textContent!.trim() === t)!.click(); flushSync(); };
    const items = () => [...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent!.trim());
    click("Site Control Center");
    const site = document.querySelector<HTMLElement>("[aria-label='Site Control Center'][role=dialog]")!;
    expect([...site.querySelectorAll("h2")].map((h) => h.firstChild!.textContent)).toEqual(["Extensions", "Boosts", "Settings"]);
    expect([...site.querySelectorAll(".boost")].map((b) => b.textContent!.trim())).toEqual(["InkEnabled", "TidyEnabled"]);
    expect(site.querySelectorAll(".edit")).toHaveLength(1); // not Cra's own
    site.querySelector<HTMLElement>(".boost .switch")!.click(); flushSync();
    expect(sent).toContainEqual({ do: "boost", title: "toggle", id: "b-ink" });
    expect(site.querySelector(".boost")!.textContent).toContain("Disabled");
    site.querySelector<HTMLElement>("[aria-label='New Boost']")!.click(); flushSync();
    expect(sent).toContainEqual({ do: "siteAct", title: "newBoost" });
    expect(panel()!.getAttribute("aria-label")).toBe("My Boost");
    expect(panel()!.style.width).toBe("183px");
    // The page keeps its keys: the panel is a cover, not an overlay.
    expect(sent.filter((c) => c.do === "overlay").at(-1)).toEqual({ do: "overlay", on: false });
    expect(sent.some((c) => c.do === "notice")).toBe(true);
    expect(labelled("Undo")).toHaveProperty("disabled", true);
    press("Invert lightness");
    expect(sent.at(-1)).toEqual({ do: "boost", title: "invert" });
    expect(labelled("Invert lightness").getAttribute("aria-pressed")).toBe("true");
    press("Undo");
    expect(sent.at(-1)).toEqual({ do: "boost", title: "undo" });
    const fonts = panel()!.querySelectorAll<HTMLElement>(".fonts button");
    expect(fonts).toHaveLength(boostLook.fonts.length);
    fonts[2]!.click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "boost", title: "font", n: boostLook.fonts[2]!.at });
    expect(panel()!.querySelectorAll(".picked")).toHaveLength(1);
    // A click takes the next size, a right click lists them.
    const listed = (l: string) => { labelled(l).dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true })); flushSync(); };
    press("Size");
    expect(sent.at(-1)).toEqual({ do: "boost", title: "nextSize" });
    expect([labelled("Size").textContent, labelled("Size").style.getPropertyValue("--says")]).toEqual(["110%", "#FFA012"]);
    listed("Size");
    expect(items()).toEqual(boostLook.sizes.map((s) => s.title));
    choose(boostLook.sizes[4]!.title);
    expect(sent).toContainEqual({ do: "boost", title: "size", n: 4 });
    press("Case");
    expect([sent.at(-1), labelled("Case").textContent]).toEqual([{ do: "boost", title: "nextCase" }, "AA"]);
    listed("Case");
    choose(boostLook.cases[1]!);
    expect(sent).toContainEqual({ do: "boost", title: "case", n: 1 });
    const wheel = labelled("Color");
    wheel.setPointerCapture = () => {}; // no pointer of that id here
    wheel.getBoundingClientRect = () => ({ x: 100, y: 200, width: 147, height: 147 }) as DOMRect;
    for (const [kind, x, y] of [["pointerdown", 173.5, 303.5], ["pointermove", 183.5, 273.5], ["pointerup", 0, 0], ["pointermove", 1, 1]] as const) wheel.dispatchEvent(new MouseEvent(kind, { bubbles: true, clientX: x, clientY: y }));
    flushSync();
    expect(sent.slice(-3)).toEqual([{ do: "boost", title: "press", x: 0, y: 30 }, { do: "boost", title: "drag", x: 10, y: 0 }, { do: "boost", title: "release" }]);
    press("Advanced color controls");
    const range = document.querySelector<HTMLInputElement>(".advanced input")!;
    expect([...document.querySelectorAll(".advanced label")].map((l) => l.textContent)).toEqual(["Contrast", "Brightness", "Original Saturation"]);
    range.value = "70"; range.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    expect(sent.at(-1)).toEqual({ do: "boost", title: "contrast", x: 70 });
    window.dispatchEvent(new MouseEvent("pointerdown", { bubbles: true })); flushSync();
    named("My Boost");
    expect(items()).toEqual(["Rename this Boost…", "Shuffle", "Reset all Edits", "Delete this Boost", "Share Boost…", "All Boosts…"]);
    choose("Rename this Boost…");
    expect(sent).toContainEqual({ do: "boost", title: "askRename" });
    // Code.
    named("Code");
    expect(panel()!.style.width).toBe("480px");
    const text = () => panel()!.querySelector<HTMLElement>("[role=textbox]")!;
    expect(text().getAttribute("aria-label")).toBe("CSS");
    EditorView.findFromDOM(text())!.dispatch({ changes: { from: 0, insert: "p { color: red }" } }); flushSync();
    expect(sent.at(-1)).toMatchObject({ do: "boost", title: "css", url: "p { color: red }" });
    expect(panel()!.querySelector("[aria-label='Refresh this Page']")).toBeNull();
    named("JS");
    expect(text().getAttribute("aria-label")).toBe("JavaScript");
    expect(EditorView.findFromDOM(text())!.state.doc.toString()).toBe("");
    // The one warning about sharing a script, until it is dismissed.
    expect(panel()!.querySelector(".notice")!.textContent).toBe("When you share a Boost, its JavaScript is left out.");
    press("Dismiss");
    expect(panel()!.querySelector(".notice")).toBeNull();
    press("Refresh this Page");
    expect(sent.at(-1)).toEqual({ do: "boost", title: "reload" });
    press("Show Selector Picker");
    expect(labelled("Hide Selector Picker").getAttribute("aria-pressed")).toBe("true");
    named("Back");
    expect([...panel()!.querySelectorAll("button")].find((b) => b.textContent!.startsWith("Code"))!.textContent).toBe("CodeCSS");
    press("Done");
    expect(sent).toContainEqual({ do: "boost", title: "close" });
    expect(panel()).toBeNull();
  });
  it("zaps: a shelf under the page puts things back", () => {
    const shelf = () => document.querySelector<HTMLElement>("[role=toolbar][aria-label=Zap]"), cells = () => [...shelf()!.querySelectorAll<HTMLElement>(".cells button")];
    shell.send({ do: "perform", title: "newBoost" }); flushSync();
    const zap = () => document.querySelector<HTMLElement>(".place [aria-label^=Zap]")!;
    zap().click(); flushSync();
    expect(sent).toContainEqual({ do: "boost", title: "zap" });
    expect(shelf()!.textContent).toContain("Click elements on the page to Zap them");
    expect(document.querySelector("main")!.style.marginBottom).toContain("58px"); // the page gives it its room
    for (const url of ["#ad", ".promo"]) shell.send({ do: "boost", title: "zapped", url });
    flushSync();
    expect(zap().getAttribute("aria-label")).toBe("Zap, 2");
    expect(cells().map((c) => c.getAttribute("aria-label"))).toEqual(["Restore #ad", "Restore .promo"]);
    expect(shelf()!.textContent).toContain("Click to unzap");
    cells()[1]!.dispatchEvent(new MouseEvent("pointerenter")); flushSync();
    expect(sent.at(-1)).toEqual({ do: "boost", title: "dim", on: true });
    expect(shelf()!.querySelector(".pill")!.textContent).toBe("Restore .promo");
    cells()[1]!.click(); flushSync();
    expect(sent.slice(-2)).toEqual([{ do: "boost", title: "dim", on: false }, { do: "boost", title: "unzap", n: 1 }]);
    expect(cells()).toHaveLength(1);
    shelf()!.querySelector<HTMLElement>(".end")!.click(); flushSync();
    expect(shelf()).toBeNull();
  });
  it("offers a picked element's selectors, once", () => {
    const picked = () => sent.filter((c) => c.do === "boost" && c.title === "picked");
    shell.send({ do: "perform", title: "newBoost" });
    shell.send({ do: "boost", title: "clicked" }); flushSync();
    expect([...document.querySelectorAll<HTMLButtonElement>("[role=menuitem]")].map((b) => b.disabled)).toEqual([false, true, true]);
    choose("Copy selector for this element");
    expect(picked()).toEqual([{ do: "boost", title: "picked", url: "copyThis" }]);
    expect(document.querySelector("[role=menu]")).toBeNull();
    // Closed with nothing chosen, the page picks on.
    shell.send({ do: "boost", title: "clicked" }); flushSync();
    document.querySelector("[role=menu]")!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true })); flushSync();
    expect(picked().at(-1)).toEqual({ do: "boost", title: "picked" });
    expect(document.querySelector("[role=menu]")).toBeNull();
  });
  it("New Boost is in the + menu and the open tab's, for a website", () => {
    const boost = () => [...document.querySelectorAll<HTMLButtonElement>("[role=menuitem]")].find((b) => b.textContent!.trim().startsWith("New Boost"))!;
    click("Create");
    expect(boost().disabled).toBe(false);
    choose("New Boost");
    expect(sent).toContainEqual({ do: "perform", title: "newBoost" });
    const row = document.querySelector("nav [aria-current=page]")!;
    expect(boostMenuOn(row)).toContain("Customize Page…");
    choose("Customize Page…");
    expect(sent.filter((c) => c.do === "perform" && c.title === "newBoost")).toHaveLength(2);
  });
  it("draws the Boosts' arc and sparks as the Mac does", () => {
    expect(arc([10, 0], Math.PI / 2)).toMatch(/^M10 0A10 10 0 0 1 [\d.e-]+ 10$/);
    expect(arc([10, 0], 5)).toContain("A10 10 0 1 1");
    expect(star(1)).toMatch(/^M0 -1Q0.180 -0.180 1 0Q0.180 0.180 0 1/);
    const s = boostLook.sparks[0]!;
    expect(sparkAt(0, s.start).scale).toBe(0);
    expect(sparkAt(0, s.start + s.life / 2).scale).toBeCloseTo(1);
    expect(sparkAt(0, 3).turn).toBe(90);
  });
  it("opens the Site Control Center: runs, pins and removes an extension, and closes", () => {
    const panel = () => document.querySelector<HTMLElement>("[aria-label='Site Control Center'][role=dialog]");
    const last = () => sent.filter((c) => c.do !== "overlay").at(-1);
    click("Site Control Center");
    expect(panel()!.textContent).toContain("Secure");
    expect(sent).toContainEqual({ do: "overlay", on: true });
    expect([...panel()!.querySelectorAll(".tile")].map((t) => t.getAttribute("aria-label"))).toEqual(["Buoy", "Anchor", "Add Extension"]);
    panel()!.querySelector<HTMLElement>("[aria-label=Pin]")!.click();
    flushSync();
    expect(last()).toEqual({ do: "extensionAct", title: "pin", url: "anchor" });
    expect(panel()!.querySelectorAll(".pinned")).toHaveLength(2);
    panel()!.querySelector("[aria-label=Anchor]")!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }));
    flushSync();
    choose("Remove from Yor");
    expect(last()).toEqual({ do: "extensionAct", title: "remove", url: "anchor" });
    click("Site Control Center");
    // The site's own switch, which leaves the panel open.
    const blocking = () => panel()!.querySelector<HTMLElement>("section:last-of-type .switch")!;
    expect(blocking().getAttribute("aria-label")).toBe("Ad Blocking, On");
    blocking().click();
    flushSync();
    expect(last()).toEqual({ do: "siteAct", title: "blocking" });
    expect(blocking().textContent).toContain("Off · Reload page");
    expect(blocking().getAttribute("aria-checked")).toBe("false");
    click("Buoy");
    expect(last()).toEqual({ do: "extensionAct", title: "run", url: "buoy" });
    click("Site Control Center");
    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", cancelable: true }));
    flushSync();
    expect(last()).toEqual({ do: "siteControls", on: false });
  });
  const drags = (type: string, on: Element, at: MouseEventInit = {}) => { on.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, ...at })); flushSync(); };
  const rowOf = (title: string) => [...document.querySelectorAll<HTMLElement>("nav .row")].find((r) => r.textContent!.includes(title))!;
  const panes = () => [...document.querySelectorAll<HTMLElement>("[data-pane]")];
  it("a tab resting on another's middle makes a split, whose panes have their bars", () => {
    vi.useFakeTimers();
    try {
      const color = rowOf("OKLCH"), cra = rowOf("Yor —");
      cra.getBoundingClientRect = () => new DOMRect(0, 0, 300, 40);
      drags("dragstart", color);
      expect(sent.at(-1)).toEqual({ do: "notice", at: [[0, 0, 0, 0]] }); // over the page as well
      drags("dragover", cra, { clientX: 200, clientY: 20 });
      vi.advanceTimersByTime(199);
      flushSync();
      expect(document.querySelector(".combine")).toBeNull();
      vi.advanceTimersByTime(1);
      flushSync();
      // [CombineDropPreview] The one it is let go on keeps its name; a slot is where the other lands.
      expect(document.querySelector(".combine")!.textContent).toBe("Yor — A calmer way to browse");
      expect(document.querySelector(".combine .landing")).not.toBeNull();
      drags("drop", document.querySelector(".combine")!);
    } finally { vi.useRealTimers(); }
    expect(sent).toContainEqual(expect.objectContaining({ do: "combine", on: false }));
    expect(panes()).toHaveLength(2);
    expect(panes()[1]!.getAttribute("aria-current")).toBe("true");
    expect(document.querySelectorAll(".row.split .cell")).toHaveLength(2);
    // An unfocused pane shows ← → its address and ✕, and the rest under the pointer.
    const bar = panes()[0]!.querySelector("header")!, buttons = () => [...bar.querySelectorAll(".group button")].map((b) => b.getAttribute("aria-label"));
    expect(buttons()).toEqual(["Go Back", "Go Forward", "Close this Split Pane"]);
    bar.dispatchEvent(new MouseEvent("pointerenter"));
    flushSync();
    expect(buttons()).toEqual(["Go Back", "Go Forward", "Reload", "Site Control Center", "Split View Options", "Close this Split Pane"]);
    expect(bar.textContent).toContain("yorbrowser.com");
    // The pages show through the interface, one hole for each.
    expect(document.querySelector<HTMLElement>(".grounds .grounds")!.style.clipPath.split("Z")).toHaveLength(4);
    click("Close this Split Pane");
    expect(sent).toContainEqual(expect.objectContaining({ do: "paneAct", title: "close" }));
    expect(panes()).toHaveLength(0);
  });
  it("Add Split View has an empty pane; a split's menu takes its tabs apart", () => {
    menuOn("[aria-current=page]");
    choose("Add Split View");
    expect(panes().map((p) => p.classList.contains("empty"))).toEqual([false, true]);
    press("Escape", 27, {}, field());
    menuOn(".row.split");
    expect(document.querySelector("[role=menu]")!.textContent).toMatch(/Separate All Tabs.*Convert to Vertical Split View.*Tab Options.*Archive Item/);
    choose("Separate All Tabs");
    expect(panes()).toHaveLength(0);
  });
  it("drags a divider from where it was pressed, evens it with two clicks, and a pane by its bar", () => {
    menuOn("[aria-current=page]");
    choose("Add Split View");
    HTMLElement.prototype.setPointerCapture = () => {};
    const divider = document.querySelector<HTMLElement>(".divider")!, pointer = (type: string, on: Element, x: number, y = 0) => { on.dispatchEvent(new PointerEvent(type, { bubbles: true, button: 0, clientX: x, clientY: y })); flushSync(); };
    pointer("pointerdown", divider, 100);
    pointer("pointermove", divider, 130);
    expect(sent.at(-1)).toEqual({ do: "divider", title: "drag", n: 0, x: 30 });
    pointer("pointerup", divider, 130);
    expect(sent.at(-1)).toEqual({ do: "divider", title: "end" });
    divider.dispatchEvent(new MouseEvent("dblclick", { bubbles: true }));
    expect(sent.at(-1)).toEqual({ do: "divider", title: "even", n: 0 });
    const bar = panes()[0]!.querySelector("header")!;
    pointer("pointerdown", bar, 10, 10);
    expect(sent).toContainEqual(expect.objectContaining({ do: "paneAct", title: "focus" }));
    pointer("pointermove", bar, 11, 10);
    expect(document.querySelector(".card")).toBeNull();
    pointer("pointermove", bar, 700, 40);
    const card = document.querySelector(".card")!;
    expect(card.textContent).toBe(panes()[0]!.getAttribute("aria-label"));
    const id = panes()[0]!.dataset.pane!;
    const moves = () => sent.filter((c) => c.do === "paneMove");
    expect(moves().slice(-2)).toEqual([{ do: "paneMove", id, title: "lift", x: 10, y: 10 }, { do: "paneMove", id, title: "drag", x: 700, y: 40 }]);
    pointer("pointerup", bar, 700, 40);
    expect(moves().at(-1)).toEqual({ do: "paneMove", id, title: "drop" });
    pointer("pointermove", bar, 720, 40);
    expect([moves().at(-1), document.querySelector(".card")]).toEqual([{ do: "paneMove", id, title: "drop" }, null]);
    // Esc puts it back, and the rest of that drag does nothing.
    pointer("pointerdown", bar, 10, 10);
    pointer("pointermove", bar, 700, 40);
    press("Escape", 27);
    expect(moves().at(-1)).toEqual({ do: "paneMove", id, title: "cancel" });
    pointer("pointermove", bar, 710, 40);
    pointer("pointerup", bar, 710, 40);
    expect([moves().at(-1), document.querySelector(".card")]).toEqual([{ do: "paneMove", id, title: "cancel" }, null]);
  });
  it("tells the shell where a tab is over the page, and that it left", () => {
    const main = document.querySelector("main")!;
    drags("dragstart", rowOf("OKLCH"));
    const enter = new MouseEvent("dragenter", { bubbles: true, cancelable: true });
    main.dispatchEvent(enter);
    expect(enter.defaultPrevented).toBe(true); // or a drop before the pointer moves again is refused
    drags("dragover", main, { clientX: 500, clientY: 90 });
    expect(sent.at(-1)).toMatchObject({ do: "paneDrag", x: 500, y: 90 });
    drags("dragleave", main);
    expect(sent.at(-1)).toEqual({ do: "paneDrag", id: expect.any(String) });
    drags("dragover", main, { clientX: 500, clientY: 91 });
    drags("drop", main);
    expect(sent).toContainEqual({ do: "paneDrop", id: expect.any(String) });
  });
  it("closes a folder", () => {
    document.querySelector<HTMLElement>(".folder .open")!.click();
    flushSync();
    expect(sent.at(-1)).toMatchObject({ do: "toggleFolder" });
  });
  it("hides the sidebar, and runs the window's buttons", () => {
    click("Minimize window");
    expect(sent.at(-1)).toEqual({ do: "minimizeWindow" });
    press("s", 83, { ctrlKey: true });
    expect(document.querySelector("main")!.classList).toContain("alone");
  });
  it("lays the page out once as the sidebar comes or goes, not at each step", async () => {
    const still = window.matchMedia;
    window.matchMedia = (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as unknown as typeof window.matchMedia;
    const main = document.querySelector<HTMLElement>("main")!;
    const settled = () => vi.waitFor(() => expect(main.style.width).toBe(""), 2000);
    await settled();
    press("s", 83, { ctrlKey: true });
    expect(main.style.width).toBe(`${innerWidth - 20}px`);
    await settled();
    press("s", 83, { ctrlKey: true });
    expect(main.style.width).toBe(`${innerWidth - 20}px`);
    await settled();
    window.matchMedia = still;
  });
});

describe("keys", () => {
  const key = (init: KeyboardEventInit, inField = false) => shellKey(new KeyboardEvent("keydown", init), inField);
  it("go to the shell with their modifiers", () => {
    expect(key({ key: "T", keyCode: 84, ctrlKey: true, shiftKey: true })).toEqual({ code: 84, modifiers: 5 });
    expect(key({ key: "F12", keyCode: 123 })).toEqual({ code: 123, modifiers: 0 });
  });
  it("but for typing and a field's own", () => {
    expect(key({ key: "a", keyCode: 65 })).toBeUndefined();
    expect(key({ key: "c", keyCode: 67, ctrlKey: true }, true)).toBeUndefined();
    expect(key({ key: "Control", keyCode: 17, ctrlKey: true })).toBeUndefined();
  });
  it("Ctrl+C copies words picked in the interface, whatever has the keys", () => {
    const copy = { key: "c", keyCode: 67, ctrlKey: true };
    expect(shellKey(new KeyboardEvent("keydown", copy), false, true, true)).toBeUndefined();
    expect(shellKey(new KeyboardEvent("keydown", { ...copy, key: "C", shiftKey: true }), false, true, true)).toEqual({ code: 67, modifiers: 5 });
    expect(key(copy)).toEqual({ code: 67, modifiers: 1 });
  });
  it("Ctrl+Alt is a shortcut where Windows calls it AltGr, and the right Alt types", () => {
    const e = new KeyboardEvent("keydown", { key: "ń", keyCode: 78, modifierAltGraph: true });
    expect(shellKey(e, true, false)).toEqual({ code: 78, modifiers: 3 });
    expect(shellKey(e, true, true)).toBeUndefined();
    expect(rightAlt(new KeyboardEvent("keydown", { code: "AltRight" }), false)).toBe(true);
    expect(rightAlt(new KeyboardEvent("keydown", { code: "KeyN" }), true)).toBe(true);
    expect(rightAlt(new KeyboardEvent("keyup", { code: "AltRight" }), true)).toBe(false);
  });
});

describe("the sidebar coming out", () => {
  it("swings about 4 px past its place, as Arc's", () => {
    const spring = [1134, 54, 9.1], at = Array.from({ length: 351 }, (_, i) => springAt(spring, i / 1000));
    expect(at[0]).toBeCloseTo(0);
    expect(Math.max(...at) * 270 - 270).toBeCloseTo(4.15, 1);
    expect(at.findIndex((x) => x >= 1)).toBeGreaterThan(100);
    expect(at.findIndex((x) => x >= 1)).toBeLessThan(130);
    expect(at[350]! * 270).toBeCloseTo(270, 0);
  });
});

describe("the Library", () => {
  // LibraryWidthTests' and LibraryRailTile's own numbers.
  it("has the Mac's widths", () => {
    expect([libraryWidth("downloads", 3, 1400), libraryWidth("downloads", 3, 850), libraryWidth("downloads", 3, 640)]).toEqual([417, 341, 320]);
    expect(cardsWidth(2)).toBe(113 + 27 + 2 * 240 + 24 + 33 + 30 + 37.5);
    expect(libraryWidth("spaces", 9, 1400)).toBe(1344);
    expect([pageWidth(1400, 417, 328, 10), pageWidth(1400, 417, undefined, 10), pageWidth(1400, 320, 380, 10)]).toEqual([1062, 1380, 1070]);
    expect([cardSlot(-40, 3), cardSlot(251, 3), cardSlot(253, 3), cardSlot(4000, 3)]).toEqual([0, 0, 1, 2]);
  });
  it("centres its rail, and drops the names in a short window", () => {
    // LibraryRailIconsTests' own.
    expect(column(6, 760)).toMatchObject({ top: 85, slot: 100, tile: 80, labels: true, label: 49.5 });
    expect(column(6, 560)).toMatchObject({ top: 57, slot: 76, tile: 74, labels: true });
    expect(column(6, 507).labels).toBe(true);
    expect(column(6, 506)).toMatchObject({ top: 57, slot: 67, tile: 65, labels: false });
    expect(column(6, 100).tile).toBe(32);
  });
  it("moves the button's glyph as Arc's", () => {
    const { rest, hovered } = rail.glyph, motion = new GlyphMotion();
    expect(motion.frame(0)).toMatchObject({ pose: rest, dot: true, lift: 0 });
    motion.head(hovered, 1);
    const way = (t: number) => (motion.frame(1 + t).pose[1]! - rest[1]!) / (hovered[1]! - rest[1]!);
    expect(way(0.1)).toBeCloseTo(0.42, 1);
    expect(way(0.3)).toBeCloseTo(0.93, 2);
    expect([0.1, 0.2, 0.35].map((t) => motion.frame(1 + t).dot)).toEqual([true, false, true]);
    const before = motion.frame(1.2).pose[0]!;
    motion.head(rest, 1.2);
    expect(motion.frame(1.2).pose[0]).toBeCloseTo(before);
    expect(motion.frame(1.21).pieces).toBe(0.5);
    expect(motion.settled(2.2)).toBe(true);
    expect(motion.frame(2.2).pose).toEqual(rest);
  });
  it("has each rail icon's every frame", () => {
    for (const icon of Object.values(rail.icons)) for (const part of icon.parts) expect(part.at).toHaveLength(icon.end);
  });
});

describe("a Peek's motion is CraCore's", () => {
  const box = ([x, y, w, h]: number[]): Box => ({ x: x!, y: y!, w: w!, h: h! });
  const card = box(samples.card), link = box(samples.link), area = box(samples.area);
  const near = (got: number[], want: number[]) => got.forEach((v, i) => expect(Math.abs(v - want[i]!)).toBeLessThan(0.02));
  const list = (m: Moment) => [m.x, m.y, m.w, m.h, m.opacity, m.buttons];
  it("places the card and its buttons", () => {
    expect(cardIn(area)).toEqual(card);
    expect(buttonsBeside(card)).toEqual(samples.buttons.map(box));
  });
  it("opens out of the link, and closes into it or the whole area", () => {
    for (const [t, ...at] of samples.opening) near(list(opening(link, card, t! * 1000)), at);
    for (const [t, ...at] of samples.closing) near(list(closing(card, link, false, t! * 1000)), at);
    for (const [t, ...at] of samples.toArea) near(list(closing(card, area, true, t! * 1000)), at);
    for (const [t, scale] of samples.pop) near([popAt(t! * 1000)], [scale!]);
  });
  it("fades where it is with Reduce Motion on, out of no link and into none", () => {
    for (const [t, ...at] of samples.stillOpening) near(list(still(card, t! * 1000, false)), at);
    for (const [t, ...at] of samples.stillClosing) near(list(still(card, t! * 1000, true)), at);
  });
  it("follows two fingers to the right, goes home, and closes from where they left it", () => {
    for (const [tug, x, y, w, h, bx, by] of samples.swiped) { const m = pulled(card, tug!), b = buttonsBeside(card)[0]!; near([m.x, m.y, m.w, m.h, b.x + m.aside!.x, b.y + m.aside!.y], [x!, y!, w!, h!, bx!, by!]); }
    for (const [t, ...at] of samples.swipedClosing) near(list(swipedAway(pulled(card, 9.6), link, t! * 1000)), at);
    for (const [t, tug] of samples.settling) near([settling(36, t! * 1000)], [tug!]);
    const right = new Tug(), down = new Tug(), left = new Tug();
    expect([right.move(4, 0), right.move(96, 5), right.move(-200, 0)]).toEqual([undefined, 6, -6]);
    expect([down.move(3, 20), down.move(300, 0), left.move(-10, 0), left.move(300, 0)]).toEqual([undefined, undefined, undefined, undefined]);
  });
  it("stands the page 9 px in on every side, on a spring", () => {
    const s = stands(1, 900, 600);
    near([900 * s.x, 600 * s.y], [882, 582]);
    expect(standing(0, true)).toBe(0);
    expect(standing(450, true)).toBeCloseTo(1, 2);
    expect(standing(450, false)).toBeCloseTo(1, 2);
    expect(springEase(look.press)).toMatch(/^\d+ms linear\(0, .+, 1\)$/);
  });
});

describe("a page's bar", () => {
  const items = (...kinds: BarItem["kind"][]): BarItem[] => kinds.map((kind, i) => ({ kind, id: `${i}`, enabled: true, onHover: false }));
  const left = items("back", "forward", "reload"), right = items("extension", "extension", "sites", "options", "close");
  it("centres the address with its copy glyph", () => {
    // Windows' buttons take the bar's end: the address stays in the bar's middle, under the loading bar, until it meets the page's buttons.
    const middle = (text: number, taken: number) => { const l = layBar(left, right, text, 1900 - taken, false, taken); return l.x + ((l.copy ? 20 : 0) + l.width) / 2; };
    expect([middle(130, 0), middle(130, 170)]).toEqual([950, 950]);
    const long = layBar(left, right, 1300, 1730, false, 170);
    expect(long.x + long.width).toBeLessThanOrEqual(1730 - 14);
    const at = layBar(left, right, 100, 900, true);
    expect(at).toMatchObject({ copy: true, width: 134, x: (900 - 20 - 134) / 2 });
    expect(at.right).toHaveLength(5);
  });
  it("gives up the pins, then Reload, then the site controls as it narrows", () => {
    const kinds = (width: number) => { const l = layBar(left, right, 100, width, true); return [...l.left, ...l.right].map((i) => i.kind).join(" "); };
    expect(kinds(460)).toBe("back forward reload extension sites options close");
    expect(kinds(380)).toBe("back forward sites options close");
    expect(kinds(300)).toBe("back forward options close");
  });
  it("never puts the address over the buttons", () => {
    for (let width = 230; width < 900; width += 7) {
      const l = layBar(left, right, 260, width, true);
      expect(l.x).toBeGreaterThanOrEqual(2.5 + l.left.length * 37 + 6 + 14);
      expect(l.width).toBeGreaterThanOrEqual(0);
    }
  });
});

describe("the sidebar's player", () => {
  const cards = demoPlayer({ id: "a", title: "A" }, { id: "b", title: "B" }, { id: "c", title: "C" }, { id: "d", title: "D" }).cards;
  it("rests three deep, the newest in front, in the room the Mac gives it", () => {
    expect([0, 1, 2, 3, 9].map((n) => restHeight(n))).toEqual([0, 41, 48, 55, 55]);
    expect(places(cards, false, undefined, 600)).toEqual([
      { x: 18, y: 14, height: 33, alpha: 0 }, { x: 18, y: 14, height: 33, alpha: 0.6 }, { x: 13, y: 7, height: 33, alpha: 0.8 }, { x: 8, y: 0, height: 33, alpha: 1 }]);
  });
  it("open, they go up one over the other, taller by a drawer, and one with no room is out of sight", () => {
    expect(places(cards, true, "d", 200)).toEqual([
      { x: 8, y: 244.5, height: 65.5, alpha: 0 }, { x: 8, y: 174, height: 65.5, alpha: 0 }, { x: 8, y: 103.5, height: 65.5, alpha: 1 }, { x: 8, y: 0, height: 98.5, alpha: 1 }]);
  });
});

describe("the player with artwork", () => {
  it("fits its width and tells the time as CraCore does", () => {
    for (const s of islandSamples.layouts) {
      const f = openLayout(s.width, s.row);
      expect({ width: s.width, row: s.row, height: f.height, cover: f.cover, text: f.text, scrubber: f.scrubber, button: f.button, pitch: f.pitch, centre: f.centre, stacked: f.stacked, under: f.under, back: f.back, volume: f.volume, call: callCentres(f), rest: restCall(s.width) }).toEqual(s);
    }
    for (const s of islandSamples.times) expect(progress({ position: s.position, duration: s.duration, rate: 1, playing: false, at: 0 }, 50)).toEqual({ elapsed: s.elapsed, remaining: s.remaining, fraction: s.fraction });
    expect(progress({ position: 5, duration: 60, rate: 2, playing: true, at: 100 }, 110)).toMatchObject({ elapsed: "0:25", remaining: "-0:35" });
    expect([progress(undefined, 0), progress({ position: 5, rate: 1, playing: true, at: 0 }, 9)?.live]).toEqual([undefined, true]);
  });
  it("rests 30 high, and opens as tall as each needs", () => {
    const cards = demoPlayer({ id: "a", title: "A" }, { id: "b", title: "B" }).cards;
    cards[1]!.island = { name: "B", leading: { action: "skipBack", symbol: "gobackward.15" }, trailing: { action: "skipAhead", symbol: "goforward.15" }, clock: { position: 0, duration: 9, rate: 1, playing: true, at: 0 } };
    expect([0, 1, 2, 3, 9].map((n) => restHeight(n, true))).toEqual([0, 38, 44, 50, 50]);
    expect(islandPlaces(cards, false, undefined, 600, 240)).toEqual([{ x: 13, y: 6, height: 30, alpha: 0.8 }, { x: 8, y: 0, height: 30, alpha: 1 }]);
    expect(islandPlaces(cards, true, "b", 600, 240)).toEqual([{ x: 8, y: 183, height: 110, alpha: 1 }, { x: 8, y: 0, height: 177, alpha: 1 }]);
  });
});

describe("Windows' own buttons, and one address", () => {
  let app: Record<string, unknown>;
  let sent: Command[];
  let native: (told: WindowTold) => void;
  let alter: (more: Partial<ShellState>) => void;
  let shown: () => ShellState;
  let demoSend: (c: Command) => void;
  function open(look: Parameters<typeof demoHost>[0]) {
    window.matchMedia = (query: string) => ({ matches: query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
    window.ResizeObserver = Sizes as unknown as typeof ResizeObserver;
    HTMLCanvasElement.prototype.getContext = () => null;
    sent = [];
    const demo = demoHost(look);
    let more: Partial<ShellState> = {}, last: ShellState;
    shown = () => last;
    demoSend = (c) => { demo.send(c); flushSync(); };
    const host: Host = { listen: (told) => { alter = (to) => { more = to; told({ ...last, ...more }); flushSync(); }; demo.listen((s) => { last = s; told({ ...s, ...more }); }); }, send: (c) => { sent.push(c); demo.send(c); }, window: (told) => { native = told; } };
    app = mount(App, { target: document.body, props: { host } });
    flushSync();
  }
  afterEach(() => unmount(app));
  const has = (selector: string) => document.querySelectorAll(selector).length;
  const labels = (selector: string) => [...document.querySelectorAll(selector)].map((e) => e.getAttribute("aria-label"));

  it("Linux keeps the Mac's circles, and has no strip", () => {
    open({});
    expect([has("header .lights"), has("[data-caption]"), has(".strip")]).toEqual([1, 0, 0]);
    expect(document.querySelector<HTMLElement>(".window")!.style.getPropertyValue("--pageTop")).toBe("10px");
    expect(sent).toContainEqual({ do: "windowButtons", at: [] });
  });
  it("Windows has minimise, maximise and close, in a strip that drags, and no circle", () => {
    open({ caption: true });
    expect([has(".lights"), has(".strip[data-drag]")]).toEqual([0, 1]);
    expect(labels("[data-caption]")).toEqual(["Minimize", "Maximize", "Close"]);
    expect(document.querySelector<HTMLElement>(".window")!.style.getPropertyValue("--pageTop")).toBe("32px");
    expect(document.querySelector<HTMLElement>(".strip")!.style.left).toBe("328px");
    expect(sent.find((c) => c.do === "windowButtons")).toMatchObject({ at: [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0]] });
    document.querySelectorAll<HTMLElement>("[data-caption]").forEach((b) => b.click());
    expect(sent.slice(-3).map((c) => c.do)).toEqual(["minimizeWindow", "zoomWindow", "closeWindow"]);
  });
  it("they show what the engine says: held, restored, and dimmed behind another window", () => {
    open({ caption: true });
    native({ active: true, maximized: true, hovered: "maximize", pressed: "maximize" }); flushSync();
    expect(labels("[data-caption]")[1]).toBe("Restore");
    expect(document.querySelector(".hovered.pressed")!.getAttribute("data-caption")).toBe("maximize");
    expect(has(".caption.away")).toBe(0);
    native({ active: false, maximized: false, hovered: "", pressed: "" }); flushSync();
    expect([has(".caption.away"), has(".hovered"), has(".pressed")]).toEqual([1, 0, 0]);
  });
  it("a narrow sidebar has room for its toggle without the circles", () => {
    open({});
    alter({ sidebarWidth: 200 });
    expect(has("aside [aria-label='Hide Sidebar']")).toBe(0);
    alter({ sidebarWidth: 200, caption: true });
    expect(has("aside [aria-label='Hide Sidebar']")).toBe(1);
  });
  const player = () => document.querySelector<HTMLElement>(".player")!;
  const hover = (on: boolean) => { player().dispatchEvent(new Event(on ? "pointerenter" : "pointerleave")); flushSync(); };
  const tap = (selector: string) => { document.querySelector<HTMLElement>(selector)!.click(); flushSync(); };

  it("what other tabs play is at the bottom of the list, opens under the pointer and has the Mac's buttons", () => {
    open({});
    expect(has(".player")).toBe(0);
    alter({ player: demoPlayer({ id: "old", title: "Old" }, { id: "new", title: "New", video: true, volume: 0.4 }) });
    expect(document.querySelector<HTMLElement>(".spaces")!.style.marginBottom).toBe("48px");
    expect([...document.querySelectorAll<HTMLElement>(".player article")].map((a) => [a.style.bottom, a.style.left])).toEqual([["7px", "13px"], ["0px", "8px"]]);
    expect(has(".player.open")).toBe(0);
    hover(true);
    expect([has(".player.open"), player().style.height]).toEqual([1, "136px"]);
    const last = ".player article:last-child ";
    expect([...document.querySelectorAll(`${last}button`)].map((b) => b.getAttribute("title"))).toEqual([null, "Open Picture in Picture", "Close Mini Player", "Back to Tab", null, "Pause", "Next Track", "Adjust Tab Volume"]);
    expect(document.querySelector<HTMLButtonElement>(`${last}.previous`)!.disabled).toBe(true);
    expect(has(`${last}[data-name="speaker.wave.1.fill"]`)).toBe(1);
    expect(has(".player article:first-child .pip")).toBe(0);
    for (const [button, title] of [["pip", "pictureInPicture"], ["play", "toggle"], ["next", "nexttrack"], ["shut", "dismiss"]]) { tap(`${last}.${button}`); expect(sent.at(-1)).toEqual({ do: "player", id: "new", title }); }
    for (const button of ["icon", "title"]) { tap(`${last}.${button}`); expect(sent.at(-1)).toEqual({ do: "selectTab", id: "new" }); }
  });
  it("its volume has a drawer, moved by the pointer and the keys, shut with the stack", () => {
    open({});
    alter({ player: demoPlayer({ id: "new", title: "New", volume: 0.5 }) });
    hover(true);
    tap(".player .loud");
    const slider = document.querySelector<HTMLElement>(".player [role=slider]")!;
    expect([slider.getAttribute("aria-label"), slider.getAttribute("aria-valuetext"), document.querySelector<HTMLElement>(".player article")!.style.height]).toEqual(["Volume", "50%", "98.5px"]);
    slider.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true })); flushSync();
    expect(sent.at(-1)).toEqual({ do: "player", id: "new", title: "volume", x: 0.55 });
    slider.getBoundingClientRect = () => ({ x: 100, width: 220 }) as DOMRect;
    const point = (type: string, x: number) => { slider.dispatchEvent(new MouseEvent(type, { clientX: x, bubbles: true })); flushSync(); };
    point("pointerdown", 160);
    expect(sent.at(-1)).toEqual({ do: "player", id: "new", title: "volume", x: 0.25 });
    point("pointermove", 0);
    expect([slider.getAttribute("aria-valuetext"), has("[data-name='speaker.fill']")]).toEqual(["0%", 1]);
    point("pointerup", 0);
    hover(false);
    expect([has(".player.open"), has(".player [role=slider]")]).toEqual([0, 0]);
  });
  it("with artwork, it is a slim bar that opens on the time and the skips", () => {
    open({});
    const card = demoPlayer({ id: "new", title: "Tab", video: true });
    const island = { name: "Aria", artist: "Someone", artwork: "data:image/png;base64,AA==", leading: { action: "skipBack", symbol: "gobackward.15", help: "Back 15 Seconds" }, trailing: { action: "nexttrack", symbol: "forward.end.fill" }, clock: { position: 30, duration: 120, rate: 1, playing: false, at: 0 } };
    alter({ player: { ...card, island: true, cards: [{ ...card.cards[0]!, island }] } });
    expect(document.querySelector<HTMLElement>(".spaces")!.style.marginBottom).toBe("38px");
    expect([document.querySelector(".island .line")!.textContent, document.querySelector<HTMLElement>(".island article")!.style.height, has(".island .rest .art")]).toEqual(["Aria  Someone", "30px", 1]);
    tap(".island .end");
    expect(sent.at(-1)).toEqual({ do: "player", id: "new", title: "toggle" });
    hover(true);
    expect([document.querySelector(".island .name")!.textContent, document.querySelector(".island .artist")!.textContent, document.querySelector(".times")!.textContent]).toEqual(["Aria", "Someone", "0:30-1:30"]);
    expect(document.querySelector<HTMLButtonElement>(".island .full .next")!.disabled).toBe(true);
    for (const [button, title] of [["previous", "skipBack"], ["play", "toggle"], ["pip", "pictureInPicture"], ["shut", "dismiss"]]) {
      tap(`.island .full .${button}`);
      expect(sent.at(-1)).toEqual({ do: "player", id: "new", title });
      if (title === "dismiss") break;
    }
    const bar = document.querySelector<HTMLElement>(".island .scrubber")!;
    bar.getBoundingClientRect = () => ({ x: 100, width: 200 }) as DOMRect;
    const point = (type: string, x: number) => { bar.dispatchEvent(new MouseEvent(type, { clientX: x, bubbles: true })); flushSync(); };
    const before = sent.length;
    point("pointerdown", 150);
    point("pointermove", 200);
    expect([sent.length, bar.getAttribute("aria-valuenow")]).toEqual([before, "0.5"]);
    point("pointerup", 200);
    expect(sent.at(-1)).toEqual({ do: "player", id: "new", title: "seek", x: 60 });
    for (const words of ["name", "artist", "cover"]) { tap(`.island .full .${words}`); expect(sent.at(-1)).toEqual({ do: "selectTab", id: "new" }); }
    // A live one has no bar, and one that says nothing of its length no row.
    alter({ player: { ...card, island: true, cards: [{ ...card.cards[0]!, island: { ...island, clock: { position: 3, rate: 1, playing: true, at: 0 } } }] } });
    expect([has(".island .scrubber"), document.querySelector(".times")!.textContent]).toEqual([0, "Live"]);
    alter({ player: { ...card, island: true, cards: [{ ...card.cards[0]!, island: { ...island, clock: undefined } }] } });
    expect(has(".island .times")).toBe(0);
  });
  it("a tab a call shares is ringed, and another offers to take over", () => {
    open({});
    const row = (title: string, more: object) => ({ id: title, title, url: "https://a.test/", children: [], ...more });
    const now = shown();
    alter({ spaces: now.spaces.map((s) => (s.id === now.focusedSpace ? { ...s, today: [row("Call", { shared: true, instead: true }), row("Notes", { instead: true })] } : s)) as never });
    expect([has(".row.shared"), labels(".instead")]).toEqual([1, ["Share this tab instead"]]);
    tap(".instead");
    expect(sent.at(-1)).toEqual({ do: "shareInstead", id: "Notes" });
  });
  it("a call's card has its microphone and camera alone, one of them dimmed", () => {
    open({});
    alter({ player: demoPlayer({ id: "call", title: "Call", video: true, call: [{ action: "togglemicrophone", symbol: "mic.slash", help: "Toggle Microphone" }, { action: "togglecamera", symbol: "video.fill" }] }) });
    hover(true);
    expect([has(".player .play"), has(".player .pip"), has("[data-name='mic.slash']")]).toEqual([0, 0, 1]);
    expect(document.querySelector<HTMLButtonElement>(".player .camera")!.disabled).toBe(true);
    tap(".player .microphone");
    expect(sent.at(-1)).toEqual({ do: "player", id: "call", title: "togglemicrophone" });
  });
  it("the switcher's cards touch, 182 wide, in a panel 15 in", () => {
    open({});
    alter({ switcher: { cards: [{ id: "a", title: "A" }, { id: "b", title: "B" }], selected: 1, dark: true, highlight: "rgb(255 255 255 / 0.1)" } });
    expect([has("[aria-label='Recent tabs'] [role=option]"), has("[role=option].selected")]).toEqual([2, 1]);
    // TabSwitcherMetrics. No style sheet here: its own text.
    for (const rule of [".panel { overflow: clip; display: flex; padding: 16px 15px;", "flex: 0 1 182px; min-width: 0; width: 182px; height: 158px;", "left: 12px; right: 12px; top: 12px; height: 105px;"]) expect(switcherText).toContain(rule);
  });
  it("the cards after a closed one slide into its place, their highlight stays (#2473)", () => {
    open({});
    const moved: [string, Keyframe[], KeyframeAnimationOptions][] = [], real = Element.prototype.animate, box = Element.prototype.getBoundingClientRect, still = window.matchMedia;
    window.matchMedia = (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as unknown as typeof window.matchMedia;
    Element.prototype.animate = function (frames, how) { moved.push([this.closest("[role=option]")!.textContent!.trim() + " " + this.className.split(" ")[0], frames as Keyframe[], how as KeyframeAnimationOptions]); return {} as Animation; };
    Element.prototype.getBoundingClientRect = function () { return { width: 182, height: 158, x: 0, y: 0, left: 0, top: 0, right: 182, bottom: 158 } as DOMRect; };
    try {
      const look = (slide: object | undefined, ...ids: string[]) => alter({ switcher: { cards: ids.map((id) => ({ id, title: id })), selected: 0, dark: true, highlight: "red", slide } as never });
      look(undefined, "a", "b", "c");
      moved.length = 0;
      look({ n: 1, places: [0, 1], ms: 220, curve: [0.22, 1, 0.36, 1] }, "a", "c");
      expect(moved.map(([what]) => what)).toEqual(["c page", "c name"]);
      expect(moved[0]!.slice(1)).toEqual([[{ transform: "translateX(182px)" }, { transform: "none" }], { duration: 220, easing: "cubic-bezier(0.22,1,0.36,1)", composite: "add" }]);
      look({ n: 1, places: [0, 1], ms: 220, curve: [0.22, 1, 0.36, 1] }, "a", "c");
      expect(moved).toHaveLength(2);
    } finally { Element.prototype.animate = real; Element.prototype.getBoundingClientRect = box; window.matchMedia = still; }
    // Cut off at the panel's edge.
    expect(switcherText).toContain("overflow: clip;");
  });
  it("a card moved under a resting pointer by Ctrl+W isn't picked until it moves (#2473)", () => {
    open({});
    const look = (...ids: string[]) => alter({ switcher: { cards: ids.map((id) => ({ id, title: id })), selected: 0, dark: true, highlight: "red" } });
    const move = (x: number) => { document.querySelectorAll("[role=option]")[1]!.dispatchEvent(new MouseEvent("pointermove", { bubbles: true, screenX: x, screenY: 5 })); flushSync(); return sent.at(-1); };
    look("a", "b", "c");
    move(5);
    expect(move(6)).toEqual({ do: "switcherHover", n: 1 });
    look("b", "c");
    sent.length = 0;
    expect(move(6)).toBeUndefined();
    expect(move(7)).toEqual({ do: "switcherHover", n: 1 });
  });
  it("the Library's names fade as the window gets too short for them, and the icons ease to the middle", () => {
    open({});
    const moved: [Keyframe[], KeyframeAnimationOptions][] = [], real = Element.prototype.animate;
    Element.prototype.animate = function (frames, how) { moved.push([frames as Keyframe[], how as KeyframeAnimationOptions]); return { cancel() {}, onfinish: null, finished: Promise.resolve() } as unknown as Animation; };
    try {
      let tall = 760;
      Object.defineProperty(HTMLElement.prototype, "clientHeight", { configurable: true, get: () => tall });
      demoSend({ do: "library", title: "open" });
      const names = () => [...document.querySelectorAll(".rail .tile b")].map((b) => b.classList.contains("gone"));
      expect(new Set(names())).toEqual(new Set([false]));
      window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
      moved.length = 0;
      tall = 300; Sizes.tell(document.querySelector("aside[aria-label=Library]")!); flushSync();
      expect(new Set(names())).toEqual(new Set([true]));
      expect(moved).toHaveLength(names().length);
      const by = (rail.tile.gap + rail.tile.line) / 2;
      expect(moved[0]).toEqual([[{ translate: `0 ${-by}px` }, { translate: "0 0" }], { duration: 100, easing: "ease-in-out", composite: "add" }]);
      tall = 760; Sizes.tell(document.querySelector("aside[aria-label=Library]")!); flushSync();
      expect(moved.at(-1)).toEqual([[{ translate: `0 ${by}px` }, { translate: "0 0" }], { duration: 140, easing: "ease-in-out", composite: "add" }]);
    } finally { Element.prototype.animate = real; delete (HTMLElement.prototype as { clientHeight?: number }).clientHeight; }
  });
  it("a tab on a call has a red dot where its icon starts, the icon 14 px on", () => {
    open({});
    const now = shown().spaces[0]!, [first, ...rest] = now.today;
    expect(has(".recording")).toBe(0);
    alter({ spaces: [{ ...now, today: [{ ...first!, recording: true }, ...rest] }, ...shown().spaces.slice(1)] });
    const dot = document.querySelector<HTMLElement>(".recording")!;
    expect([has(".recording"), under(dot, (t) => !!t.text)?.tip.text]).toEqual([1, "This tab is using your camera or microphone"]);
    expect(dot.parentElement!.querySelector<HTMLElement>(".open")!.style.paddingLeft).toMatch(/ \+ 14px\)$/);
    expect(css("TabRow.svelte", ".recording")).toContain("left: var(--rowLeading)");
  });
  it("under the downloads the cards stay folded", () => {
    open({});
    alter({ player: demoPlayer({ id: "new", title: "New" }), downloads: { rows: [{ id: "f", name: "f", line: "", picture: "badge", progress: 0.5 }] as never } });
    hover(true);
    expect(has(".player.open")).toBe(0);
    alter({ player: demoPlayer({ id: "new", title: "New" }), downloads: {} });
    expect(has(".player.open")).toBe(1);
  });
  it("the sites kept active have a sheet: added from the open ones or typed, with or without subdomains", () => {
    open({});
    const last = () => sent.filter((c) => c.do === "keepActive").at(-1);
    const change = (selector: string, value: string) => { const e = document.querySelector<HTMLInputElement>(selector)!; e.value = value; e.dispatchEvent(new Event("change", { bubbles: true })); flushSync(); };
    demoSend({ do: "openSettings", title: "environment" });
    tap("[aria-label='Always keep these sites active: Sites…']");
    expect(document.querySelector(".empty")!.textContent).toContain("never put to sleep or frozen");
    change("[aria-label='Add Site']", "=mail.example");
    expect(last()).toEqual({ do: "keepActive", title: "add", url: "mail.example" });
    change("[aria-label='Scope']", "off");
    expect(last()).toEqual({ do: "keepActive", title: "subdomains", id: "K0", on: false });
    change("[aria-label='Add Site']", "type");
    expect(last()).toEqual({ do: "keepActive", title: "add", url: "" });
    change(".site:last-child [aria-label='Address']", "new.example");
    expect(last()).toEqual({ do: "keepActive", title: "host", id: "K1", url: "new.example" });
    tap("[aria-label='Remove mail.example']");
    expect(last()).toEqual({ do: "keepActive", title: "remove", id: "K0" });
    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true })); flushSync();
    expect([last(), has(".site"), has("[aria-label='Settings']")]).toEqual([{ do: "keepActive", title: "close" }, 0, 1]);
  });
  it("the hidden sidebar over the page has no empty row on top: the page's bar has its buttons", () => {
    const floating = { placed: false, edge: 0, spring: [1134, 54, 9.1], margin: 5, corner: 12 } as ShellState["floating"];
    open({ toolbar: true, caption: true });
    expect([has("aside header.headless"), has("aside header .toggle")]).toEqual([0, 1]);
    alter({ caption: true, sidebar: false, floating });
    expect([has("aside header.headless"), has("aside header .toggle")]).toEqual([1, 0]);
    // Its favorites are over that bar, which moves the window: they are not part of what does.
    expect(has("aside.floating > .column .favorites")).toBeGreaterThan(0);
    const spares = (sent.filter((c) => c.do === "drag").at(-1) as { but: number[][] }).but.length;
    expect(spares).toBe(document.querySelectorAll("[data-control]").length + 1);
    // Without that bar the row has them.
    alter({ caption: true, sidebar: false, floating, addressInBar: false, navigationInBar: false });
    expect([has("aside header.headless"), has("aside header .toggle")]).toEqual([0, 1]);
    // Held out over a window with no tab, it has no row either: no page's bar shows the sidebar again, so its foot does.
    const foot = () => has("aside footer [aria-label='Show Sidebar']");
    expect(foot()).toBe(0);
    alter({ caption: true, sidebar: false, floating });
    expect(foot()).toBe(0);
    alter({ caption: true, sidebar: false, floating: { ...floating!, placed: true } });
    expect([has("aside header.headless"), has("aside header .toggle"), foot()]).toEqual([1, 0, 1]);
    tap("aside footer [aria-label='Show Sidebar']");
    expect(sent).toContainEqual({ do: "perform", title: "toggleSidebar" });
  });
  it("with no tab the pinned extensions are at the window's top, before Windows' buttons", () => {
    const pin = (id: string) => ({ id, name: id, icon: "AA==", pinned: true, ringed: false, menu: [] });
    open({ toolbar: true, caption: true });
    expect(has(".loose")).toBe(0);
    alter({ caption: true, panes: undefined, loosePins: [pin("one"), pin("two")] });
    expect(labels(".loose button")).toEqual(["one", "two"]);
    expect(document.querySelector<HTMLElement>(".loose")!.style.right).toContain("--captionWidth");
    // Its popup opens under the last one.
    expect(document.querySelector("[data-bar-sites]")!.getAttribute("aria-label")).toBe("two");
    tap(".loose [aria-label='one']");
    expect(sent).toContainEqual({ do: "extensionAct", url: "one", title: "run" });
    alter({ panes: undefined, loosePins: [pin("one")] });
    expect(document.querySelector<HTMLElement>(".window")!.style.getPropertyValue("--pageTop")).toBe("32px");
  });
  it("the sidebar hidden with the address in it, its buttons stay at the window's top", () => {
    open({ caption: true });
    expect(has(".nav.top")).toBe(0);
    alter({ caption: true, sidebar: false, back: true, forward: undefined });
    expect([...document.querySelectorAll<HTMLButtonElement>(".nav.top button")].map((b) => [b.ariaLabel, b.disabled])).toEqual([["Show Sidebar", false], ["Back", false], ["Forward", true], ["Reload", false]]);
    tap(".nav.top [aria-label='Back']");
    expect(sent.at(-1)).toEqual({ do: "perform", title: "goBack" });
    tap(".nav.top [aria-label='Show Sidebar']");
    expect(sent.at(-1)).toEqual({ do: "perform", title: "toggleSidebar" });
  });
  it("a page's bar at the window's top has those buttons itself", () => {
    open({ toolbar: true, caption: true });
    alter({ caption: true, sidebar: false });
    expect(has(".nav.top")).toBe(0);
  });
  it("a page's bar moves the window beside its buttons and address, but in a split, where it moves its pane", () => {
    open({ toolbar: true });
    expect(has("main [data-drag]")).toBe(0);
    alter({ caption: true });
    expect(has("main [data-drag] [role=toolbar]")).toBe(1);
    expect([...document.querySelectorAll("main [data-drag] button")].every((b) => b.closest("[data-control]"))).toBe(true);
    const [a, b] = shown().spaces[0]!.today;
    sent.length = 0;
    alter({});
    demoSend({ do: "combine", id: b!.id, url: a!.id, on: false });
    alter({ caption: true });
    expect([has("main [role=toolbar]"), has("main [data-drag] [role=toolbar]")]).toEqual([2, 0]);
  });
  it("the strip moves the window with Settings open, not with a menu or the command bar", () => {
    open({ caption: true });
    const last = () => sent.filter((c) => c.do === "drag").at(-1);
    expect(last()).toMatchObject({ over: true });
    demoSend({ do: "openSettings", title: "general" });
    expect(last()).toMatchObject({ over: true, at: [[0, 0, 0, 0]] });
    demoSend({ do: "closeSettings" });
    demoSend({ do: "perform", title: "newTab" });
    expect(last()).toMatchObject({ over: false });
    // The home page's own search is in the page: a window with no tab opens with it.
    demoSend({ do: "barClose" });
    demoSend({ do: "openSettings", title: "general" });
    demoSend({ do: "setSetting", title: "newTabOpens", url: "homePage" });
    demoSend({ do: "closeSettings" });
    demoSend({ do: "perform", title: "newTab" });
    expect(shown().home?.searching).toBe(true);
    expect(last()).toMatchObject({ over: true });
    // And the sidebar's own row does too: nothing is over it.
    expect((last() as { at: unknown[] }).at).toHaveLength(document.querySelectorAll("[data-drag]").length);
    expect(has("aside header[data-drag]")).toBe(1);
    unmount(app);
    open({});
    expect(last()).toMatchObject({ over: false });
  });
  it("the find bar keeps what is typed while the shell still answers the letter before, and takes other words", () => {
    open({});
    const page = shown().spaces[0]!.selectedTab!, find = (query: string, n = 1) => alter({ page: { find: { page, query, focus: n } } });
    find("");
    const field = document.querySelector<HTMLInputElement>("[role=search] input")!;
    const type = (text: string) => { field.value = text; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync(); };
    type("c");
    type("cr");
    find("c");
    expect(field.value).toBe("cr");
    type("cra");
    find("cra");
    expect(field.value).toBe("cra");
    find("the page's own words", 2);
    expect(field.value).toBe("the page's own words");
  });
  it("the strip has the whole width without the sidebar", () => {
    open({ caption: true });
    alter({ sidebar: false });
    expect(document.querySelector<HTMLElement>(".strip")!.style.left).toBe("0px");
  });
  it("the page's address and arrows are in the sidebar, or in the bar above the page, never both", () => {
    open({});
    expect([has("aside .address"), has("aside .nav"), has("main [role=toolbar]")]).toEqual([1, 1, 0]);
    unmount(app);
    open({ toolbar: true });
    expect([has("aside .address"), has("aside .nav"), has("main [role=toolbar]")]).toEqual([0, 0, 1]);
    expect(has("aside [aria-label='Hide Sidebar']")).toBe(1);
  });
  it("Windows' buttons end the page's bar, in its ink, after the app's menu", () => {
    open({ toolbar: true, caption: true, darkPages: true });
    const look = document.querySelector<HTMLElement>(".window")!.style, bar = () => document.querySelector("main [role=toolbar]")!;
    expect([look.getPropertyValue("--pageTop"), document.querySelector<HTMLElement>(".strip")!.style.height]).toEqual(["10px", "10px"]);
    expect([has("aside header"), has("aside .address"), has("aside .nav"), has(".address")]).toEqual([1, 0, 0, 1]);
    expect(labels("main [role=toolbar] .group button")).toEqual(["Go Back", "Go Forward", "Reload", "Site Control Center", "Add Split View"]);
    expect([...bar().querySelectorAll("button")].every((b) => b.closest("[data-control]"))).toBe(true);
    expect(bar().querySelector<HTMLElement>(".right")!.style.right).toBe("174px");
    const buttons = document.querySelector<HTMLElement>(".caption.bar.inked")!;
    expect(buttons.style.getPropertyValue("--on")).toBe("rgb(255 255 255 / 0.85)");
    demoSend({ do: "perform", title: "toggleSidebar" });
    expect(labels("main [role=toolbar] .group button")[0]).toBe("Show Sidebar");
  });
  it("the page's bar lists Back's history and has the pop-ups held back too, before Windows' buttons", () => {
    open({ toolbar: true, caption: true });
    const page = shown().spaces.find((s) => s.id === shown().focusedSpace)!.selectedTab!;
    alter({ page: { popups: [{ page, title: "Pop-up Blocked", heading: "1 Pop-up Blocked on This Page", rows: [{ n: 1, title: "pop.test/1", url: "https://pop.test/1" }] }] } });
    const back = document.querySelector<HTMLButtonElement>("main [role=toolbar] [aria-label='Go Back']")!;
    back.disabled = false;
    back.dispatchEvent(new MouseEvent("contextmenu", { cancelable: true }));
    expect(sent.at(-1)).toMatchObject({ do: "page", title: "history", on: false });
    document.querySelector<HTMLElement>("main [role=toolbar] [aria-label='Pop-up Blocked']")!.click(); flushSync();
    [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].find((e) => e.textContent!.includes("pop.test/1"))!.click(); flushSync();
    expect(sent).toContainEqual({ do: "page", title: "popup", id: page, n: 1 });
  });
  it("in a split they end the bar in the window's top right corner alone", () => {
    open({ caption: true });
    const [a, b] = shown().spaces[0]!.today;
    demoSend({ do: "combine", id: b!.id, url: a!.id, on: false });
    expect([...document.querySelectorAll<HTMLElement>("main [role=toolbar] .right")].map((e) => e.style.right)).toEqual(["", "174px"]);
    expect([has("main .room"), has("aside .address"), has("[aria-label='Yor menu']")]).toEqual([1, 1, 1]);
    const now = shown().panes!;
    alter({ panes: { ...now, panes: now.panes.map((p) => ({ ...p, frame: { ...p.frame, width: 216 } })) } });
    expect([has("main .room"), document.querySelector<HTMLElement>(".strip")!.style.height, has("[aria-label='Yor menu']")]).toEqual([0, "32px", 1]);
  });
  it.each([[{}], [{ caption: true }], [{ caption: true, toolbar: true }]])("one Cra menu has the app's own commands and their keys: %j", (look) => {
    open(look);
    expect(labels("[aria-label='Yor menu']")).toHaveLength(1);
    const choose = (title: string) => {
      document.querySelector<HTMLElement>("[aria-label='Yor menu']")!.click(); flushSync();
      [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].find((e) => e.textContent!.startsWith(title))!.click(); flushSync();
    };
    document.querySelector<HTMLElement>("[aria-label='Yor menu']")!.click(); flushSync();
    expect([...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent)).toEqual(["New TabCtrl+T", "New WindowCtrl+N", "New Incognito WindowCtrl+Shift+N", "LibraryCtrl+Shift+L", "Extensions", "Settings…Ctrl+,", "File", "View", "Help", "Quit YorCtrl+Q"]);
    expect(has("[role=menu] hr")).toBe(3);
    document.querySelector<HTMLElement>("[role=menu]")!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true })); flushSync();
    choose("Quit Yor");
    expect(sent).toContainEqual({ do: "quit" });
    choose("Settings…");
    expect(has("[role=dialog][aria-label=Settings]") || sent.some((c) => c.do === "perform" && c.title === "settings")).toBeTruthy();
  });
  it("the theme editor stays clear of the window's buttons", () => {
    open({ toolbar: true, caption: true });
    demoSend({ do: "openTheme", id: "studio" });
    expect(document.querySelector<HTMLElement>("[aria-label='Edit Theme Color']")!.style.top).toBe("48px");
  });
  it("a split keeps the address in the sidebar", () => {
    open({});
    alter({ navigationInBar: true });
    expect([has("aside .address"), has("aside .nav")]).toEqual([1, 0]);
  });
  it("with the bar above the page the site controls and a page's request hang from its button", () => {
    open({ toolbar: true });
    const button = document.querySelector<HTMLElement>("[data-bar-sites]")!;
    button.getBoundingClientRect = () => new DOMRect(900, 13, 32, 26);
    window.innerWidth = 1280; window.dispatchEvent(new Event("resize"));
    alter({ permission: { n: 1, question: "q?", message: "m", symbol: "camera" } });
    expect(sent).toContainEqual({ do: "sites", at: [[900, 13, 32, 26]] });
    const popover = document.querySelector<HTMLElement>("[role=dialog]")!;
    expect([popover.className.includes("popover"), popover.style.left, popover.style.top]).toEqual([true, "798px", "48px"]);
  });
});
