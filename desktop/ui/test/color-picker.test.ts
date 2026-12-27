import { flushSync, mount, unmount } from "svelte";
import { afterEach, describe, expect, it } from "vitest";
import ColorPicker from "../src/ColorPicker.svelte";
import { hexOf } from "../src/menus";
import { fromHSB, hsb } from "../src/tints";
import { css, mac, number } from "./mac";

const cra = mac("Sidebar/List/GroupColorPicker");
let app: Record<string, unknown> | undefined;
let picks: unknown[][] = [];
function show(props: object = {}) {
  if (app) unmount(app);
  window.matchMedia = () => ({ matches: true }) as MediaQueryList;
  Element.prototype.animate = () => { const a = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0 }; queueMicrotask(() => a.onfinish?.()); return a as unknown as Animation; };
  Element.prototype.setPointerCapture = () => {};
  picks = [];
  const said: string[] = [];
  app = mount(ColorPicker, { target: document.body, props: { start: "#FF0000", wide: true, row: { x: 0, y: 200, w: 240, h: 36 }, picks: (...p: unknown[]) => picks.push(p), back: () => said.push("back"), close: () => said.push("close"), ...props } });
  flushSync();
  return said;
}
afterEach(() => { if (app) unmount(app); app = undefined; });
const one = <T extends HTMLElement>(s: string) => document.querySelector<T>(s)!;
const box = () => one(".popover");
const fire = (on: Element, type: string, at: MouseEventInit = {}) => { on.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, ...at })); flushSync(); };
const key = (on: Element, type: string, key: string) => { on.dispatchEvent(new KeyboardEvent(type, { key, bubbles: true, cancelable: true })); flushSync(); };
/** In the square of 248 by 132, or along the strip, where jsdom draws nothing. */
const at = (x: number, y = 0) => ({ clientX: x * 248, clientY: y * 132, button: 0 });

describe("a colour of one's own [GroupColorPicker]", () => {
  it("has the Mac's sizes", () => {
    show();
    expect([box().style.width, box().style.height]).toEqual([`${number(cra, "width")}px`, `${number(cra, "baseHeight")}px`]);
    expect(one(".square").style.height).toBe(`${number(cra, "squareHeight")}px`);
    expect(css("ColorPicker.svelte", ".strip")).toContain(`height: ${number(cra, "stripHeight")}px`);
    expect(css("ColorPicker.svelte", ".square i, .strip i")).toContain(`width: ${number(cra, "handle")}px`);
    show({ recents: [{ id: "#102030", css: "#102030" }] });
    expect(box().style.height).toBe(`${number(cra, "baseHeight") + number(cra, "recentHeight")}px`);
  });
  it("is beside its row, on the side with the room", () => {
    show();
    expect([box().style.left, one("svg.arrow").classList.contains("left")]).toEqual(["253px", true]);
    expect(parseFloat(box().style.top) + parseFloat(one("svg.arrow").style.top) + 6.5).toBe(218);
    show({ row: { x: 780, y: 4, w: 240, h: 36 } });
    expect([box().style.left, one("svg.arrow").classList.contains("right")]).toEqual([`${780 - 13 - 272}px`, true]);
    expect(box().style.top).toBe("8px");
  });
  it("a drag in the square or the strip moves the colour, letting go picks it", () => {
    show();
    const square = one(".square");
    fire(square, "pointerdown", at(0.5, 0));
    fire(square, "pointermove", at(1, 0.5));
    expect(picks).toEqual([]);
    expect(one<HTMLInputElement>(".value > input").value).toBe("#800000");
    fire(square, "pointerup", at(1, 0));
    expect(picks).toEqual([["#FF0000"]]);
    // Let go: it follows nothing more.
    fire(square, "pointermove", at(0, 0));
    expect(one<HTMLInputElement>(".value > input").value).toBe("#FF0000");
    fire(one(".strip"), "pointerdown", at(1 / 3)); fire(one(".strip"), "pointerup", at(1 / 3));
    expect(picks.at(-1)).toEqual(["#00FF00"]);
  });
  it("a grey keeps the strip's hue, and the arrows move what the pointer does", () => {
    show({ start: "#00FF00" });
    fire(one(".square"), "pointerdown", at(0, 0)); fire(one(".square"), "pointerup", at(0, 0));
    expect([picks.at(-1), one(".strip i").style.left]).toEqual([["#FFFFFF"], "33.3333%"]);
    key(one(".square"), "keydown", "ArrowDown"); key(one(".square"), "keydown", "ArrowDown");
    expect(picks.length).toBe(1);
    key(one(".square"), "keyup", "ArrowDown");
    expect(picks.at(-1)).toEqual(["#F5F5F5"]);
  });
  it("a hex, with or without its #, is picked by Return alone", () => {
    show();
    const hex = one<HTMLInputElement>(".value > input"), type = (text: string) => { hex.value = text; fire(hex, "input"); };
    type("#0a84ff"); hex.dispatchEvent(new FocusEvent("blur")); flushSync();
    expect([picks, hex.value]).toEqual([[], "#FF0000"]);
    type("0a84ff"); key(hex, "keydown", "Enter");
    expect([picks, hex.value]).toEqual([[["#0A84FF"]], "#0A84FF"]);
    type("blue"); key(hex, "keydown", "Enter");
    expect([picks.length, hex.value]).toEqual([1, "#0A84FF"]);
  });
  it("Recent has its own first and ringed, three at most; again on its own takes it off [GroupColor.recents]", () => {
    const recents = ["#111111", "#222222", "#333333"].map((id) => ({ id, css: id }));
    show({ start: "#222222", own: "#222222", recents });
    const rows = () => [...document.querySelectorAll<HTMLElement>(".recent button")];
    expect(rows().map((b) => [b.getAttribute("aria-label"), b.classList.contains("ringed")])).toEqual([["Custom color #222222", true], ["Custom color #111111", false], ["Custom color #333333", false]]);
    rows()[1]!.click(); rows()[0]!.click(); flushSync();
    expect(picks).toEqual([["#111111", false], ["#222222", true]]);
    show({ own: "#ABCDEF", recents });
    expect(rows().length).toBe(3);
    // Its own isn't picked again by a click in the square: the shell would take it off.
    show({ start: "#FF0000", own: "#FF0000" });
    fire(one(".square"), "pointerdown", at(1, 0)); fire(one(".square"), "pointerup", at(1, 0));
    expect(picks).toEqual([]);
  });
  it("Back, a click beside it and Escape", () => {
    const said = show();
    one(".back").click();
    fire(one(".veil"), "pointerdown");
    key(document.body, "keydown", "Escape");
    expect(said).toEqual(["back", "close", "close"]);
  });
  it("opens on the colour that is drawn, a swatch's by the space's light", () => {
    const swatches = [{ id: "green", css: "light-dark(color(display-p3 0.200 0.400 0.600), color(display-p3 1.000 0.000 0.502))" }];
    expect([hexOf("#a0b0c0", swatches, true), hexOf("green", swatches, false), hexOf("green", swatches, true)]).toEqual(["#A0B0C0", "#336699", "#FF0080"]);
    for (const h of ["#336699", "#FF0080", "#000000", "#C0FFEE"]) expect(fromHSB(...hsb(h))).toBe(h);
  });
});
