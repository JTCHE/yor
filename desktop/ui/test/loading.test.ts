import { flushSync, mount, unmount } from "svelte";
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
  it("comes to a tab as far along as its load is, and is nowhere without one", () => {
    expect(show({ since: 95_000, tab: "a", dark: true }).dataset.phase).toBe("loading");
    void unmount(shown!); document.body.innerHTML = "";
    const bar = show({ tab: "a", dark: false });
    expect([bar.dataset.phase, bar.getAttribute("aria-hidden"), bar.style.getPropertyValue("--ink")]).toEqual(["hidden", "true", "#000"]);
  });
});
