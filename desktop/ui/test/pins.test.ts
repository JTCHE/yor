// The pinned extensions are put in order by dragging them, on each of their three surfaces.
import { flushSync } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { ShellState, Tile } from "../src/host";
import { nearestSlot } from "../src/pins";
import { theWindow } from "./window";

const pin = (id: string): Tile => ({ id, name: id.toUpperCase(), pinned: true, ringed: false, menu: [] }) as unknown as Tile;
const slot = (left: number, top = 0) => ({ left, top, right: left + 32, bottom: top + 28 });

it("the place under the pointer, the gaps between them included [PinnedExtensions.nearestSlot]", () => {
  const row = [slot(0), slot(36)];
  expect([[33, 14], [35, 14], [35, 29], [10, 5], [-1, 5]].map(([x, y]) => nearestSlot(x!, y!, row))).toEqual([0, 1, undefined, 0, undefined]);
  expect(nearestSlot(0, 0, [])).toBeUndefined();
  expect(nearestSlot(16, 31, [slot(0), slot(36), slot(0, 32)])).toBe(2);
});

describe("a pinned extension", () => {
  const w = theWindow(), rect = Element.prototype.getBoundingClientRect, capture = HTMLElement.prototype.setPointerCapture, media = window.matchMedia;
  let still = false;
  /** Every pin is where its order puts it, 36 apart, moved or not. */
  beforeEach(() => {
    still = false;
    window.matchMedia = ((query: string) => ({ matches: still && query.includes("reduce"), media: query, addEventListener() {}, removeEventListener() {} })) as unknown as typeof window.matchMedia;
    HTMLElement.prototype.setPointerCapture = () => {};
    Element.prototype.getBoundingClientRect = function (this: HTMLElement) {
      const n = this.dataset?.pin ? pins().indexOf(this) : -1;
      return n < 0 ? rect.call(this) : new DOMRect(100 + 36 * n, 10, 32, 28);
    };
  });
  afterEach(() => { Element.prototype.getBoundingClientRect = rect; HTMLElement.prototype.setPointerCapture = capture; window.matchMedia = media; });
  const pins = () => [...document.querySelectorAll<HTMLElement>("[data-pin]")], at = (id: string) => pins().find((p) => p.dataset.pin === id)!;
  const order = () => pins().map((p) => p.dataset.pin).join(""), moved = () => pins().map((p) => p.style.translate);
  const point = (id: string, type: string, x: number, y = 24) => w.fire(at(id), type, { clientX: x, clientY: y, button: 0 }, { pointerId: 1 });
  const told = () => w.sent.filter((c) => c.do === "extensionAct" || c.do === "popupAt" || c.do === "paneAct");
  const loose = (ids: string) => (s: ShellState): ShellState => ({ ...s, panes: undefined, loosePins: [...ids].map(pin) });
  /** As the shell tells it: every part of it anew. */
  const anew = <T,>(state: T): T => JSON.parse(JSON.stringify(state)) as T;

  it("dragged takes another's place, the others making room, and doesn't run", async () => {
    const tell = w.retell(loose("abc"));
    w.sent.length = 0;
    point("a", "pointerdown", 110); point("a", "pointermove", 113);
    expect(moved()).toEqual(["", "", ""]);   // a press isn't a drag
    point("a", "pointermove", 190);
    expect(moved()).toEqual(["80px", "-36px", "-36px"]);
    expect(at("b").style.transition).toContain("0.16s");
    // The shell tells its state meanwhile: the drag goes on.
    tell(anew(w.now));
    expect(moved()).toEqual(["80px", "-36px", "-36px"]);
    point("a", "pointermove", 150);
    expect(moved()).toEqual(["40px", "-36px", ""]);
    expect(told()).toEqual([]);
    point("a", "pointermove", 190); point("a", "pointerup", 190); w.fire(at("a"), "click");
    expect(told()).toEqual([{ do: "extensionAct", title: "moveOnto", url: "a", text: "c" }]);
    // It stays there until the shell's own order comes.
    expect(moved()).toEqual(["72px", "-36px", "-36px"]);
    tell(loose("bca")(anew(w.now)));
    await vi.waitFor(() => expect(moved()).toEqual(["", "", ""]));
    expect(order()).toBe("bca");
    // A click runs it again.
    point("a", "pointerdown", 180); point("a", "pointerup", 180); w.fire(at("a"), "click");
    expect(told().at(-1)).toEqual({ do: "extensionAct", url: "a", title: "run" });
  });
  it("let go elsewhere, on itself or with Escape goes back, and doesn't run", async () => {
    w.retell(loose("abc"));
    w.sent.length = 0;
    const ends = async () => { w.fire(at("a"), "click"); await vi.waitFor(() => expect(moved()).toEqual(["", "", ""])); expect(told()).toEqual([]); };
    point("a", "pointerdown", 110); point("a", "pointermove", 150); point("a", "pointermove", 150, 90);
    expect(moved()).toEqual(["40px 66px", "", ""]);
    point("a", "pointerup", 150, 90);
    await ends();
    point("a", "pointerdown", 110); point("a", "pointermove", 118); point("a", "pointerup", 118);
    await ends();
    point("a", "pointerdown", 110); point("a", "pointermove", 150); w.key("Escape", 27, {}, at("a"));
    await ends();
  });
  it("moves by one with Alt+Left and Alt+Right, and keeps the keys", async () => {
    const tell = w.retell(loose("abc"));
    w.sent.length = 0;
    at("b").focus();
    expect(at("b").getAttribute("aria-keyshortcuts")).toBe("Alt+ArrowLeft Alt+ArrowRight");
    expect(w.key("ArrowLeft", 37, { altKey: true }, at("b")).defaultPrevented).toBe(true);
    expect(w.sent).toEqual([{ do: "extensionAct", title: "moveOnto", url: "b", text: "a" }]);
    tell(loose("bac")(anew(w.now)));
    await vi.waitFor(() => expect(document.activeElement).toBe(at("b")));
    w.key("ArrowLeft", 37, { altKey: true }, at("b"));
    expect(w.sent).toHaveLength(1);   // the first has none before it, and it isn't Back
    w.key("ArrowRight", 39, { altKey: true }, at("b"));
    expect(w.last("extensionAct")).toEqual({ do: "extensionAct", title: "moveOnto", url: "b", text: "a" });
  });
  it("without motion the others are there at once", () => {
    still = true;
    w.retell(loose("abc"));
    point("a", "pointerdown", 110); point("a", "pointermove", 150);
    expect([moved()[1], at("b").style.transition]).toEqual(["-36px", "none"]);
  });
  it("is dragged in the address field, in the grid over the favorites and in the toolbar", () => {
    const drags = (what: string) => {
      flushSync();
      expect([order(), pins().map((p) => p.closest("[data-pins]")!.querySelectorAll("[data-pin]").length)], what).toEqual(["abc", [3, 3, 3]]);
      w.sent.length = 0;
      point("c", "pointerdown", 180); point("c", "pointermove", 110); point("c", "pointerup", 110); w.fire(at("c"), "click");
      expect(told(), what).toEqual([{ do: "extensionAct", title: "moveOnto", url: "c", text: "a" }]);
    };
    const tiles = [..."abc"].map(pin), url = { selectedTab: "t", today: [{ id: "t", title: "T", url: "https://t.test/" }] };
    const space = (s: ShellState) => ({ ...s, addressInBar: false, panes: undefined, loosePins: undefined, spaces: s.spaces.map((p) => (p.id === s.focusedSpace ? { ...p, ...url } : p)) }) as ShellState;
    w.retell((s) => ({ ...space(s), sidePins: { tiles } }) as ShellState);
    drags("the address field");
    w.retell((s) => ({ ...space(s), sidePins: { tiles, grid: { columns: 3, gap: 4, icon: 16 } } }) as unknown as ShellState);
    drags("the grid");
    // Settings ▸ the toolbar, whose own buttons are beside them.
    const item = (kind: string, id?: string) => ({ kind, enabled: true, onHover: false, ...(id && { id }) });
    w.retell((s) => ({ ...space(s), sidePins: undefined, panes: { panes: [{ id: "t", title: "T", frame: { x: 0, y: 0, width: 900, height: 600 }, focused: true, empty: false, options: [],
      bar: { left: [item("back")], right: [...[..."abc"].map((id) => item("extension", id)), item("sites")], lead: "", host: "t.test", path: "", loading: false } }], pins: tiles, pill: 0, pillHover: 0, glow: false, dividers: [] } }) as unknown as ShellState);
    drags("the toolbar");
  });
  it("in a split, takes the pane's keys and not the pane, which its bar would lift", () => {
    const item = (kind: string, id?: string) => ({ kind, enabled: true, onHover: false, ...(id && { id }) }), bar = { left: [], right: [], lead: "", host: "t.test", path: "", loading: false };
    const pane = (id: string, x: number, right: unknown[]) => ({ id, title: id, frame: { x, y: 0, width: 440, height: 600 }, focused: !x, empty: false, options: [], bar: { ...bar, right } });
    w.retell((s) => ({ ...s, loosePins: undefined, sidePins: undefined, panes: { panes: [pane("t", 0, []), pane("u", 450, [..."abc"].map((id) => item("extension", id)))], pins: [..."abc"].map(pin), pill: 0, pillHover: 0, glow: false, dividers: [] } }) as unknown as ShellState);
    w.sent.length = 0;
    point("a", "pointerdown", 110); point("a", "pointermove", 150); point("a", "pointerup", 150);
    expect(w.sent).toEqual([{ do: "paneAct", id: "u", title: "focus" }, { do: "extensionAct", title: "moveOnto", url: "a", text: "b" }]);
  });
});
