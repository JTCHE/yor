// The desktop through the window, and the page through what is held over it (Ideas #366). The colours are CraCore's (DesktopGlassTests).
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { groundOf } from "../src/glass";
import type { Palette, ShellState, ThemeEditorState, WindowTold } from "../src/host";
import { css, mac } from "./mac";
import { inSpace, theWindow } from "./window";

const told = (more: Partial<WindowTold> = {}): WindowTold => ({ active: true, maximized: false, hovered: "", pressed: "", ...more });
const glass = { blurred: "blue", sharp: "teal", resting: "gray" };

describe("the ground of a window", () => {
  const palette = { ground: "red", glass } as Palette, theme = { ground: "red", glass: { blurred: "blue", resting: "gray" } } as Palette;
  it.each([
    ["on a desktop that blurs", palette, told({ behind: "blurred" }), "blue", true],
    ["on one that only shows", palette, told({ behind: "sharp" }), "teal", true],
    ["where nothing shows", palette, told({ behind: "opaque" }), "red", false],
    ["in an engine that says nothing", palette, told(), "red", false],
    ["of a window behind another", palette, told({ behind: "blurred", active: false }), "gray", false],
    ["of a theme that is see-through by itself", theme, told({ behind: "blurred" }), "blue", true],
    ["of such a theme on a desktop that blurs nothing", theme, told({ behind: "sharp" }), "red", false],
    ["of such a theme there, behind another", theme, told({ behind: "sharp", active: false }), "gray", false],
    ["of a theme that hides the desktop, behind another", { ground: "red", resting: "pink" } as Palette, told({ active: false }), "pink", false],
    ["of any other theme", { ground: "red" } as Palette, told({ behind: "blurred" }), "red", false],
  ])("%s", (_, palette, told, css, clear) => { expect(groundOf(palette, told)).toEqual({ css, clear }); });
});

describe("the window", () => {
  const w = theWindow();
  const see = (s: ShellState) => inSpace({ ...s, focusedSpace: s.spaces[0]!.id }, { palette: { ...s.spaces[0]!.palette, dark: true, ground: "red", grain: undefined, glass } });
  const ground = () => document.querySelector<HTMLElement>(".grounds .ground")!.style.background;
  it("lets the desktop through while it is in front, and tells the engine", () => {
    w.retell(see);
    expect(ground()).toBe("red");
    w.place(told({ behind: "blurred" }));
    expect(ground()).toBe("blue");
    expect(w.last("glass")).toEqual({ do: "glass", on: true, dark: true });
    w.place(told({ behind: "blurred", active: false }));
    expect(ground()).toBe("gray");
    expect(w.last("glass")).toEqual({ do: "glass", on: false, dark: false });
  });
  it("greys the glyphs of its top while another is in front, in a light space", () => {
    const tell = w.retell((s) => inSpace({ ...s, focusedSpace: s.spaces[0]!.id }, { palette: { ...s.spaces[0]!.palette, dark: false } })), ink = () => document.querySelector<HTMLElement>(".window")!.style.getPropertyValue("--topInk");
    expect(mac("Sidebar/List/SidebarRowViews")).toContain("withAlphaComponent(enabled && active ? 0.59 : 0.24)");
    expect(ink()).toBe("rgb(0 0 0 / 0.59)");
    w.place(told({ active: false }));
    expect(ink()).toBe("rgb(0 0 0 / 0.24)");
    tell(inSpace(w.now, { palette: { ...w.now.spaces[0]!.palette, dark: true } }));
    expect(ink()).toBe("");
    expect(css("Navigation.svelte", "button:disabled")).toContain("var(--topOff");
  });
  it("asks for nothing on a desktop that shows nothing", () => {
    w.retell(see);
    w.place(told({ behind: "opaque" }));
    expect(w.last("glass")).toBeUndefined();
  });
  const floating = { placed: false, edge: 0.3, spring: [1134, 54, 9.1], margin: 5, corner: 12 };
  it("makes the sidebar held out a glass over the page once it is there", async () => {
    const tell = w.retell((s) => ({ ...see(s), sidebar: false, sidebarWidth: 264 }));
    w.place(told({ behind: "opaque", blurs: true }));
    tell({ ...w.now, floating });
    await vi.waitFor(() => { flushSync(); expect(document.querySelector("aside .ground.clear")).not.toBeNull(); });
    expect(document.querySelector<HTMLElement>("aside .ground.glass")!.style.background).toBe("blue");
    expect(w.last("glassPanels")).toMatchObject({ at: [[0, 0, 0, 0]], corners: [12] });
    tell({ ...w.now, floating: undefined });
    expect(w.last("glassPanels")).toEqual({ do: "glassPanels", at: [], corners: [] });
  });
  it("keeps it opaque where the page can't be blurred, or nobody asked for glass", async () => {
    const tell = w.retell((s) => ({ ...see(s), sidebar: false, sidebarWidth: 264 }));
    tell({ ...w.now, floating });
    await new Promise((r) => setTimeout(r, 20));
    flushSync();
    expect(document.querySelector("aside .ground.glass, aside .ground.clear")).toBeNull();
    expect(w.last("glassPanels")).toBeUndefined();
  });
  it("shows the page's blur under the theme's card [ThemeEditorCard]", async () => {
    const theme: ThemeEditorState = { light: false, knobs: [], hex: "", canAdd: false, canRemove: false, appearance: "auto", page: 0, pages: [[["#112233"]]], controls: true, intensity: 0.5, wave: 0, thumb: [10, 20], noise: 0, lit: [] };
    const tell = w.retell(see);
    w.place(told({ blurs: true }));
    tell({ ...w.now, theme });
    await vi.waitFor(() => { flushSync(); expect(document.querySelector(".card .tint.thin")).not.toBeNull(); });
    expect(document.querySelector(".card .hud")).not.toBeNull();
    expect(w.last("glassPanels")).toMatchObject({ corners: [22] });
  });
});
