import { readFileSync } from "node:fs";
import { type Component, flushSync, mount, tick, unmount } from "svelte";
import { afterEach, describe, expect, it, vi } from "vitest";
import Dialog from "../src/Dialog.svelte";
import IconPicker from "../src/IconPicker.svelte";
import NotifyMe from "../src/NotifyMe.svelte";
import PageOver from "../src/PageOver.svelte";
import Permission from "../src/Permission.svelte";
import SiteControls from "../src/SiteControls.svelte";
import Translate from "../src/Translate.svelte";
import TranslateSelection from "../src/TranslateSelection.svelte";
import type { MenuItem } from "../src/menus";
import look from "../src/page.json";
import { over } from "../src/pages.svelte";
import { fold, lingers, popoverLook, sheetAway, unfold } from "../src/motion";
import { found, more } from "../src/symbols";
import { css, mac } from "./mac";

/** The window is 1024 wide. */
let app: Record<string, unknown> | undefined;
let opened: MenuItem[] = [];
function show(what: Component<any>, props: object) {
  if (app) unmount(app);
  window.matchMedia = () => ({ matches: true }) as MediaQueryList;
  globalThis.ResizeObserver ??= class { observe() {} unobserve() {} disconnect() {} } as unknown as typeof ResizeObserver;
  Element.prototype.animate = () => { const a = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0 }; queueMicrotask(() => a.onfinish?.()); return a as unknown as Animation; };
  const sent: unknown[] = [];
  app = mount(what, { target: document.body, props: { send: (c: unknown) => sent.push(c), open: (items: MenuItem[]) => (opened = items), cover: () => () => {}, close: () => {}, ...props } });
  flushSync();
  return sent;
}
afterEach(() => { if (app) unmount(app); app = undefined; document.body.replaceChildren(); });
/** On its way out, and never out. */
const leave = () => {
  window.matchMedia = () => ({ matches: false }) as MediaQueryList;
  Element.prototype.animate = () => ({ onfinish: null, cancel() {}, currentTime: 0 }) as unknown as Animation;
  void unmount(app!, { outro: true });
  app = undefined;
  flushSync();
};
const source = (name: string) => readFileSync(`src/${name}.svelte`, "utf8");
const box = () => document.querySelector<HTMLElement>(".popover")!, arrow = () => document.querySelector<SVGElement>("svg.arrow")!;
const often = [{ id: "hourly", title: "Every Hour" }, { id: "daily", title: "Every Day" }];
const ask = { page: "Shoes", lookFor: "", interval: "daily", often, watched: false };
const translate = { page: "p", prompt: "Translate?", options: [], button: "Translate" };
const permission = { n: 1, question: "Camera?", message: "Camera", symbol: "camera" };
const controls = { tiles: [], boosts: [], settings: [], host: "a.test" };

describe("the popovers are the Mac's [NSPopover]", () => {
  // The site controls' middle is at 500, or the sidebar is 300 wide.
  const at = [490, 10, 20, 20];
  it.each<[string, Component<any>, object, number]>([
    ["Notify Me", NotifyMe, { ask, sidebar: false, width: 0, at }, 500], ["Notify Me's from the sidebar", NotifyMe, { ask, sidebar: true, width: 300 }, 274],
    ["a permission", Permission, { permission, sidebar: false, width: 0, at }, 500], ["the site controls", SiteControls, { controls, sidebar: false, width: 0, at }, 500],
    ["Translate, under the address", Translate, { popover: translate, field: { x: 100, w: 240 } }, 220], ["Translate, at the page's top", Translate, { popover: translate, spot: { x: 200, y: 50, w: 600 } }, 500],
  ])("%s has an arrow, and grows out of its tip", (_, what, props, tip) => {
    show(what, props);
    const left = parseFloat(box().style.left);
    expect(left + parseFloat(arrow().style.left) + 13).toBe(tip);
    expect(box().style.transformOrigin).toBe(`${tip - left}px -13px`);
  });
  it("Notify Me without the site controls has none", () => { show(NotifyMe, { ask, sidebar: false, width: 0 }); expect(arrow()).toBeNull(); });
  it("a translated selection's is on the side of its words, on the straight part of the popover", () => {
    const spot = { x: 0, y: 0, w: 1024, h: 768 };
    for (const [side, on] of [["below", "top"], ["above", "bottom"], ["right", "left"], ["left", "right"]] as const) {
      show(TranslateSelection, { selection: { page: "p", x: 500, y: 300, side, text: "Bonjour" }, spot });
      expect(arrow().classList.contains(on)).toBe(true);
    }
    show(TranslateSelection, { selection: { page: "p", x: 2, y: 300, side: "below", text: "Bonjour" }, spot });
    expect([box().style.left, arrow().style.left, box().style.transformOrigin]).toEqual(["8px", "10px", "23px -13px"]);
  });
  it("they come and go in one way, and nothing they were asks for a key again", () => {
    vi.stubGlobal("matchMedia", () => ({ matches: false }));
    const el = document.createElement("div"), lingered = vi.spyOn(lingers, "over");
    const { from, open, close } = popoverLook;
    expect([unfold(el).duration, unfold(el).css!(0, 1), unfold(el).css!(1, 0)]).toEqual([open, `scale: ${from}; opacity: 0`, "scale: 1; opacity: 1"]);
    expect([lingered.mock.calls.length, fold(el).duration, fold(el).css!(0, 1), lingered.mock.calls]).toEqual([0, close, "opacity: 0", [[close], [close]]]);
    expect([sheetAway(el).duration, sheetAway(el).css!(0, 1), sheetAway(el, true).css!(0, 1)]).toEqual([150, "opacity: 0", "translate: 0 -8px"]);
    vi.unstubAllGlobals();
    lingered.mockRestore();
    for (const [what, props] of [[NotifyMe, { ask, sidebar: true, width: 300 }], [Translate, { popover: translate }], [SiteControls, { controls, sidebar: true, width: 300 }], [TranslateSelection, { selection: { page: "p", x: 1, y: 1, side: "below", text: "a" } }]] as [Component<any>, object][]) {
      const sent = show(what, props), press = () => { const e = new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }); document.body.dispatchEvent(e); return e.defaultPrevented; };
      expect([press(), sent.length]).toEqual([true, 1]);
      leave();
      expect([press(), sent.length]).toEqual([false, 1]);
    }
  });
  it.each(["Translate", "NotifyMe", "TranslateSelection", "Permission", "SiteControls", "IconPicker"])("%s has no motion of its own", (name) => {
    expect(source(name)).toContain("in:unfold|global out:fold|global");
    expect(source(name)).not.toMatch(/transition:fade|animation:/);
  });
  it("a dialog's keys are its own only until it goes", () => {
    const sent = show(Dialog, { dialog: { title: "Delete?", width: 400, spacing: [40, 10, 10, 20], outset: 0, icon: "none", lines: [], buttons: [{ n: 1, title: "Delete", key: "↩", style: "primary" }] } });
    const enter = () => { document.body.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true })); return sent.length; };
    expect(enter()).toBe(1);
    leave();
    expect(enter()).toBe(1);
  });
});

describe("Notify Me's controls are Translate's [TranslatePopoverButton]", () => {
  it("the same two buttons, a field with no ring", () => {
    for (const rule of [".main", "button:hover", "button:active"]) expect(css("NotifyMe.svelte", rule)).toBe(css("Translate.svelte", rule));
    for (const said of ["height: 32px", "border-radius: 4px", "font-size: 14px", "font-weight: 600", "text-align: center"]) expect(css("NotifyMe.svelte", "button")).toContain(said);
    expect(css("NotifyMe.svelte", "input")).toContain("outline: 0");
    expect(css("NotifyMe.svelte", "input")).toContain("height: 28px");
  });
  it("how often is a menu, ✓ on its own, and Escape is that menu's while it is open", () => {
    const sent = show(NotifyMe, { ask, sidebar: true, width: 300, menu: true });
    const button = document.querySelector<HTMLElement>("[aria-haspopup=menu]")!;
    expect(button.textContent).toBe("Check Every Day");
    button.click();
    expect(opened).toMatchObject([{ title: "Every Hour", on: false }, { title: "Every Day", on: true }]);
    (opened[0] as { pick: () => void }).pick(); flushSync();
    expect(button.textContent).toBe("Check Every Hour");
    document.body.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    expect(sent).toEqual([]);
  });
});

describe("Back's and Forward's history [BackForwardMenuView]", () => {
  it("comes and goes as the + menu from its tail's tip, its highlight gone with the pointer", () => {
    over.anchor = new DOMRect(300, 10, 20, 20);
    show(PageOver, { spot: () => undefined, extras: { history: { n: 1, page: "p", forward: false, rows: [{ n: 7, title: "One", url: "https://a.test/" }], fill: "red", hover: "blue", ink: "black" } } });
    const menu = document.querySelector<HTMLElement>(".history")!, row = menu.querySelector("[role=menuitem]")!, h = look.history;
    const tail = 310 - parseFloat(menu.style.left);
    expect(menu.style.transformOrigin).toBe(`${tail}px ${-h.tail}px`);
    row.dispatchEvent(new MouseEvent("pointermove", { bubbles: true })); flushSync();
    expect(row.classList.contains("picked")).toBe(true);
    menu.dispatchEvent(new MouseEvent("pointerleave")); flushSync();
    expect(row.classList.contains("picked")).toBe(false);
    over.anchor = undefined;
    expect(source("PageOver")).toMatch(/class="history"[^]*?in:grow\|global out:leave\|global/);
    // A page with no icon: the menu's ink at 0.35.
    expect(css("PageOver.svelte", ".history")).toContain("--blank: 0.35;");
  });
});

describe("the icon picker's glyphs [SpaceIconPicker]", () => {
  it("a star for Suggested, a photo with a plus where a picture is dropped", async () => {
    const picker = mac("Sidebar/SpaceIconPicker");
    expect(picker).toContain('case .suggested: "star"');
    expect(picker).toContain('"photo.badge.plus"');
    show(IconPicker, { id: "a", icon: { emoji: "", symbol: "star.fill" }, kind: "space", x: 300, y: 300, up: false });
    const all = await more(), glyph = document.createElement("div");
    await tick(); flushSync();
    // Its own, not the one an unknown name gets.
    const unknown = found(all, "no.such.symbol")[1];
    expect([found(all, "star")[1]]).not.toContain(unknown);
    expect(all.symbols["star"]).toBeTruthy();
    expect(all.near["square.grid.2x2"]).toBe("squares-four|bold");
    glyph.innerHTML = `<svg>${found(all, "star")[1]}</svg>`;
    expect(document.querySelector(".scope svg")!.innerHTML.replace(/<!---->/g, "")).toBe(glyph.firstElementChild!.innerHTML);
    (document.querySelectorAll("[role=radio]")[2] as HTMLElement).click(); flushSync();
    expect(document.querySelector(".drop.empty svg.photo")).not.toBeNull();
  });
});

describe("the Site Control Center is a glass [SiteControlCenterView, its popover's material]", () => {
  const rule = css("SiteControls.svelte", ".glass"), plain = css("SiteControls.svelte", ".popover");
  /** A variable's two values, light then dark, as [r, g, b, a]. */
  const both = (from: string, name: string) => [...new RegExp(`--${name}: light-dark\\((.*?)\\);`).exec(from)![1]!.matchAll(/#([0-9a-f]{6})|rgb\(([\d ]+)(?: \/ ([\d.]+))?\)/g)].map((m) => m[1] ? [...[0, 2, 4].map((i) => parseInt(m[1]!.slice(i, i + 2), 16)), 1] : [...m[2]!.trim().split(" ").map(Number), Number(m[3] ?? 1)]);
  const channel = (v: number) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4), light = (c: number[]) => 0.2126 * channel(c[0]!) + 0.7152 * channel(c[1]!) + 0.0722 * channel(c[2]!);
  const over = (top: number[], under: number[]) => under.map((v, i) => top[i]! * top[3]! + v * (1 - top[3]!));
  const contrast = (a: number[], b: number[]) => { const [x, y] = [light(a), light(b)]; return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
  it("every word of it is easy to read over any page", () => {
    const surface = both(rule, "surface"), text = [...plain.matchAll(/; color: light-dark\(#([0-9a-f]{6}), #([0-9a-f]{6})\)/g)][0]!;
    expect(surface.map((s) => s[3])).toEqual([0.9, 0.9]);
    for (const i of [0, 1]) for (const page of [[0, 0, 0], [255, 255, 255]]) {
      const ground = over(surface[i]!, page), body = [0, 2, 4].map((n) => parseInt(text[i + 1]!.slice(n, n + 2), 16));
      expect(contrast(body, ground)).toBeGreaterThan(7);
      for (const name of ["quiet", "manage"]) expect(contrast(over(both(rule, name)[i]!, ground), ground), name).toBeGreaterThan(4.5);
    }
  });
  it("only where the page behind it can be blurred", () => {
    const from = { controls, sidebar: false, width: 0, at: [490, 10, 20, 20] };
    expect(show(SiteControls, { ...from, blurs: true })).toMatchObject([{ do: "glassPanels", corners: [12] }]);
    expect(box().classList.contains("glass")).toBe(true);
    expect(show(SiteControls, from)).toEqual([]);
    expect(box().classList.contains("glass")).toBe(false);
  });
  it("its glyphs are cut out of their circles [NSImage.circle(_:fill:cutting:)]", () => {
    show(SiteControls, { controls: { ...controls, tiles: [{ id: "x", name: "X", pinned: true }], boosts: [{ id: "b", name: "B", on: false }], settings: ["developerMode", "autoPictureInPicture", "darkWebsite", "contentBlocker"].map((id) => ({ id, title: id, detail: "", on: true })) }, sidebar: true, width: 300 });
    const discs = [...document.querySelectorAll("svg.disc")];
    expect(discs.map((d) => d.getAttribute("width"))).toEqual(["14", "32", "32", "32", "32", "32"]);
    for (const d of discs) {
      expect(d.lastElementChild!.getAttribute("mask")).toBe(`url(#${d.querySelector("mask")!.id})`);
      expect(d.querySelectorAll("mask path, mask circle").length).toBeGreaterThan(0);
    }
    expect(document.querySelector(".switch i")!.children.length).toBe(1);
  });
});
