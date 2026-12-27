import { describe, expect, it } from "vitest";
import { readFileSync } from "node:fs";
import { core, css, mac, number } from "./mac";

describe("Settings ▸ Shortcuts [ShortcutKeyCap]", () => {
  it("a menu over a page that can't be blurred shows none of its words", () => {
    expect(css("Menu.svelte", ".menu")).toContain("--fill: light-dark(rgb(246 246 246), rgb(40 40 42));");
  });
  it("has the Mac's big keys, its rule and its way to the basics", () => {
    const pane = mac("Settings/ShortcutsPane"), of = (s: string) => css("Settings.svelte", s);
    expect(pane).toContain(".frame(width: 64, height: 64)");
    expect(of(".cap")).toContain("min-width: 64px; height: 64px;");
    expect(of(".cap")).toContain("border-radius: 12px;");
    expect(of(".cap::before")).toContain("inset: 4px 4px 8px; border-radius: 9px;");
    expect(of(".line + .line::before")).toContain("left: 24px; right: 24px;");
    expect(of(".basics")).toContain("height: 36px;");
  });
  it("a chip being recorded sends out Arc's ring [ShortcutChipRipple]", () => {
    const m = core("ShortcutChipRipple"), file = readFileSync("src/Settings.svelte", "utf8"), n = (name: string) => number(m, name);
    expect(file).toContain(`animation: ring ${n("period")}s ${n("wait")}s infinite;`);
    expect(file).toContain(`opacity: ${n("strength")}; animation-timing-function`);
    expect(file).toContain(`${Math.round((n("duration") / n("period")) * 1e5) / 1e3}%, 100% { inset: ${-1 - n("reach")}px;`);
  });
});

describe("Reader's menu [ReaderSettingsController]", () => {
  it("each choice's name is in its middle", () => expect(css("Reader.svelte", ".segments button")).toContain("text-align: center;"));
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
  it("site controls: what brightens eases, and a boost's name makes room for its chevron [SiteRowTitle]", () => {
    const m = core("SiteRowTitle"), of = (selector: string) => css("SiteControls.svelte", selector), time = number(core("SiteControlCenterMotion"), "duration");
    expect(of(".tile, .edit, .secure, .more")).toBe(`transition: background ${time}s ease-in-out, opacity ${time}s ease-in-out;`);
    expect(of(".boost .text")).toContain(`width: ${number(m, "restWidth")}px;`);
    expect(of(".boost:has(.edit):hover .text")).toBe(`width: ${number(m, "hoverWidth")}px;`);
  });
  it("a setting's name keeps to its line", () => expect(css("SiteControls.svelte", ".switch > span")).toContain("text-overflow: ellipsis; white-space: nowrap;"));
  it("the theme editor's Auto, Light and Dark [toggleHoverGlyphScale]", () => {
    expect(css("ThemeEditor.svelte", ".appearance button:not(.on):hover svg")).toBe(`scale: ${number(core("SpaceStyleControls"), "toggleHoverGlyphScale")};`);
  });
});

describe("the sidebar's buttons and names", () => {
  const app = readFileSync("src/app.css", "utf8"), of = (selector: string) => app.split("\n").find((l) => l.startsWith(`${selector} {`)) ?? "";
  it("the foot's too, the glyph nearly opaque over their own colour", () => {
    const w = readFileSync("src/Sidebar.svelte", "utf8"), foot = w.slice(w.indexOf("<footer>"), w.indexOf("</footer>"));
    expect([...foot.matchAll(/<button class=(?:"|\{\[")side ?([\w ]*)/g)].map((m) => m[1]!.split(" ")[0])).toEqual(["presses", "presses", "presses"]);
    expect(css("Sidebar.svelte", ".side.presses:active")).toContain(`rgb(0 0 0 / ${number(core("SidebarButtonPress"), "heldGlyphOpacity")})`);
  });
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

describe("a space's tooltip", () => {
  it("has the profile's face: a disc, two tall eyes and a wide smile [ArcTooltip.drawFace]", () => {
    const face = mac("ArcTooltip"), ours = readFileSync("src/Tips.svelte", "utf8");
    expect(face).toContain("for x in [4.5, 8.0]");
    expect(face).toContain("NSSize(width: 1.5 * k, height: 4 * k)");
    expect(ours).toContain('{#each [4.5, 8] as x (x)}<rect {x} y="3" width="1.5" height="4" rx="0.75" />');
    // Its quadratic, by its control point.
    expect(face).toContain("at(4.1, 9.6)");
    expect(face).toContain("control point (7, 11.2)");
    expect(ours).toContain('d="M4.100 9.600Q7 11.200 9.900 9.600"');
    expect(ours).toContain('stroke-width="1.350"');
  });
});
