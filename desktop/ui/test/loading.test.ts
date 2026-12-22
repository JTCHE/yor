import { flushSync, mount, unmount } from "svelte";
import { fromStore, writable } from "svelte/store";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import LoadingBar from "../src/LoadingBar.svelte";

let shown: Record<string, unknown> | undefined;
beforeEach(() => { vi.useFakeTimers(); vi.setSystemTime(100_000); });
afterEach(() => { if (shown) void unmount(shown); shown = undefined; document.body.innerHTML = ""; vi.useRealTimers(); });
const show = (props: { since?: number; tab?: string; dark: boolean }) => { shown = mount(LoadingBar, { target: document.body, props: { left: 240, right: 10, ...props } }) as Record<string, unknown>; flushSync(); return document.querySelector<HTMLElement>("[role=progressbar]")!; };

describe("the loading bar", () => {
  it("pulses, then widens three seconds into the load", () => {
    const bar = show({ since: 100_000, tab: "a", dark: true });
    expect(bar.dataset.phase).toBe("waiting");
    vi.advanceTimersByTime(2900); flushSync();
    expect(bar.dataset.phase).toBe("waiting");
    vi.advanceTimersByTime(200); flushSync();
    expect(bar.dataset.phase).toBe("loading");
  });
  it("keeps still behind another window to save power, and moves again in front", () => {
    const running = new Set<object>(), was = Element.prototype.animate, all = Element.prototype.getAnimations;
    Element.prototype.animate = function () { const a = { cancel: () => running.delete(a) }; running.add(a); return a as unknown as Animation; };
    Element.prototype.getAnimations = function () { return [...running] as Animation[]; };
    const saves = writable(false), still = fromStore(saves);
    const props = { since: 100_000, tab: "a", dark: true, left: 0, right: 0, get still() { return still.current; } };
    try {
      shown = mount(LoadingBar, { target: document.body, props }) as Record<string, unknown>; flushSync();
      expect(running.size).toBe(1);
      saves.set(true); flushSync();
      expect(running.size).toBe(0);
      expect(document.querySelector<HTMLElement>(".track")!.style.opacity).toBe("1");
      vi.advanceTimersByTime(3100); flushSync();
      expect([running.size, document.querySelector<HTMLElement>(".loading")!.dataset.phase]).toEqual([0, "loading"]);
      saves.set(false); flushSync();
      expect(running.size).toBe(1);
    } finally { Element.prototype.animate = was; Element.prototype.getAnimations = all; }
  });
  it("comes to a tab as far along as its load is, and is nowhere without one", () => {
    expect(show({ since: 95_000, tab: "a", dark: true }).dataset.phase).toBe("loading");
    void unmount(shown!); document.body.innerHTML = "";
    const bar = show({ tab: "a", dark: false });
    expect([bar.dataset.phase, bar.getAttribute("aria-hidden"), bar.style.getPropertyValue("--ink")]).toEqual(["hidden", "true", "#000"]);
  });
});
