import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { clipType, cursor, extent, home, look, magnification, menuOf, pickerPlace, pinched, textWidth, visibleText, webAddress, zoomLevel } from "../src/easels";
import type { Command, EaselItem, EaselState, LibraryState, Place, ShellState } from "../src/host";
import { inSpace, row, theWindow } from "./window";

const box = (x: number, y: number, width: number, height: number) => ({ x, y, width, height });
const thing = (id: string, kind: EaselItem["kind"], more: Partial<EaselItem> = {}): EaselItem => ({ id, kind, frame: box(100, 200, 80, 60), colour: "rgb(1 2 3)", ...more });
const tones = { canvas: "rgb(255 255 255 / 0.5)", peek: "#fff", ink: "#111", bar: "#222", glyph: "#333", picked: "#444", hover: "#555", line: "#666", pill: "#777", pillText: "#888", pillStep: "#999" };
const easel = (page: string, board: Partial<EaselState["board"]> = {}, more: Partial<EaselState> = {}): EaselState => ({
  page, folder: "/data/Easels/E", ...more,
  board: { id: "E", title: "Trip", titleSize: 34, items: [thing("r", "rectangle")], tool: "pointer", picked: [], resizes: false, titlePicked: false, guides: [], look: tones, ...board },
});

describe("an easel's canvas is CraCore's", () => {
  it("is as large as what is on it and in view", () => {
    for (const e of look.extents) expect(extent(home(e.width), e.items, e.visible, (e as { keeping?: typeof e.visible }).keeping)).toEqual(e.gives);
  });
  it("zooms by the same steps, and keeps the sheet in the middle of a pinch", () => {
    for (const [level, m] of look.zooms) expect(magnification(level!)).toBeCloseTo(m!, 10);
    expect(zoomLevel(magnification(1.5))).toBeCloseTo(1.5, 10);
    for (const p of look.pinches) expect(pinched(p.to, p.from, p.home, p.pointer)).toBeCloseTo(p.gives, 9);
  });
  it("keeps the colours of what is picked in the canvas, off the capture's tools (#2710)", () => {
    expect(new Set(look.pickers.map((p) => p.side))).toEqual(new Set(["above", "below", "inside"]));
    for (const p of look.pickers as { target: Place; bounds?: Place; fills: boolean; avoiding?: Place; gives: Place; side: string; arrow: number }[]) {
      expect(pickerPlace(p.target, p.bounds, p.fills, p.avoiding), JSON.stringify(p.target)).toEqual({ frame: p.gives, side: p.side, arrow: p.arrow });
    }
  });
  it("wraps a text at its widest", () => {
    const text = thing("t", "text", { size: 20 });
    expect([textWidth(text, 20), textWidth(text, 400.4), textWidth(text, 2000), textWidth({ ...text, fixed: true }, 2000)]).toEqual([look.textMin, 409, look.textMax, 80]);
    expect(visibleText("a\n\nb\n \n\t")).toBe("a\n\nb");
  });
  it("has a hand over what moves and arrows where it is resized", () => {
    const items = [thing("r", "rectangle"), thing("p", "image", { frame: box(400, 200, 100, 100) })], at = (x: number, y: number, picked: string[] = ["r"]) => cursor({ x, y }, items, "pointer", picked, picked.length === 1);
    expect([at(100, 200), at(180, 200), at(100, 260), at(180, 260), at(140, 200), at(100, 230), at(140, 230), at(10, 10)]).toEqual(["nwse-resize", "nesw-resize", "nesw-resize", "nwse-resize", "ns-resize", "ew-resize", "grab", "default"]);
    // A picture keeps its proportions: corners alone.
    expect([at(450, 200, ["p"]), at(400, 200, ["p"]), at(100, 200, [])]).toEqual(["grab", "nwse-resize", "grab"]);
    expect([cursor({ x: 140, y: 230 }, items, "text", [], false), cursor({ x: 140, y: 230 }, items, "arrow", [], false)]).toEqual(["text", "crosshair"]);
  });
  it("makes a card of an address alone", () => {
    expect([webAddress(" https://a.example/x "), webAddress("two words https://a.example"), webAddress("javascript:alert(1)")]).toEqual(["https://a.example/x", undefined, undefined]);
    const chose = vi.fn();
    const items = menuOf([[{ action: "front", title: "Bring to Front", off: true }], [{ action: "", title: "Color Palette", under: [{ action: "palette:chill", title: "Chill", on: true }] }]], chose);
    expect(items.map((i) => (i === "line" ? i : i.title))).toEqual(["Bring to Front", "line", "Color Palette"]);
    (items[2] as { under: { pick: () => void }[] }).under[0]!.pick();
    expect(chose).toHaveBeenCalledWith("palette:chill");
  });
});

describe("an easel", () => {
  const w = theWindow();
  /** The first space on a tab that is one. */
  const on = (board: Partial<EaselState["board"]> = {}, more: Partial<EaselState> = {}, shell: Partial<ShellState> = {}) => {
    const tell = w.retell((s) => ({ ...inSpace(s, { selectedTab: "e", today: [row("e", "Trip", { url: undefined, easel: true })] }), easels: [easel("e", board, more)], ...shell }));
    Object.assign(canvas(), { setPointerCapture() {} });
    w.sent.length = 0;
    return tell;
  };
  const canvas = () => document.querySelector<HTMLElement>("[data-easel] .box")!;
  const acts = () => w.sent.filter((c): c is Extract<Command, { do: "easel" }> => c.do === "easel").map((c) => { const { view: _, ...rest } = c.easel; return rest; });
  const press = (type: string, x: number, y: number, more: MouseEventInit = {}) => w.fire(canvas(), type, { clientX: x, clientY: y, button: 0, ...more }, { pointerId: 1 });
  const clip = (type: string, data: Record<string, string>, files: File[] = []) => {
    const event = new Event(type, { bubbles: true, cancelable: true });
    Object.defineProperty(event, "clipboardData", { value: { getData: (k: string) => data[k] ?? "", setData: (k: string, v: string) => { data[k] = v; }, files } });
    canvas().dispatchEvent(event);
    flushSync();
    return data;
  };

  it("is drawn in the page's place, by the interface", () => {
    on({ items: [thing("r", "rectangle"), thing("a", "arrow", { points: [100, 200, 180, 260, 170, 250, 175, 245] }), thing("t", "text", { text: "Hello", size: 20, style: "serif" }), thing("p", "image", { file: "a b.png", alt: "A hill" }),
      thing("l", "link", { url: "https://a.example", title: "A page", file: "l.img", video: true }), thing("c", "capture", { url: "https://b.example", title: "B", file: "c.png", live: true })] }, { shots: { c: 3 } });
    const at = (id: string) => document.querySelector<HTMLElement>(`main [data-item="${id}"]`)!;
    expect(at("r").style.cssText).toContain("left: 100px; top: 200px; width: 80px; height: 60px");
    expect(at("a").querySelector("path")!.getAttribute("d")).toBe("M0 0L80 60M70 50L80 60L75 45");
    expect(at("t").textContent!.trim()).toBe("Hello");
    expect(at("p").querySelector("img")!.getAttribute("src")).toBe(`cra-media:file?t=0&path=${encodeURIComponent("/data/Easels/E/a b.png")}`);
    expect(at("p").querySelector("img")!.alt).toBe("A hill");
    expect(at("l").querySelector("b")!.textContent).toBe("A page");
    expect(at("l").querySelector(".play")).toBeTruthy();
    // A live page's own picture.
    expect(at("c").querySelector("img")!.getAttribute("src")).toBe("./easel/c.jpg?n=3");
    // The interface has its place: no hole for a page.
    expect(document.querySelector<HTMLElement>(".grounds .grounds")!.style.clipPath).toBe("");
    expect(w.row("Trip").querySelector("svg[aria-label=Easel]")).toBeTruthy();
  });

  it("tells which live cards are out of view", () => {
    const sizes = { clientWidth: 800, clientHeight: 600 }, was = Object.keys(sizes).map((k) => [k, Object.getOwnPropertyDescriptor(Element.prototype, k)!] as const);
    for (const [k, v] of Object.entries(sizes)) Object.defineProperty(Element.prototype, k, { configurable: true, get: () => v });
    try {
      const card = (id: string, y: number, live: boolean) => ({ ...thing(id, "capture", { url: "https://b.example", title: id, file: "c.png", live }), frame: { x: 100, y, width: 200, height: 100 } });
      on({ items: [card("near", 100, true), card("far", 3000, true), card("still", 3000, false)] });
      const told = () => acts().filter((a) => a.act === "unseen").map((a) => a.text);
      const to = (y: number) => { canvas().scrollTop = y; canvas().dispatchEvent(new Event("scroll")); flushSync(); };
      to(10); expect(told()).toEqual([]);   // said when it was drawn
      to(2500); to(2600); expect(told()).toEqual(["near"]);
      to(1000); expect(told()).toEqual(["near", "near far"]);
    } finally { for (const [k, d] of was) Object.defineProperty(Element.prototype, k, d); }
  });

  it("tells what the hand does", () => {
    on();
    press("pointerdown", 40, 50);
    press("pointermove", 60, 70, { ctrlKey: true });
    press("pointermove", 65, 75, { shiftKey: true });
    press("pointerup", 65, 75);
    expect(acts()).toEqual([{ act: "press", x: 40, y: 50, clicks: 1, extend: false, edge: 0, scale: 1 }, { act: "drag", x: 60, y: 70, free: true, keep: false }, { act: "drag", x: 65, y: 75, free: false, keep: true }, { act: "release", x: 65, y: 75 }]);
    w.sent.length = 0;
    press("pointerdown", 65, 75); press("pointerup", 65, 75);
    press("pointerdown", 66, 75, { shiftKey: true }); press("pointercancel", 66, 75);
    expect(acts().map((a) => [a.act, a.clicks, a.extend])).toEqual([["press", 1, false], ["release", undefined, undefined], ["press", 2, true], ["cancel", undefined, undefined]]);
    // The right button is the menu's.
    w.sent.length = 0;
    press("pointerdown", 5, 5, { button: 2 });
    press("contextmenu", 5, 6);
    expect(acts()).toEqual([{ act: "menu", x: 5, y: 6, at: [5, 6] }]);
  });

  it("draws a stroke by itself, and tells it whole", () => {
    on({ tool: "freehand" });
    press("pointerdown", 10, 10); press("pointermove", 20, 15); press("pointermove", 30, 10);
    expect(document.querySelector(".mark polyline")!.getAttribute("points")).toBe("10 10 20 15 30 10");
    press("pointerup", 30, 10);
    expect(document.querySelector(".mark")).toBeNull();
    expect(acts().map((a) => a.act)).toEqual(["press", "stroke", "release"]);
    expect(acts()[1]!.points).toEqual([10, 10, 20, 15, 30, 10]);
  });

  it("shows the space handle near its left edge", () => {
    const tell = on();
    press("pointermove", 100, 90);
    press("pointermove", 20, 90);
    press("pointermove", 100, 90);
    expect(acts()).toEqual([{ act: "hover", x: 20, y: 90, edge: 0, scale: 1 }, { act: "leave" }]);
    tell({ ...w.now, easels: [easel("e", { space: { y: 90, line: true, moves: ["r"] } })] });
    expect(document.querySelectorAll(".sheet > .line, .sheet > .space, .sheet > .pick")).toHaveLength(3);
  });

  it("has its keys, and leaves the others to the shell", () => {
    const tell = on({ picked: ["r"] });
    const key = (k: string, more: KeyboardEventInit = {}) => w.key(k, k.toUpperCase().charCodeAt(0), more, canvas());
    for (const [k, more] of [["t", {}], ["Delete", {}], ["Escape", {}], ["z", { ctrlKey: true }], ["Z", { ctrlKey: true, shiftKey: true }], ["y", { ctrlKey: true }], ["a", { ctrlKey: true }]] as const) expect(key(k, more).defaultPrevented).toBe(true);
    expect(acts()).toEqual([{ act: "key", text: "t" }, { act: "key", text: "Delete" }, { act: "key", text: "Escape" }, { act: "undo" }, { act: "redo" }, { act: "redo" }, { act: "all" }]);
    // The browser copies: neither it nor the shell may be kept from it.
    w.sent.length = 0;
    expect(key("c", { ctrlKey: true }).defaultPrevented).toBe(false);
    expect(w.sent).toEqual([]);
    key("t", { ctrlKey: true });
    expect(w.sent).toEqual([{ do: "key", code: 84, modifiers: 1 }]);
    tell({ ...w.now, easels: [easel("e")] });
    w.sent.length = 0;
    expect(key("Escape").defaultPrevented || key("q").defaultPrevented).toBe(false);
    expect(acts()).toEqual([]);
  });

  it("copies by a token, and pastes an address or a picture", async () => {
    on({ picked: ["l"], items: [thing("l", "link", { url: "https://a.example/", title: "A" })] });
    canvas().focus();
    const data = clip("copy", {});
    expect(data["text/plain"]).toBe("https://a.example/");
    expect(acts()).toEqual([{ act: "copy", text: data[clipType] }]);
    w.sent.length = 0;
    clip("cut", {}); clip("paste", data); clip("paste", { "text/plain": "https://b.example/" }); clip("paste", { "text/plain": "words" });
    expect(acts().map((a) => a.act)).toEqual(["cut", "paste", "link"]);
    expect(acts()[1]!.text).toBe(data[clipType]);
    w.sent.length = 0;
    clip("paste", {}, [new File([new Uint8Array([1, 2, 3])], "a.png", { type: "image/png" })]);
    await vi.waitFor(() => expect(acts()).toEqual([{ act: "picture", text: "AQID" }]));
  });

  it("takes a tab of the sidebar as a card", () => {
    w.retell((s) => ({ ...inSpace(s, { selectedTab: "e", today: [row("e", "Trip", { url: undefined, easel: true }), row("n", "News")] }), easels: [easel("e")] }));
    const carried = { setData() {}, setDragImage() {}, types: ["text/plain"], getData: () => "", files: [] };
    w.fire(w.row("News"), "dragstart", {}, { dataTransfer: carried });
    w.sent.length = 0;
    expect(w.fire(canvas(), "dragover", {}, { dataTransfer: carried }).defaultPrevented).toBe(true);
    w.fire(canvas(), "drop", { clientX: 30, clientY: 40 }, { dataTransfer: carried });
    expect(acts()).toEqual([{ act: "link", text: "https://n.example/", x: 30, y: 40 }]);
    expect(w.last("paneDrag") ?? w.last("paneDrop")).toBeUndefined();
  });

  it("has the title and the texts typed in place", () => {
    const text = thing("t", "text", { text: "Hel", size: 20, frame: box(10, 10, 240, 29) });
    const tell = on({ items: [text] });
    const title = canvas().querySelector<HTMLInputElement>("input")!;
    expect([title.value, title.placeholder]).toEqual(["Trip", "Untitled Easel"]);
    title.focus(); title.value = "Trips"; title.dispatchEvent(new Event("input", { bubbles: true }));
    w.key("Enter", 13, {}, title);
    expect(acts()).toEqual([{ act: "focus" }, { act: "title", text: "Trips" }, { act: "finish" }]);
    tell({ ...w.now, easels: [easel("e", { items: [text], picked: ["t"], resizes: true, typing: "t" })] });
    const field = canvas().querySelector("textarea")!;
    expect(document.activeElement).toBe(field);
    expect(document.querySelector('[data-item="t"]')!.textContent!.trim()).toBe("");
    w.sent.length = 0;
    field.value = "Hello"; field.dispatchEvent(new Event("input", { bubbles: true }));
    w.key("z", 90, { ctrlKey: true }, field);
    w.key("Escape", 27, {}, field);
    expect(acts()).toEqual([{ act: "type", item: "t", text: "Hello", longest: 0, height: 0 }, { act: "finish", item: "t" }]);
    // The Aa pill beside it.
    w.sent.length = 0;
    const pill = document.querySelector<HTMLElement>(".pill")!;
    expect([pill.style.left, pill.style.top]).toEqual(["-40px", "-15.5px"]);
    pill.querySelectorAll("button").forEach((b) => b.click());
    expect(acts()).toEqual([{ act: "size", n: 4 }, { act: "style" }, { act: "size", n: -4 }]);
  });

  it("has Arc's tools and colours", () => {
    on({ tool: "ellipse", picked: ["r"], resizes: true, picker: { box: box(100, 200, 80, 60), rows: [[{ shade: "black", colour: "#000", name: "Black", on: true }], [{ shade: "red", colour: "#f00", name: "Red" }]] } });
    const tools = [...document.querySelectorAll<HTMLElement>("[role=toolbar][aria-label='Easel tools'] button")];
    expect(tools.map((b) => b.getAttribute("aria-label"))).toEqual(["Select", "Image", "Text", "Ellipse", "Rectangle", "Arrow", "Draw", "Duplicate"]);
    expect(tools.filter((b) => b.getAttribute("aria-pressed") === "true").map((b) => b.getAttribute("aria-label"))).toEqual(["Ellipse"]);
    expect(tools[4]!.querySelector("kbd")!.textContent).toBe("R");
    tools[4]!.click(); tools[7]!.click();
    expect(document.querySelectorAll(".corner")).toHaveLength(4);
    const picker = document.querySelector<HTMLElement>(".picker")!;
    expect([picker.style.left, picker.style.top]).toEqual(["50px", "118px"]);
    expect(picker.querySelectorAll("[aria-pressed=true] svg")).toHaveLength(1);
    picker.querySelector<HTMLElement>("[aria-label=Red]")!.click();
    expect(acts()).toEqual([{ act: "tool", text: "rectangle" }, { act: "duplicate" }, { act: "shade", text: "red" }]);
  });

  it("a shape can be an outline, from the picker over it on a capture (#2154)", () => {
    on({ items: [thing("r", "rectangle", { outlined: true }), thing("o", "ellipse")], picked: ["r"], picker: { box: box(100, 200, 80, 60), rows: [], fills: true, outlined: true } });
    expect([...document.querySelectorAll("[data-item] svg")].map((s) => s.classList.contains("open"))).toEqual([true, false]);
    const picker = document.querySelector<HTMLElement>(".picker")!;
    expect([picker.style.width, picker.style.left]).toEqual(["224px", "28px"]);
    expect([...picker.querySelectorAll("button")].map((b) => [b.ariaLabel, b.getAttribute("aria-pressed")])).toEqual([["Filled", "false"], ["Outline", "true"]]);
    picker.querySelector<HTMLElement>("[aria-label=Filled]")!.click();
    expect(acts()).toEqual([{ act: "outline", free: false }]);
  });

  it("the colours go under a shape at the top, with their arrow to it (#2710)", () => {
    const sizes = { clientWidth: 800, clientHeight: 600 }, was = Object.keys(sizes).map((k) => [k, Object.getOwnPropertyDescriptor(Element.prototype, k)!] as const);
    for (const [k, v] of Object.entries(sizes)) Object.defineProperty(Element.prototype, k, { configurable: true, get: () => v });
    try {
      on({ picked: ["r"], picker: { box: box(4, 10, 40, 30), rows: [] } });
      const picker = document.querySelector<HTMLElement>(".picker")!;
      expect(picker.className).toContain("below");
      expect([picker.style.left, picker.style.top, picker.style.getPropertyValue("--arrow")]).toEqual(["8px", "53px", "16px"]);
    } finally { for (const [k, d] of was) Object.defineProperty(Element.prototype, k, d); }
  });

  it("opens its menu where it was clicked", () => {
    const tell = on();
    document.execCommand = vi.fn(() => true);
    tell({ ...w.now, easels: [easel("e", { picked: ["r"], menu: { n: 1, x: 30, y: 40, groups: [[{ action: "delete", title: "Delete" }], [{ action: "copy", title: "Copy", key: "C" }]] } })] });
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Delete", "—", "Copy"]);
    w.choose("Copy");
    expect(document.execCommand).toHaveBeenCalledWith("copy");
    tell({ ...w.now, easels: [easel("e", { picked: ["r"], menu: { n: 2, x: 30, y: 40, groups: [[{ action: "delete", title: "Delete" }]] } })] });
    w.sent.length = 0;
    w.choose("Delete");
    expect(acts()).toEqual([{ act: "choose", text: "delete" }]);
  });

  it("is in the Library, two to a row, and opens in a Peek", () => {
    const tiles = [{ id: "E", title: "Trip", items: [thing("r", "rectangle")], box: box(100, 200, 80, 60) }, { id: "F", title: "Plan", items: [], picture: "p.png" }];
    const library: LibraryState = { page: "easels", pages: [{ id: "easels", title: "Easels" }], fromHidden: false, prompt: "Search Easels…", query: "", hasFilter: false, filterActive: false, days: [], more: false, canClear: false, easels: { folder: "/data/Easels", tiles } };
    const tell = w.retell((s) => ({ ...s, sidebar: true, library }));
    tell({ ...w.now });
    const all = [...document.querySelectorAll<HTMLElement>("aside .tile[title]")].filter((b) => ["Trip", "Plan"].includes(b.title));
    expect(all).toHaveLength(2);
    expect(all[1]!.querySelector("img")!.getAttribute("src")).toBe(`./media/thumb.png?size=440&t=0&path=${encodeURIComponent("/data/Easels/F/p.png")}`);
    expect(w.menu(all[0]!)).toEqual(["Share Easel…", "—", "Delete"]);
    w.sent.length = 0;
    w.choose("Share Easel…");
    all[0]!.click();
    expect(w.sent.filter((c) => c.do === "library")).toEqual([{ do: "library", title: "easelShare", id: "E" }, { do: "library", title: "easelOpen", id: "E" }]);
    // Drawn on its card, with no page of the engine's and no Add To Split.
    tell({ ...w.now, easels: [easel("k")], peek: { id: "k", url: "", title: "Trip", phase: "shown", easel: true, fill: "#000", ink: "#fff" } });
    expect(document.querySelector("[data-peek] [data-easel]")).toBeTruthy();
    expect(w.last("peekPlace")).toBeUndefined();
    // The engine puts the interface over the page under it.
    expect(w.last("overlay")).toEqual({ do: "overlay", on: true });
    expect([...document.querySelectorAll(".buttons button")].map((b) => b.getAttribute("aria-label"))).toEqual(["Close", "Expand"]);
    // As it leaves, the shell has let go of it.
    tell({ ...w.now, easels: undefined, peek: { ...w.now.peek!, phase: "leaving" } });
    expect(document.querySelector("[data-peek] [data-easel]")).toBeTruthy();
    tell({ ...w.now, peek: undefined });
    expect(w.last("overlay")).toEqual({ do: "overlay", on: false });
  });

  it("is made from the + menu, and shared from its row", () => {
    on();
    document.querySelector<HTMLElement>("button[aria-label=Create]")!.click();
    flushSync();
    expect([...document.querySelectorAll<HTMLButtonElement>(".create button")].slice(1, 4).map((b) => [b.querySelector(".name")!.textContent, b.disabled])).toEqual([["New Folder", false], ["New Easel", false], ["New Boost", true]]);
    w.choose("New Easel");
    expect(w.last("perform")).toEqual({ do: "perform", title: "newEasel" });
    expect(w.menu(w.row("Trip")).slice(0, 2)).toEqual(["Copy Link", "Share Easel…"]);
    w.choose("Share Easel…");
    expect(w.last("act")).toEqual({ do: "act", id: "e", title: "shareEasel" });
  });

  it("gives back the pictures a link asks for", async () => {
    const tell = on();
    HTMLImageElement.prototype.decode = () => Promise.reject(new Error("no picture here"));
    tell({ ...w.now, easelShrink: { n: 4, pictures: [{ file: "a.png", path: "/data/Easels/E/a.png", side: 1280 }, { file: "i.ico", path: "/data/Easels/E/i.ico", side: 64 }] } });
    // One that doesn't draw is left out of the link: the shell is told, and goes on.
    await vi.waitFor(() => expect(w.sent.filter((c) => c.do === "easel")).toEqual([{ do: "easel", easel: { act: "shrunk", n: 4, at: [1280], text: "a.png|" } }, { do: "easel", easel: { act: "shrunk", n: 4, at: [64], text: "i.ico|" } }]));
  });
});
