// Capture…, the whole page, Portrait and Share… on the stand-in shell.
import { flushSync } from "svelte";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { beside, box, framed, isDrag, lifted, menuHeight, pixels, previewed, sections, selection, slid } from "../src/capture";
import { band, card, along, linesOf, outlines, type Line } from "../src/captureEditor";
import { shutterWave } from "../src/shutter";
import type { CaptureState, PortraitState, ShellState } from "../src/host";
import samples from "./capture-samples.json";
import { theWindow } from "./window";

const list = (b: { x: number; y: number; w: number; h: number }) => [b.x, b.y, b.w, b.h];
const size = ([w = 0, h = 0]: number[]) => ({ w, h });

describe("the places are CraCore's", () => {
  it("the menu beside the lens", () => { for (const s of samples.beside) expect(list(beside(size(s.menu), box(s.lens), box(s.bounds)))).toEqual(s.at); });
  it("a lifted image and its menu", () => { for (const s of samples.lifted) { const l = lifted(size(s.image), size(s.menu), box(s.bounds)); expect([list(l.image), list(l.menu)]).toEqual([s.at, s.menuAt]); } });
  it("the picture's pixels", () => { for (const s of samples.pixels) expect(list(pixels(box(s.rect), size(s.page), size(s.image)))).toEqual(s.at); });
  it("Portrait's image and preview", () => {
    for (const s of samples.framed) {
      const l = framed(size(s.page), s.aspect);
      expect([[l.canvas.w, l.canvas.h], list(l.page), list(l.mark!), list(previewed(size(s.page)))]).toEqual([s.canvas, s.at, s.mark, s.preview]);
    }
    expect(framed({ w: 100, h: 50 }).mark).toBeUndefined();
  });
  it("the easels in the menu, as many as there is room for", () => {
    for (const m of samples.menus) {
      const rows = [[{ action: "library", title: "Save to Library" }, { action: "copy", title: "Copy" }, { action: "save", title: "Save..." }], [{ action: "edit", title: "Edit" }, { action: "retake", title: "Retake" }], [{ action: "newEasel", title: "New Easel" }, ...m.easels.map((title, i) => ({ action: `easel:${i}`, title }))]];
      expect(sections(rows, m.typed, m.room).map((g) => g.map((r) => r.title))).toEqual(m.shows);
    }
  });
  it("Edit's card, its spring and the band behind a text", () => {
    for (const s of samples.cards) expect(list(card(size(s.picture), size(s.page)))).toEqual(s.at);
    for (const [t, at] of samples.spring) expect(along(t!)).toBeCloseTo(at!, 6);
    for (const s of samples.bands) {
      const got = outlines(s.lines.map((l) => box(l) as Line)).flat(), want = s.outlines.flat();
      expect(got).toHaveLength(want.length);
      got.forEach((c, i) => c.forEach((v, j) => expect(v).toBeCloseTo(want[i]![j]!, 6)));
    }
    expect(band([{ x: 7, y: 0, w: 26, h: 20 }])).toBe("M0 8Q0 0 8 0L32 0Q40 0 40 8L40 12Q40 20 32 20L8 20Q0 20 0 12Z");
  });
  it("the shutter is two short clicks", () => {
    const wave = shutterWave(48000), loudest = (from: number, to: number) => Math.max(...wave.slice(from * 48000, to * 48000).map(Math.abs));
    expect(wave).toHaveLength(7680);
    expect(loudest(0, 0.01)).toBeGreaterThan(0.2);
    expect(loudest(0.055, 0.064)).toBeLessThan(0.01);
    expect(loudest(0.065, 0.075)).toBeGreaterThan(0.2);
    expect(loudest(0, 0.16)).toBeLessThanOrEqual(1);
    expect(Math.abs(wave.at(-1)!)).toBeLessThan(0.001);
  });
  it("a drag, the field's rows and the slider's ends", () => {
    expect([isDrag({ x: 0, y: 0 }, { x: 3, y: 0 }), isDrag({ x: 0, y: 0 }, { x: 4, y: 0 })]).toEqual([false, true]);
    expect(selection({ x: 50, y: 60 }, { x: -10, y: 500 }, { w: 200, h: 100 })).toEqual({ x: 0, y: 60, w: 50, h: 40 });
    const rows = [[{ action: "copy", title: "Copy" }], [{ action: "retake", title: "Retake" }]];
    expect(sections(rows, " TAK ")).toEqual([rows[1]]);
    expect(menuHeight(rows)).toBe(12 + 30 + 7.5 + 80 + 9 + 5.5);
    expect([slid(-5), slid(130), slid(900)]).toEqual([0, 0.5, 1]);
  });
});

describe("over the page", () => {
  const w = theWindow();
  const drawn: number[][] = [];
  beforeEach(() => {
    drawn.length = 0;
    Element.prototype.getBoundingClientRect = function () { return (this as Element).closest("main, .capture") ? new DOMRect(100, 50, 1000, 700) : new DOMRect(0, 0, 1280, 800); };
    HTMLImageElement.prototype.decode = () => Promise.resolve();
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement) { return this.isConnected ? null : { drawImage: (_: unknown, ...at: number[]) => drawn.push(at) }; } as never;
    HTMLCanvasElement.prototype.toDataURL = () => "data:image/png;base64,QUJD";
  });
  const mode = (s: ShellState, more: Partial<CaptureState> = {}): CaptureState => ({
    page: s.spaces.find((x) => x.id === s.focusedSpace)!.selectedTab!, n: 7, shot: 8, size: [2000, 1400], dark: true,
    rows: [[{ action: "copy", title: "Copy" }, { action: "save", title: "Save..." }], [{ action: "retake", title: "Retake" }]], ...more,
  });
  const open = async (more: Partial<CaptureState> = {}) => {
    const tell = w.retell((s) => ({ ...s, capture: mode(s, more) }));
    await vi.waitFor(() => { flushSync(); expect(document.querySelector(".capture img")).not.toBeNull(); });
    w.sent.length = 0;
    return tell;
  };
  const root = () => document.querySelector<HTMLElement>(".capture")!;
  const press = (type: string, x: number, y: number, more: MouseEventInit = {}) => w.fire(root(), type, { clientX: x, clientY: y, ...more }, { pointerId: 1 });
  const said = (title: string) => w.sent.filter((c) => c.do === "capture" && c.title === title);

  it("asks the shell what is under the pointer, in the page's pixels, and a click takes it", async () => {
    const tell = await open();
    press("pointermove", 150, 90, { altKey: true });
    expect(said("point")).toEqual([{ do: "capture", title: "point", n: 7, x: 100, y: 80, on: true }]);
    expect(root().querySelector(".bubble")!.textContent).toBe("Drag to capture a portion of this page");
    tell({ ...w.now, capture: mode(w.now, { element: [80, 60, 200, 100] }) });
    expect(root().querySelector(".bubble")!.textContent).toBe("Click or drag to capture a portion of this page");
    expect(root().querySelector<HTMLElement>(".ring")!.style.width).toBe("112px");
    press("pointerdown", 150, 90);
    press("pointerup", 151, 90);
    expect(drawn).toEqual([[80, 60, 200, 100, 0, 0, 200, 100]]);
    expect([...root().querySelectorAll(".actions button")].map((b) => b.textContent!.trim())).toEqual(["Copy", "Save...", "Retake"]);
    expect(document.activeElement).toBe(root().querySelector("input"));
  });

  it("a drag takes a rectangle, Copy and Save keep it up, and a press beside starts over", async () => {
    await open();
    press("pointerdown", 200, 150);
    press("pointermove", 400, 250);
    press("pointerup", 400, 250);
    expect(drawn).toEqual([[200, 200, 400, 200, 0, 0, 400, 200]]);
    const field = root().querySelector("input")!;
    w.key("c", 67, { ctrlKey: true }, field);
    expect(w.last("captureDrawn")).toEqual({ do: "captureDrawn", title: "copy", n: 7, text: "QUJD" });
    w.key("ArrowDown", 40, {}, field);
    w.key("ArrowDown", 40, {}, field);
    w.key("Enter", 13, {}, field);
    expect(w.last("captureDrawn")).toMatchObject({ title: "save" });
    field.value = "reta";
    field.dispatchEvent(new Event("input", { bubbles: true }));
    flushSync();
    expect(root().querySelectorAll(".actions button")).toHaveLength(1);
    w.key("Enter", 13, {}, field);
    expect(said("retake")).toHaveLength(1);
    press("pointerdown", 800, 600);
    expect(root().querySelector(".actions")).toBeNull();
    press("pointerup", 801, 600);
    expect(root().querySelector(".actions")).toBeNull();
    w.key("Escape", 27, {}, root());
    expect(said("close")).toHaveLength(1);
  });

  // Each letter 10 by 20, five to a line.
  const laid = () => {
    Range.prototype.getClientRects = function (this: Range) {
      const text = this.startContainer.textContent!, before = text.slice(0, this.startOffset).split("\n"), row = before.length - 1, column = before.at(-1)!.length;
      return [new DOMRect(column * 10, row * 20, 10, 20)] as unknown as DOMRectList;
    };
    HTMLElement.prototype.getBoundingClientRect = function () { return new DOMRect(0, 0, 100, 40); };
  };
  it("reads a text's lines as they are laid out", () => {
    const own = Object.getOwnPropertyDescriptor(HTMLElement.prototype, "getBoundingClientRect");
    laid();
    const p = document.createElement("p");
    Object.defineProperty(p, "offsetWidth", { value: 100 });
    p.textContent = "Look \n\nhere";
    expect(linesOf(p)).toEqual([{ x: 0, y: 0, w: 40, h: 20, text: "Look" }, { x: 0, y: 0, w: 0, h: 0, text: "" }, { x: 0, y: 40, w: 40, h: 20, text: "here" }]);
    if (own) Object.defineProperty(HTMLElement.prototype, "getBoundingClientRect", own); else delete (HTMLElement.prototype as Partial<HTMLElement>).getBoundingClientRect;
  });

  it("Edit draws on the capture, and what follows has the drawing", async () => {
    const shapes: string[] = [];
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement) {
      return new Proxy({}, { get: (_, name) => (...at: unknown[]) => { shapes.push(String(name)); if (name === "drawImage") drawn.push(at.slice(1) as number[]); return { fontBoundingBoxAscent: 1, fontBoundingBoxDescent: 1 }; }, set: () => true });
    } as never;
    vi.stubGlobal("OffscreenCanvas", class { getContext = HTMLCanvasElement.prototype.getContext; });
    vi.stubGlobal("Path2D", class { rect() {} ellipse() {} moveTo() {} lineTo() {} roundRect() {} });
    const rows = [[{ action: "copy", title: "Copy" }], [{ action: "edit", title: "Edit" }], [{ action: "newEasel", title: "New Easel" }, { action: "easel:e1", title: "Trip" }]];
    const tell = await open({ rows });
    press("pointerdown", 200, 150);
    press("pointermove", 400, 250);
    press("pointerup", 400, 250);
    expect(said("taken")).toHaveLength(1);
    const choose = (title: string) => { [...root().querySelectorAll<HTMLElement>(".actions button")].find((b) => b.textContent!.trim() === title)!.click(); flushSync(); };
    choose("Trip");
    expect(said("easel:e1")).toEqual([{ do: "capture", title: "easel:e1", n: 7, text: "QUJD", x: 200, y: 200, width: 400, height: 200 }]);
    choose("Edit");
    expect(said("edit")).toHaveLength(1);
    const board = { id: "b1", title: "", titleSize: 34, items: [{ id: "i1", kind: "rectangle", frame: { x: 10, y: 10, width: 50, height: 40 }, colour: "#ff0000" }], tool: "pointer", picked: [], resizes: false, titlePicked: false, guides: [],
      look: { canvas: "", peek: "", ink: "", bar: "", glyph: "", picked: "", hover: "", line: "", pill: "", pillText: "", pillStep: "" }, capture: true } as never;
    tell({ ...w.now, capture: mode(w.now, { rows, editor: { page: "b1", folder: "/x", board } }) });
    const editor = root().querySelector<HTMLElement>("[aria-label='Edit Capture']")!;
    expect(editor.querySelector<HTMLElement>(".card")!.style.width).toBe("400px");
    expect([...editor.querySelectorAll(".tools button")].map((b) => b.getAttribute("aria-label"))).toEqual(["Select", "Image", "Text", "Ellipse", "Rectangle", "Arrow", "Draw"]);
    expect(editor.querySelector(".title")).toBeNull();
    // Escape stays in it, and a press on the card is the drawing's.
    w.key("Escape", 27, {}, editor.querySelector(".box")!);
    expect(said("close")).toHaveLength(0);
    w.fire(editor.querySelector(".box")!, "pointerdown", { clientX: 5, clientY: 5 }, { pointerId: 1 });
    expect(w.last("easel")).toMatchObject({ id: "b1", easel: { act: "press" } });
    expect(said("edited")).toHaveLength(0);
    w.fire(editor, "pointerdown", { clientX: 2, clientY: 2 });
    await vi.waitFor(() => expect(said("edited")).toHaveLength(1));
    expect(shapes).toContain("stroke");
    tell({ ...w.now, capture: mode(w.now, { rows }) });
    expect(root().querySelector("[aria-label='Edit Capture']")).toBeNull();
    expect(root().querySelector(".lifted")).not.toBeNull();
    expect(document.activeElement).toBe(root().querySelector(".actions input"));
    vi.unstubAllGlobals();
  });

  it("Save to Library gives the picture, and what Edit draws after that goes there too (#2154)", async () => {
    const rows = [[{ action: "library", title: "Save to Library" }], [{ action: "edit", title: "Edit" }]], tell = await open({ rows });
    press("pointerdown", 200, 150);
    press("pointermove", 400, 250);
    press("pointerup", 400, 250);
    const row = () => root().querySelector<HTMLElement>(".actions button")!, circle = row().querySelector("path")!.getAttribute("d");
    row().click();
    flushSync();
    expect(said("library")).toEqual([{ do: "capture", title: "library", n: 7, text: "QUJD" }]);
    tell({ ...w.now, capture: mode(w.now, { rows: [[{ action: "library", title: "Saved to Library" }], rows[1]!], kept: true }) });
    expect(row().textContent!.trim()).toBe("Saved to Library");
    expect(row().querySelector("path")!.getAttribute("d")).not.toBe(circle);
  });
  it("scrolls the page under it, and closes with a press elsewhere", async () => {
    await open();
    const turn = new WheelEvent("wheel", { bubbles: true, cancelable: true, clientX: 110, clientY: 60, deltaY: 3, deltaMode: 1 });
    root().dispatchEvent(turn);
    expect(said("wheel")).toEqual([{ do: "capture", title: "wheel", n: 7, x: 20, y: 20, width: 0, height: 240 }]);
    w.fire(document.querySelector("aside")!, "pointerdown");
    expect(said("close")).toHaveLength(1);
  });

  it("an image is taken at once and goes to the middle", async () => {
    await open({ lift: [80, 60, 400, 200] });
    await vi.waitFor(() => { flushSync(); expect(root().querySelector(".lifted")).not.toBeNull(); });
    expect(root().querySelector<HTMLElement>(".lifted")!.style.width).toBe("200px");
    expect(root().querySelector(".actions")).not.toBeNull();
  });

  it("the toast's Save is for its picture", () => {
    w.retell((s) => ({ ...s, toast: { n: 1, text: "Screenshot Copied to Clipboard", saves: 12 } }));
    document.querySelector<HTMLElement>("output .keeps")!.click();
    expect(w.last("capture")).toEqual({ do: "capture", title: "keep", n: 12 });
  });

  it("a page that crashed has the Mac's card, whose link loads it again", () => {
    w.retell((s) => ({ ...s, page: { crashes: [{ page: mode(s).page, before: "Tab crashed. Maybe ", link: "reload", after: " the page?", code: "Error code: 11" }] } }));
    const card = document.querySelector<HTMLElement>(".crash")!;
    expect(card.querySelector("span")!.textContent).toBe("Tab crashed. Maybe reload the page?");
    expect(card.querySelector("svg")!.style.marginBottom).toBe("59.5px");
    expect(card.querySelector("small")!.textContent).toBe("Error code: 11");
    card.querySelector("button")!.click();
    expect(w.last("page")).toMatchObject({ do: "page", title: "crashReload" });
  });

  it("Portrait's popover sends its choices, and closes on the page", () => {
    const portrait = (s: ShellState): PortraitState => ({ page: mode(s).page, n: 3, shot: 3, size: [2000, 1400], look: { website: true, position: 0.5, mark: true, leading: "rgb(1 2 3)", trailing: "rgb(4 5 6)", site: "rgb(7 8 9)", light: false } });
    w.retell((s) => ({ ...s, portrait: portrait(s) }));
    const popover = document.querySelector<HTMLElement>("[role=dialog][aria-label='Capture in Portrait Mode']")!;
    // Built, the mark's address is the picture itself, whose apostrophes no url() without quotes takes: a plain square was left.
    expect(popover.querySelector<HTMLElement>(".mark")!.style.getPropertyValue("--mark")).toMatch(/^url\("[^"]+"\)$/);
    popover.querySelector<HTMLElement>("[aria-label='Hide Watermark']")!.click();
    expect(w.last("portrait")).toEqual({ do: "portrait", title: "watermark", n: 3 });
    w.fire(popover.querySelector("[role=slider]")!, "pointerdown", { clientX: 130 }, { pointerId: 1 });
    expect(w.last("portrait")).toEqual({ do: "portrait", title: "color", n: 3, x: 0.5 });
    w.fire(popover.parentElement!, "pointerdown");
    expect(w.last("portrait")).toMatchObject({ title: "close" });
  });

  it("Share… lists its ways on Linux, and says when it closes", () => {
    const tell = w.retell((s) => ({ ...s, shares: mode(s).page }));
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Copy Link", "Email Link…"]);
    w.close();
    expect(w.last("share")).toEqual({ do: "share", title: "close" });
    tell({ ...w.now, shares: undefined });
    tell({ ...w.now, shares: mode(w.now).page });
    w.choose("Email Link…");
    expect(w.last("share")).toEqual({ do: "share", title: "mail" });
  });

  it("the Site Control Center and the address offer them", () => {
    w.retell((s) => ({ ...s, siteControls: { tiles: [], more: [], settings: [], canBoost: false, boosts: [], secure: true, captureKeys: "Ctrl+Shift+2" } }));
    const buttons = [...document.querySelectorAll<HTMLElement>(".popover .actions button")];
    expect(buttons.map((b) => b.title)).toEqual(["Share", "Copy URL", "Capture a portion of this page (Ctrl+Shift+2)", "Capture the full page"]);
    buttons[3]!.click();
    expect(w.last("siteAct")).toEqual({ do: "siteAct", title: "captureFullPage" });
  });
});
