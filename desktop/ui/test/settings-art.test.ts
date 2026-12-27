// Settings' pictures, tiles and introductions, next to the Mac's.
import { readdirSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { SettingRow } from "../src/host";
import { draw, names } from "../src/settingsArt";
import { core, mac } from "./mac";
import { theWindow } from "./window";

describe("Settings' pictures", () => {
  const w = theWindow();
  const page = (id: string, sections: object[]) => w.retell((s) => ({ ...s, settings: { page: id, tab: "browsing", tabs: [{ id: "browsing", title: "Browsing", first: id, pages: [{ id, title: id }] }], sections } as never }));
  const row = (id: string, more: Partial<SettingRow> = {}): SettingRow => ({ id, title: id, detail: "", value: "on", ...more }) as SettingRow;
  it("draws every setting the Mac draws and Yor has", () => {
    const folder = ["../../Sources", "/Sources"].flatMap((r) => { try { return readdirSync(`${r}/Cra/UI/Settings/Pictures`); } catch { return []; } });
    const drawn = folder.filter((f) => f.endsWith("Pictures.swift")).flatMap((f) => [...mac(`Settings/Pictures/${f.slice(0, -6)}`).matchAll(/static (?:var|func) (\w+)[^\n]*some View/g)].map((m) => m[1]!));
    const has = new Set([...core("DesktopSettings").matchAll(/"(\w+)"/g)].map((m) => m[1]!));
    expect(drawn.length).toBeGreaterThan(60);
    expect(drawn.filter((n) => has.has(n) && !names.includes(n))).toEqual([]);
  });
  it("draws each, light and dark alike, with names of its own", () => {
    for (const [i, name] of names.entries()) {
      const at = document.createElement("div");
      at.innerHTML = draw(name, `p${i}`);
      expect(at.querySelector("svg")!.getAttribute("viewBox"), name).toBe("0 0 88 56");
      expect(at.innerHTML, name).not.toMatch(/undefined|NaN/);
    }
  });
  it("frames a row's picture, and follows its setting", () => {
    page("sidebar", [{ title: "Tabs", rows: [row("favoritesPerRow", { value: "4", range: [4, 8] }), row("other")] }]);
    const at = (id: string) => document.querySelector<HTMLElement>(`[data-row=${id}]`)!;
    const before = at("favoritesPerRow").querySelector(".framed")!.innerHTML;
    expect(at("other").querySelector(".framed")).toBeNull();
    page("sidebar", [{ title: "Tabs", rows: [row("favoritesPerRow", { value: "7", range: [4, 8] })] }]);
    expect(at("favoritesPerRow").querySelector(".framed")!.innerHTML).not.toBe(before);
  });
  it("shows the window's buttons where they are chosen to be", () => {
    const options = [...core("DesktopWindowButtons").match(/enum WindowButtonsPlace[^]*?public var/)![0].matchAll(/case (\w+)/g)].map((m) => ({ value: m[1]!, title: m[1]! }));
    expect(options.map((o) => o.value)).toEqual(["top", "hidden", "sidebar"]);
    const pictures = options.map(({ value }) => {
      page("pages", [{ rows: [row("windowButtons", { value, options })] }]);
      return document.querySelector("[data-row=windowButtons] .framed")!.innerHTML.replace(/id="[^"]*"|url\([^)]*\)/g, "");
    });
    expect(new Set(pictures).size).toBe(3);
  });
  it("puts a tile where the Mac does, an introduction for a title, and Previews' boxes", () => {
    page("previews", [{ title: "Previews", intro: "Save a click!", checks: true, rows: [row("folderPreviews")] }, { title: "Boosts", rows: [row("boostsEnabled", { tile: { symbol: "paintbrush.fill", colour: "purple" } } as never)] }]);
    const settings = document.querySelector("[aria-label=Settings]")!;
    expect(settings.querySelector(".intro")!.textContent).toBe("Save a click!");
    expect([...settings.querySelectorAll("h3")].map((h) => h.textContent)).toEqual(["Boosts"]);
    expect(settings.querySelector("[data-row=folderPreviews] input")!.hasAttribute("role")).toBe(false);
    expect(settings.querySelector("[data-row=boostsEnabled] i svg")).not.toBeNull();
    expect(settings.querySelector(".band")).toBeNull();
    page("views", [{ title: "Little Window", rows: [row("littleWindowShortcutEverywhere")] }]);
    expect(document.querySelector(".band.little")).not.toBeNull();
  });
});
