import { flushSync, mount, tick, unmount } from "svelte";
import { afterEach, describe, expect, it, vi } from "vitest";
import Menu from "../src/Menu.svelte";
import { aimMs, aims, typedRow } from "../src/menuAim";
import type { MenuItem } from "../src/menus";
import { away, lingers, menuLook } from "../src/motion";
import { css } from "./mac";
import { theWindow } from "./window";

/** A menu of its own, in a window of 1024 by 768 where jsdom draws nothing: `boxes` says where things are. */
let app: Record<string, unknown> | undefined;
const boxes = new Map<string, [number, number, number, number]>();
function show(items: MenuItem[], more: object = {}) {
  window.matchMedia = () => ({ matches: true }) as MediaQueryList;
  Element.prototype.animate = () => { const a = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0 }; queueMicrotask(() => a.onfinish?.()); return a as unknown as Animation; };
  Element.prototype.getBoundingClientRect = function (this: Element) { const [x, y, w, h] = [...boxes].findLast(([which]) => this.matches(which))?.[1] ?? [0, 0, 0, 0]; return new DOMRect(x, y, w, h); };
  const sent: unknown[] = [], closed: unknown[] = [];
  app = mount(Menu, { target: document.body, props: { items, x: 10, y: 10, send: (c) => sent.push(c), pick: () => {}, colour: () => {}, close: (c) => closed.push(c), ...more } });
  flushSync();
  const at = (e: Element, type: string, x: number, y: number) => { e.dispatchEvent(new MouseEvent(type, { bubbles: type === "pointermove", clientX: x, clientY: y })); flushSync(); };
  const key = async (key: string) => { (document.activeElement ?? document.body).dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true })); flushSync(); await tick(); flushSync(); };
  const named = (name: string) => [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].findLast((e) => e.querySelector(".name")!.textContent === name)!;
  const lit = () => document.activeElement?.querySelector(":scope > .name")?.textContent;
  return { sent, closed, at, key, named, lit, under: () => [...document.querySelectorAll(".under .name")].map((e) => e.textContent) };
}
const real = Element.prototype.getBoundingClientRect;
afterEach(() => { if (app) unmount(app); app = undefined; boxes.clear(); Element.prototype.getBoundingClientRect = real; });

const run = { do: "quit" } as const;
const some = (): MenuItem[] => [{ title: "Copy Link", run }, { title: "Move to", under: [{ title: "Home", on: true, pick: () => {} }, { title: "Work", run }] }, { title: "Mute", off: true, run }, { title: "Color", under: [{ title: "Red", run }] }, { title: "Éteindre", run }];

describe("a right click's menu goes as macOS's", () => {
  it("fades, after one blink of the row chosen", () => {
    const m = show(some());
    m.named("Copy Link").click(); flushSync();
    expect([m.sent, m.closed]).toEqual([[run], [true]]);
    expect(document.querySelector(".chosen .name")!.textContent).toBe("Copy Link");
    window.matchMedia = () => ({ matches: false }) as MediaQueryList;
    const menu = document.querySelector(".menu")!;
    expect(away(menu)).toMatchObject({ delay: menuLook.blink, duration: menuLook.fade });
    expect(css("Menu.svelte", "button:global(.chosen)")).toContain(`blink ${menuLook.blink}ms`);
    menu.querySelector(".chosen")!.classList.remove("chosen");
    expect(away(menu)).toMatchObject({ delay: 0, duration: menuLook.fade });
    expect(away(menu).css!(0.5, 0.5)).toBe("opacity: 0.5");
  });
  it("keeps the interface in front of the page until it is gone, and at once with less motion", () => {
    const told: number[] = [], was = lingers.over;
    lingers.over = (ms) => told.push(ms);
    window.matchMedia = () => ({ matches: false }) as MediaQueryList;
    away(document.createElement("div"));
    window.matchMedia = () => ({ matches: true }) as MediaQueryList;
    expect(away(document.createElement("div")).duration).toBe(0);
    lingers.over = was;
    expect(told).toEqual([menuLook.fade]);
  });
});

describe("its ✓ [NSMenuItem.state]", () => {
  it("are in a column before the names, in a menu that has one", () => {
    const m = show(some());
    expect(document.querySelector(".menu > .rows")!.classList.contains("ticks")).toBe(false);
    m.at(m.named("Move to").parentElement!, "pointerenter", 20, 40);
    expect(document.querySelector(".under > .rows")!.classList.contains("ticks")).toBe(true);
    expect(css("Menu.svelte", ".on")).toContain("order: -1;");
    expect(css("Menu.svelte", ".on")).toContain("margin-left: calc(-1 * var(--tick));");
    expect(css("Menu.svelte", "button")).toContain("padding: 0 9px 0 calc(9px + var(--tick));");
  });
});

describe("its submenus", () => {
  it("wait for a pointer on its way to them [NSMenu]", () => {
    const box = { left: 200, right: 400, top: 40, bottom: 240 };
    expect(aims({ x: 100, y: 50 }, { x: 110, y: 60 }, box)).toBe(true); // down and across
    expect(aims({ x: 100, y: 50 }, { x: 101, y: 70 }, box)).toBe(false); // down
    expect(aims({ x: 100, y: 50 }, { x: 90, y: 52 }, box)).toBe(false); // away
    expect(aims({ x: 500, y: 50 }, { x: 480, y: 60 }, box)).toBe(true); // one that opened at the left
  });
  it("so a slanted way to one crosses the next row, and stopping there opens that one's", () => {
    vi.useFakeTimers();
    boxes.set(".under", [200, 40, 200, 200]);
    const m = show(some()), rows = document.querySelector(".menu > .rows")!;
    m.at(rows, "pointermove", 90, 45);
    m.at(m.named("Move to").parentElement!, "pointerenter", 100, 50);
    expect([m.under(), m.lit()]).toEqual([["Home", "Work"], "Move to"]);
    m.at(m.named("Color").parentElement!, "pointerenter", 120, 60);
    expect([m.under(), m.lit()]).toEqual([["Home", "Work"], "Move to"]);
    m.at(rows, "pointermove", 140, 72);
    expect(m.under()).toEqual(["Home", "Work"]);
    vi.advanceTimersByTime(aimMs + 1); flushSync();
    expect([m.under(), m.lit()]).toEqual([["Red"], "Color"]);
    // Straight down: at once.
    m.at(m.named("Éteindre"), "pointerenter", 141, 100);
    expect([m.under(), m.lit()]).toEqual([[], "Éteindre"]);
    vi.useRealTimers();
  });
  it("open with → and close with ←, Home and End go to the ends, and letters to a name", async () => {
    const m = show(some());
    await m.key("ArrowDown"); await m.key("ArrowDown"); await m.key("ArrowRight");
    expect([m.under(), m.lit()]).toEqual([["Home", "Work"], "Home"]);
    await m.key("ArrowDown");
    expect(m.lit()).toBe("Work");
    await m.key("ArrowLeft");
    expect([m.under(), m.lit()]).toEqual([[], "Move to"]);
    await m.key("End");
    expect(m.lit()).toBe("Éteindre");
    await m.key("Home");
    expect(m.lit()).toBe("Copy Link");
    await m.key("m");
    expect(m.lit()).toBe("Move to");
    expect(m.closed).toEqual([]);
  });
  it("letters skip accents, and one letter again goes on", () => {
    const names = ["Copy", "Capture", "Éteindre", "Coller"];
    expect([typedRow(names, "c", -1), typedRow(names, "cc", 0), typedRow(names, "e", 0), typedRow(names, "col", 0), typedRow(names, "x", 0)]).toEqual([0, 1, 2, 3, -1]);
  });
  it("are out of what scrolls in a window too short for the menu", () => {
    boxes.set(".under", [0, 0, 150, 300]); boxes.set(".menu:not(.under)", [10, 6, 190, 700]); boxes.set(".sub", [15, 600, 180, 24]);
    const m = show(some());
    m.at(m.named("Move to").parentElement!, "pointerenter", 20, 610);
    const under = document.querySelector<HTMLElement>(".under")!;
    // Beside its row, and up where the window ends.
    expect([under.style.left, under.style.top]).toEqual(["196px", `${innerHeight - 306}px`]);
    expect(css("Menu.svelte", ".rows")).toMatch(/max-height: calc\(100vh - 12px\);.*overflow-y: auto;/);
    expect(css("Menu.svelte", ".menu")).toContain("position: fixed;");
    // What would hold a fixed box in.
    for (const which of [".menu", ".rows", ".glass"]) expect(css("Menu.svelte", which)).not.toMatch(/filter:|transform:|contain:/);
  });
});

describe("a see-through menu", () => {
  const source = css("Menu.svelte", ".glass::before"), rgb = (s: string) => s.split(" ").map(Number);
  const channel = (v: number) => ((v /= 255) <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4), light = (c: number[]) => 0.2126 * channel(c[0]!) + 0.7152 * channel(c[1]!) + 0.0722 * channel(c[2]!);
  const over = (top: number[], alpha: number, under: number[]) => top.map((v, i) => v * alpha + under[i]! * (1 - alpha));
  const contrast = (a: number[], b: number[]) => { const [x, y] = [light(a), light(b)]; return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
  it("stays easy to read over any page, its shortcuts too", () => {
    const fills = [...source.matchAll(/rgb\((\d+ \d+ \d+) \/ ([\d.]+)\)/g)].map((m) => [rgb(m[1]!), Number(m[2])] as const), keys = Number(/opacity: ([\d.]+)/.exec(css("Menu.svelte", ".keys"))![1]);
    expect(fills.length).toBe(2);
    for (const [i, ink] of [[28, 28, 30], [236, 236, 236]].entries()) for (const page of [[0, 0, 0], [255, 255, 255]]) {
      const ground = over(fills[i]![0], fills[i]![1], page);
      expect(contrast(ink, ground)).toBeGreaterThan(9);
      expect(contrast(over(ink, keys, ground), ground)).toBeGreaterThan(4.5);
    }
  });
  it("is one only where the engine can blur the page behind it, whose place it is told", () => {
    boxes.set(".menu", [10, 12, 200, 100]);
    expect(show(some(), { blurs: true }).sent).toEqual([{ do: "glassPanels", at: [[10, 12, 200, 100]], corners: [10] }]);
    expect(document.querySelector(".menu.glass")).not.toBeNull();
    unmount(app!); app = undefined;
    expect(show(some()).sent).toEqual([]);
    expect(document.querySelector(".menu.glass")).toBeNull();
  });
});

describe("in the window", () => {
  const w = theWindow();
  it("a container's dot is a plain disc of 9, a tile colour's has its edge [SidebarMenus.containerDot]", () => {
    w.retell((s) => ({ ...s, spaces: s.spaces.map((p) => ({ ...p, containers: { list: [{ id: "c1", name: "Work", color: "#FF9F00" }] } })) }));
    w.menu(w.row(w.now.spaces[0]!.today[0]!.title));
    w.choose("Move to Container");
    const dot = document.querySelector(".under .dot")!;
    expect(dot.classList.contains("ringed")).toBe(false);
    expect(css("Menu.svelte", ".dot")).toContain("width: 9px; height: 9px; margin: 0 7.5px 0 1.5px;");
    expect(css("Menu.svelte", ".dot.ringed")).toContain("width: 12px; height: 12px;");
  });
  it("fades in front of the page, which has its clicks and its keys back at once", () => {
    w.menu(w.row(w.now.spaces[0]!.today[0]!.title));
    window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
    w.sent.length = 0;
    w.close();
    expect(w.sent.filter((c) => c.do === "notice" || c.do === "overlay")).toEqual([{ do: "notice", at: [[0, 0, 0, 0]] }, { do: "overlay", on: false }]);
  });
});
