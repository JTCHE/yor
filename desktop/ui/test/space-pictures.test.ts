// A space's own picture tints itself [SpaceIconTint]: of one colour it is in the theme's ink, of several it has its colours while its
// space is open and two shades of the ink while it isn't.
import { flushSync, mount, unmount } from "svelte";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import IconPicker from "../src/IconPicker.svelte";
import SpaceIcon from "../src/SpaceIcon.svelte";
import { strengths, tints } from "../src/picture";
import { core, css, number } from "./mac";
import { theWindow } from "./window";

/** What a canvas gives for a red and white flag with a clear corner. */
const flag = [216, 0, 39, 255, 255, 255, 255, 255, 0, 0, 0, 0];

describe("two shades of the ink", () => {
  it("are as strong as CraCore's: what stands out most from the theme has it whole", () => {
    expect([core("SpaceIconTint").includes("faintest = 0.34"), core("SpaceIconTint").includes("minimumAlpha: UInt8 = 26")]).toEqual([true, true]);
    // SpaceIconTintTests.twoShadesKeepAFlagsBandsApart and the ones after it.
    expect([...strengths(flag, false)]).toEqual([255, 87, 0]);
    expect([...strengths(flag, true)]).toEqual([87, 255, 0]);
    const blues = [...strengths([40, 60, 200, 255, 60, 80, 220, 255, 60, 80, 220, 128], true)];
    expect(blues.slice(0, 2)).toEqual([87, 255]);
    expect(blues[2]).toBeGreaterThanOrEqual(120);
    expect(blues[2]).toBeLessThanOrEqual(128);
    expect([...strengths([0, 0, 0, 0], true)]).toEqual([0]);
  });
});

describe("a space's picture", () => {
  const w = theWindow();
  beforeEach(() => { tints.set("ONE", { one: true, light: "", dark: "" }); tints.set("FLAG", { one: false, light: "url(light)", dark: "url(dark)" }); });
  let shown: Record<string, unknown> | undefined;
  afterEach(() => { if (shown) unmount(shown); shown = undefined; tints.clear(); });
  const icon = (image: string, tinted?: boolean) => {
    if (shown) unmount(shown);
    shown = mount(SpaceIcon, { target: document.body, props: { icon: { emoji: "", image, tinted }, size: 13 } });
    flushSync();
    return document.body.lastElementChild!.className;
  };
  it("says itself whether it takes the ink, whatever was switched on it before", () => {
    expect([icon("ONE"), icon("ONE", true)].map((c) => c.includes("tinted"))).toEqual([true, true]);
    expect([icon("FLAG"), icon("FLAG", true)].map((c) => c.includes("tinted"))).toEqual([false, false]);
    expect([icon("UNREAD"), icon("UNREAD", true)].map((c) => c.includes("tinted")), "until it is read").toEqual([false, true]);
  });
  it("of several colours is in two shades at the sidebar's foot while its space is closed, and fades", () => {
    const foot = () => [...document.querySelectorAll("footer .space i")].map((e) => [e.classList.contains("shut"), (e as HTMLElement).style.getPropertyValue("--shades")]);
    const dark = w.now.spaces[0]!.palette.dark ? "url(dark)" : "url(light)";
    const tell = w.retell((s) => ({ ...s, spaces: s.spaces.map((x, i) => (i < 2 ? { ...x, emoji: "", symbol: undefined, image: "FLAG" } : x)) }));
    expect(foot()).toEqual([[false, dark], [true, dark]]);
    tell({ ...w.now, spaces: w.now.spaces.map((x, i) => (i ? x : { ...x, image: "ONE" })) });
    expect(foot().map(([shut]) => shut)).toEqual([false, true]);
    expect(css("SpaceIcon.svelte", "i.two::before, i.two::after")).toContain(`transition: opacity ${number(core("SidebarHoverTiming"), "spaceDock")}s cubic-bezier(0.25, 0.1, 0.25, 1)`);
  });
  it("has no switch in the picker, which says how it is drawn", () => {
    const picker = (image: string) => {
      const app = mount(IconPicker, { target: document.body, props: { id: "s", icon: { emoji: "", image }, kind: "space", x: 200, y: 200, up: false, send() {}, close() {} } });
      flushSync();
      const said = [document.querySelectorAll(".popover input[type=checkbox]").length, document.querySelector(".popover .image p")!.textContent];
      unmount(app);
      return said;
    };
    expect(picker("ONE")).toEqual([0, "Drawn in the theme's colour, as the symbols are."]);
    expect(picker("FLAG")).toEqual([0, "Shown in full colour when the space is open, in the theme's colour when it isn't."]);
  });
});
