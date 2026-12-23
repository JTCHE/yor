import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { core, css, mac, number } from "./mac";

describe("Settings ▸ Shortcuts [ShortcutKeyCap]", () => {
  it("has the Mac's big keys, its rule and its way to the basics", () => {
    const pane = mac("Settings/ShortcutsPane"), of = (s: string) => css("Settings.svelte", s);
    expect(pane).toContain(".frame(width: 64, height: 64)");
    expect(of(".cap")).toContain("min-width: 64px; height: 64px;");
    expect(of(".cap")).toContain("border-radius: 12px;");
    expect(of(".cap::before")).toContain("inset: 4px 4px 8px; border-radius: 9px;");
    expect(of(".line + .line::before")).toContain("left: 24px; right: 24px;");
    expect(of(".basics")).toContain("height: 36px;");
  });
});

describe("under the pointer, as the Mac measured Arc", () => {
  it("site controls: the row's circle grows, the foot's buttons give, the badge lets through [SiteControlCenterMotion]", () => {
    const m = core("SiteControlCenterMotion"), of = (selector: string) => css("SiteControls.svelte", selector);
    expect(of(".switch:hover i, .boost:hover i")).toBe(`scale: ${number(m, "circleHoverScale")};`);
    expect(of(".switch:hover")).toBe("");
    expect(of(".more:hover, button.secure:hover")).toBe(`scale: ${number(m, "footerHoverScale")};`);
    expect(of(".more:active, button.secure:active")).toContain(`scale: ${number(m, "footerPressedScale")};`);
    expect(of(".pin")).toContain(`rgb(0 0 0 / ${number(m, "badgeOpacity")}), rgb(255 255 255 / ${number(m, "badgeOpacity")})`);
  });
  it("a setting's name keeps to its line", () => expect(css("SiteControls.svelte", ".switch > span")).toContain("text-overflow: ellipsis; white-space: nowrap;"));
  it("the theme editor's Auto, Light and Dark [toggleHoverGlyphScale]", () => {
    expect(css("ThemeEditor.svelte", ".appearance button:not(.on):hover svg")).toBe(`scale: ${number(core("SpaceStyleControls"), "toggleHoverGlyphScale")};`);
  });
});

describe("the sidebar's buttons and names", () => {
  const app = readFileSync("src/app.css", "utf8"), of = (selector: string) => app.split("\n").find((l) => l.startsWith(`${selector} {`)) ?? "";
  it("give while they are held, Back and Forward the way they point [SidebarButtonPress]", () => {
    const press = core("SidebarButtonPress");
    expect(of(".presses:active::before")).toContain(`scale: ${number(press, "fillScale")};`);
    expect(of(".presses:active")).toContain(`rgb(0 0 0 / ${number(press, "heldGlyphOpacity")})`);
    expect(of(".presses::before")).toContain(`scale ${number(press, "duration")}s`);
    expect(of(".presses.back:active > svg")).toContain(`translate: ${press.match(/case \.back: (-?[\d.]+)/)![1]}px 0`);
    expect(of(".presses.forward:active > svg")).toContain(`translate: ${press.match(/case \.forward: ([\d.]+)/)![1]}px 0`);
  });
  it("a name being changed is selected in the row's own ink", () => {
    expect(mac("Sidebar/List/SidebarRowViews")).toContain("[.backgroundColor: ink.withAlphaComponent(0.2), .foregroundColor: ink]");
    expect(css("Rename.svelte", "input::selection")).toBe("color: inherit; background: color-mix(in srgb, currentColor 20%, transparent);");
  });
});
