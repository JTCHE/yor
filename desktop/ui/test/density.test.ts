import { flushSync, mount, unmount } from "svelte";
import { expect, it, vi } from "vitest";
// Before what listens.
const heard = vi.hoisted(() => {
  const heard: (() => void)[] = [];
  Object.assign(globalThis, { devicePixelRatio: 1, matchMedia: () => ({ matches: false, addEventListener: (_: string, run: () => void) => heard.push(run), removeEventListener: () => {} }) });
  return heard;
});
import RailIcon from "../src/RailIcon.svelte";
import { rail } from "../src/library";

it("draws again on another screen, in its pixels", () => {
  const shown = mount(RailIcon, { target: document.body, props: { name: Object.keys(rail.icons)[0] as keyof typeof rail.icons, selected: false, lines: "#000", inside: "#fff" } });
  flushSync();
  const canvas = document.querySelector("canvas")!, before = canvas.width;
  // The window goes to a screen at 150 %, then to one at 200 %.
  for (const scale of [1.5, 2]) {
    globalThis.devicePixelRatio = scale;
    heard.splice(0).forEach((run) => run());
    flushSync();
    expect(canvas.width).toBe(Math.round(before * scale));
  }
  void unmount(shown);
});
