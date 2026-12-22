// Two fingers, a sideways wheel and a mouse's side buttons over the sidebar. The numbers are CraCore's (DesktopSwipeTests).
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { Wheel, landing, librarySpeed, libraryTarget, lines, overscroll, pages, plus, plusSpring, revealed, settling, settlingSpeed, speed, turn, underAlpha } from "../src/swipe";
import samples from "./swipe-samples.json";
import { theWindow } from "./window";

describe("a swipe's numbers", () => {
  const near = (a: number | undefined, b: unknown) => (b === null ? expect(a).toBeUndefined() : expect(a).toBeCloseTo(b as number, 4));
  it("are CraCore's", () => {
    for (const [x, v, t, at, fast] of samples.settle) { near(settling(x!, v!, t!), at); near(settlingSpeed(x!, v!, t!), fast); }
    for (const [travel, at] of samples.pages) near(pages(travel!, 328), at);
    near(speed(38, 0.024, 328), samples.speed[0]); near(speed(38, 0.002, 328), samples.speed[1]);
    for (const [at, v, lo, hi, step] of samples.landing) expect(landing(at!, v!, lo!, hi!) || 0).toBe(step);
    for (const [from, travel, r] of samples.reveal as (number | null)[][]) near(revealed(from!, travel!, 405), r);
    near(librarySpeed([[0, 4], [0.008, 9], [0.016, 14], [0.024, 11]].map(([time, dx]) => ({ time: time!, dx: dx! }))), samples.librarySpeed);
    for (const [r, v, to] of samples.libraryTarget) expect(libraryTarget(r!, v!)).toBe(to);
    for (const [r, alpha] of samples.under) near(underAlpha(r!), alpha);
    for (const [travel, over] of samples.overscroll) near(overscroll(travel!, 328), over);
    for (const [v, x, alpha, bulge, wash] of samples.plus) { const at = plus(v!, 0); near(at.x, x); near(at.alpha, alpha); near(at.bulge, bulge); near(at.wash, wash); }
    for (const [pull, ring, full] of samples.ring) { const at = plus(1, pull!); near(at.ring, ring); expect(at.full ? 1 : 0).toBe(full); }
    for (const [dt, value, velocity] of samples.plusSpring) { const s = plusSpring([1, 0], 0, dt!); near(s[0], value); near(s[1], velocity); }
    const wheel = new Wheel();
    for (const [dx, time, step] of samples.wheel) expect(wheel.step(dx!, time!)).toBe(step);
    for (const [dx, dy, shift, by] of samples.lines as [number, number, boolean, number | null][]) near(lines(dx, dy, shift), by);
    for (const [step, index, count, inside, allowed, to] of samples.turn as [number, number, number, boolean, boolean, number | string | null][]) expect(turn(step, index, count, inside, allowed) ?? null).toBe(to);
  });
});

describe("over the sidebar", () => {
  const w = theWindow();
  let clock = 1000;
  /** Two fingers move by so much, every 8 ms; the content follows them. */
  function fingers(dx: number, steps = 1, dy = 0, on: Element = document.querySelector("section:not([inert]) nav")!) {
    let taken = false;
    for (let i = 0; i < steps; i++) taken = w.fire(on, "wheel", {}, { deltaX: -dx, deltaY: -dy, deltaMode: 0, wheelDeltaX: dx, wheelDeltaY: dy, timeStamp: (clock += 8) }).defaultPrevented;
    return taken;
  }
  const still = () => vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout", "performance"] });
  const lift = () => { vi.advanceTimersByTime(150); flushSync(); clock += 1000; };
  const swipe = (dx: number, steps: number, dy = 0, on?: Element) => { still(); try { const taken = fingers(dx, steps, dy, on); lift(); return taken; } finally { vi.useRealTimers(); } };
  const open = () => w.now.spaces.findIndex((s) => s.id === w.now.focusedSpace);
  const strip = () => [...document.querySelectorAll<HTMLElement>("section")].map((s) => s.style.translate);

  it("brings the next space, and the one before; a short and slow one goes home", () => {
    expect(swipe(-20, 12)).toBe(true);
    expect(open()).toBe(1);
    expect(strip()).toEqual([""]);
    swipe(20, 12);
    expect(open()).toBe(0);
    swipe(-1, 30);
    expect(open()).toBe(0);
    expect(w.sent.filter((c) => c.do === "focusSpace")).toHaveLength(2);
  });
  it("shows both spaces side by side under the fingers, and the ground of the one it heads to", () => {
    fingers(-8, 21);
    const [here, next] = strip().map(parseFloat), half = 168 * 0.5, width = w.now.sidebarWidth!;
    expect(here).toBeCloseTo(-half, 0);
    expect(next).toBeCloseTo(width - half, 0);
    expect([...document.querySelectorAll("section")].map((s) => s.inert)).toEqual([false, true]);
    expect(Number([...document.querySelectorAll<HTMLElement>(".grounds .ground")].at(-1)!.style.opacity)).toBeCloseTo(half / width, 2);
  });
  it("follows a finger on the screen the same way, not a mouse", () => {
    const at = (type: string, dx: number, pointerType = "touch", target: Element = document.querySelector("section:not([inert]) nav")!) => {
      const event = new MouseEvent(type, { bubbles: true, cancelable: true, clientX: 300 + dx, clientY: 200 });
      for (const [k, v] of Object.entries({ pointerType, pointerId: 7, isPrimary: true, timeStamp: (clock += 8) })) Object.defineProperty(event, k, { value: v });
      target.dispatchEvent(event);
      flushSync();
    };
    const drag = (pointerType: string, by: number) => { at("pointerdown", 0, pointerType); for (let i = 1; i <= 12; i++) at("pointermove", by * i, pointerType); at("pointerup", by * 12, pointerType); };
    Object.assign(HTMLElement.prototype, { setPointerCapture() {}, hasPointerCapture: () => true });
    drag("mouse", -20);
    expect(open()).toBe(0);
    drag("touch", -20);
    expect(open()).toBe(1);
    drag("touch", 20);
    expect(open()).toBe(0);
  });
  it("goes on from a new tab's page, whose field is ready", () => {
    for (const c of [{ do: "openSettings", title: "general" }, { do: "setSetting", title: "newTabOpens", url: "homePage" }, { do: "closeSettings" }, { do: "perform", title: "newTab" }] as const) w.tell(c);
    expect(w.now.home?.searching).toBe(true);
    swipe(-20, 12);
    expect(open()).toBe(1);
  });
  it("leaves up and down to the list", () => {
    expect(swipe(-4, 12, -20)).toBe(false);
    expect(open()).toBe(0);
  });
  it("pulls the Library in before the first space, and pushes it out again", () => {
    swipe(30, 12);
    expect(w.now.library).toBeTruthy();
    swipe(-30, 12, 0, document.querySelector("aside[aria-label=Library]")!);
    expect(w.now.library).toBeUndefined();
    expect(open()).toBe(0);
    swipe(0.5, 40); // too slow, and too short
    expect(w.now.library).toBeUndefined();
  });
  it("makes a space past the last one, once its ring has been full", () => {
    const last = w.now.spaces.at(-1)!;
    document.querySelector<HTMLElement>(`[data-icon="dock ${last.id}"]`)!.click();
    flushSync();
    const ring = () => document.querySelector(".plus svg");
    still();
    try {
      fingers(-30, 6);
      expect(ring()!.classList).not.toContain("full");
      lift();
      expect(w.now.makingSpace).toBe(false);
      fingers(-30, 20);
      expect(ring()!.classList).toContain("full");
      vi.advanceTimersByTime(90);
      fingers(-1);
      vi.advanceTimersByTime(90);
      lift();
    } finally { vi.useRealTimers(); }
    expect(w.last("perform")).toEqual({ do: "perform", title: "newSpace" });
    expect(ring()).toBeNull();
  });
  it("turns with a sideways wheel, or Shift and the wheel, one page a flick", () => {
    const notch = (x: number, y: number, shiftKey = false) => w.fire(document.querySelector("nav")!, "wheel", { shiftKey }, { deltaX: -x, deltaY: -y, deltaMode: 0, wheelDeltaX: x, wheelDeltaY: y, timeStamp: (clock += 100) }).defaultPrevented;
    expect(notch(-120, 0)).toBe(true);
    expect(open()).toBe(1);
    expect(notch(-120, 0)).toBe(true); // too soon
    expect(open()).toBe(1);
    clock += 300;
    notch(0, 120, true);
    expect(open()).toBe(0);
    expect(notch(0, -120)).toBe(false);
    clock += 300;
    notch(120, 0);
    expect(w.now.library).toBeTruthy();
    clock += 300;
    notch(-120, 0);
    expect(w.now.library).toBeUndefined();
  });
  it("stays put with Swipe between spaces off", () => {
    w.retell((s) => ({ ...s, swipeOff: true }));
    expect(swipe(-20, 12)).toBe(false);
    expect(w.last("focusSpace")).toBeUndefined();
  });
  it("turns with a mouse's side buttons", () => {
    const side = (button: number) => w.fire(document.querySelector("section:not([inert]) nav")!, "mouseup", { button });
    side(4);
    expect(open()).toBe(1);
    side(3);
    expect(open()).toBe(0);
    side(3);
    expect(w.now.library).toBeTruthy();
  });
});
