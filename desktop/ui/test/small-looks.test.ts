import { describe, expect, it } from "vitest";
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
  it("the theme editor's Auto, Light and Dark [toggleHoverGlyphScale]", () => {
    expect(css("ThemeEditor.svelte", ".appearance button:not(.on):hover svg")).toBe(`scale: ${number(core("SpaceStyleControls"), "toggleHoverGlyphScale")};`);
  });
});
