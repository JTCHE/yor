import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import { css, core, number } from "./mac";
import { theWindow } from "./window";

const layout = core("SidebarHeaderLayout");

describe("a narrow sidebar's ••• [SidebarMoreMenu]", () => {
  const w = theWindow();
  const at = (label: string) => document.querySelector<HTMLElement>(`header [aria-label="${label}"]`);
  const narrow = (more: object = {}) => w.retell((s) => ({ ...s, sidebarWidth: 200, navigationInBar: undefined, caption: undefined, tipKeys: { reload: "Ctrl+R", toggleSidebar: "Ctrl+S" }, ...more }));
  const menu = () => document.querySelector<HTMLElement>(".overflowed")!;
  const rows = () => [...menu().querySelectorAll("button")].map((b) => b.textContent!.trim());
  const open = () => { at("More options")!.click(); flushSync(); };

  it("takes the place of Reload and of the toggle under 212 px, and leaves it there with the arrows in the page's bar", () => {
    const buttons = () => ["Hide Sidebar", "Back", "Forward", "Reload", "More options"].filter(at);
    const below = number(layout, "narrowBelow");
    narrow({ sidebarWidth: below });
    expect(buttons()).toEqual(["Hide Sidebar", "Back", "Forward", "Reload"]);
    narrow({ sidebarWidth: below - 1 });
    expect(buttons()).toEqual(["Back", "Forward", "More options"]);
    narrow({ navigationInBar: true });
    expect(buttons()).toEqual(["Hide Sidebar"]);
    expect(at("Hide Sidebar")!.classList.contains("small")).toBe(true);
    expect(css("Navigation.svelte", ".narrow button")).toContain("width: 28px; height: 28px;");
    // 6 px of the header's, less 2.
    expect(6 - 2).toBe(number(layout, "narrowEdgeInset"));
    expect(css("Navigation.svelte", ".narrow")).toContain("gap: 0; margin-right: -2px;");
  });
  it("has Reload and Toggle Sidebar with their keys, the first lit, and is a ✕ while open", () => {
    narrow(); open();
    expect(rows()).toEqual(["ReloadCtrl+R", "Toggle SidebarCtrl+S"]);
    expect([...menu().querySelectorAll("button")].map((b) => b.classList.contains("lit"))).toEqual([true, false]);
    expect(at("More options")!.getAttribute("aria-expanded")).toBe("true");
    expect(at("More options")!.querySelector("circle")).toBeNull();
    menu().querySelectorAll("button")[1]!.click(); flushSync();
    expect(w.last("perform")).toEqual({ do: "perform", title: "toggleSidebar" });
    expect(menu()).toBeNull();
    expect(at("More options")!.querySelectorAll("circle").length).toBe(3);
  });
  it("has a developer's two commands more, dimmed without a page", () => {
    narrow({ refreshMenu: true }); open();
    expect(rows().map((r) => r.replace(/Ctrl.*/, ""))).toEqual(["Reload", "Force Reload", "Clear Cookies", "Toggle Sidebar"]);
    w.key("Escape", 27, {}, menu());
    expect(menu()).toBeNull();
    w.retell((s) => ({ ...s, refreshMenu: undefined, spaces: s.spaces.map((p) => ({ ...p, selectedTab: undefined })) }));
    open();
    expect([...menu().querySelectorAll("button")].map((b) => [b.disabled, b.classList.contains("lit")])).toEqual([[true, false], [false, true]]);
  });
  it("is the Mac's size, its arrow's tip 10 px under the button's middle", () => {
    narrow(); open();
    expect([menu().style.width, menu().style.top, menu().style.padding]).toEqual([`${number(layout, "width")}px`, `${number(layout, "arrowGap") + number(layout, "arrowHeight")}px`, `${number(layout, "inset")}px`]);
    expect(menu().querySelector("button")!.style.height).toBe(`${number(layout, "rowHeight")}px`);
    expect(menu().querySelector<HTMLElement>(".glyph")!.style.left).toBe(`${number(layout, "iconCentre") - number(layout, "inset")}px`);
    expect(menu().querySelector<HTMLElement>(".name")!.style.left).toBe(`${number(layout, "titleX") - number(layout, "inset")}px`);
    expect(menu().querySelector<HTMLElement>("kbd")!.style.right).toBe(`${number(layout, "shortcutTrailing") - number(layout, "inset")}px`);
    expect(css("MoreMenu.svelte", ".overflowed")).toContain(`border-radius: ${number(layout, "cornerRadius")}px`);
    expect(css("MoreMenu.svelte", "button")).toContain(`border-radius: ${number(layout, "highlightRadius")}px`);
  });
});
