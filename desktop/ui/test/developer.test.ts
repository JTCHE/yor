import { describe, expect, it } from "vitest";
import type { BarItem, PanesState, ShellState } from "../src/host";
import { barHeight, developerTools } from "../src/toolbar";
import { theWindow } from "./window";

const item = (kind: BarItem["kind"], more: Partial<BarItem> = {}): BarItem => ({ kind, enabled: true, onHover: false, ...more });
const kinds: BarItem["kind"][] = ["copyURL", "divider", "capturePortrait", "capturePage", "divider", "jsConsole", "networkPanel", "inspectElement", "extensions", "addSplit"];
const right = kinds.map((k) => item(k));

describe("The developer bar", () => {
  const w = theWindow();
  const panes = (developer: object = {}): PanesState => ({ panes: [{ id: "p", title: "Local", frame: { x: 0, y: 0, width: 900, height: 600 }, focused: true, empty: false, edit: "http://localhost:3000/", options: [],
    bar: { left: [], right, lead: "", host: "", path: "", loading: false, fill: "#2c48ce", developer: { address: "http://localhost:3000", glyph: "info", divider: "#ffffff73", selection: "#ffffff99", ...developer } } }],
    pins: [], dividers: [], pill: 0, pillHover: 0, glow: false }) as unknown as PanesState;
  const shows = (developer?: object, more: Partial<ShellState> = {}) => (s: ShellState): ShellState => ({ ...s, panes: panes(developer), ...more });
  const named = (name: string) => document.querySelector<HTMLElement>(`[data-bar] [aria-label="${name}"]`)!;
  const field = () => document.querySelector<HTMLInputElement>("[data-bar] input");

  it("is 40 px tall, and the page under it starts there", () => {
    expect([barHeight(), barHeight(panes().panes[0]!.bar), barHeight({ ...panes().panes[0]!.bar!, developer: undefined })]).toEqual([0, 40, 32]);
  });
  it("in a narrow split keeps Copy URL alone before the extensions", () => {
    expect(developerTools(right, 900, true).tools).toHaveLength(8);
    expect(developerTools(right, 340, true).tools.map((i) => i.kind)).toEqual(["copyURL"]);
    expect(developerTools(right, 340, false).tools).toHaveLength(8);
    expect(developerTools(right, 340, true).rest.map((i) => i.kind)).toEqual(["extensions", "addSplit"]);
  });
  it("has the whole address and the page's tools", () => {
    w.retell(shows());
    expect(named("Address").textContent).toBe("http://localhost:3000");
    const press = (name: string) => { w.fire(named(name), "click"); return w.last("paneAct"); };
    expect(["Copy URL", "Toggle Console", "Toggle Network Panel", "Inspect Element", "Extensions", "Site Control Center", "Add Split View"].map((n) => (press(n) as { title: string }).title))
      .toEqual(["copyURL", "jsConsole", "networkPanel", "inspectElement", "extensions", "sites", "addSplitView"]);
  });
  it("edits its address where it is, and the first change drops the suggestions", () => {
    w.retell(shows());
    w.fire(named("Address"), "click");
    expect(field()!.value).toBe("http://localhost:3000/");
    expect(document.activeElement).toBe(field());
    expect(field()!.selectionStart).toBe(field()!.selectionEnd);
    expect(w.last("paneAct")).toBeUndefined();
    field()!.value = "http://localhost:4000/";
    field()!.setSelectionRange(18, 18);
    w.fire(field()!, "input");
    expect(w.last("paneAct")).toEqual({ do: "paneAct", id: "p", title: "typed:18:http://localhost:4000/" });
    w.key("Escape", 27, {}, field()!);
    expect(w.last("address")).toEqual({ do: "address", id: "p", title: "" });
    expect(field()).toBeNull();
  });
  it("goes on from what was typed there and left", () => {
    w.retell(shows({ address: "localhost:5", typed: true }));
    w.fire(named("Address"), "click");
    expect(field()!.value).toBe("localhost:5");
    w.key("Enter", 13, {}, field()!);
    expect(w.last("address")).toEqual({ do: "address", id: "p", title: "localhost:5" });
  });
  it("lists the profile's extensions, each with its pin", () => {
    const tile = (id: string, name: string, pinned: boolean) => ({ id, name, pinned, ringed: false, menu: [] });
    const tell = w.retell(shows({}, { developerExtensions: { tiles: [tile("a", "Anchor", false), tile("b", "Buoy", true)] } }));
    expect(w.last("overlay")).toEqual({ do: "overlay", on: true });
    const list = document.querySelector("[role=dialog][aria-label=Extensions]")!;
    expect([...list.querySelectorAll(".run:not(.act)")].map((e) => e.textContent!.trim())).toEqual(["Anchor", "Buoy"]);
    expect([...list.querySelectorAll(".act")].map((e) => e.textContent)).toEqual(["Add Extension…", "Manage Extensions…"]);
    expect([list.querySelectorAll("hr").length, !!list.querySelector(".arrow")]).toEqual([1, true]);
    w.fire(list.querySelectorAll(".act")[0]!, "click");
    expect(w.last("siteAct")).toEqual({ do: "siteAct", title: "addExtension" });
    w.fire(list.querySelector("[aria-label='Pin, Anchor']")!, "click");
    expect(w.last("extensionAct")).toEqual({ do: "extensionAct", title: "pin", url: "a" });
    w.fire(list.querySelectorAll(".run")[1]!, "click");
    expect(w.last("extensionAct")).toEqual({ do: "extensionAct", title: "run", url: "b" });
    w.key("Escape", 27);
    expect(w.last("siteControls")).toEqual({ do: "siteControls", on: false });
    tell(shows()(w.now));
  });
  it("the sidebar's refresh has a menu, whose way of refreshing the site keeps", () => {
    w.retell(shows({}, { refreshMenu: true, reloadMenu: [[{ action: "reload", title: "Reload", on: true }, { action: "hardReload", title: "Refresh (Ignore Cache)" }], [{ action: "clearCookies", title: "Clear Cookies and Refresh" }]] }));
    w.fire(document.querySelector("[aria-label='Refresh Options']")!, "click");
    const row = (name: string) => [...document.querySelectorAll<HTMLElement>("[role^=menuitem]")].find((e) => e.textContent!.includes(name))!;
    w.fire(row("Ignore Cache"), "click");
    expect(w.last("siteAct")).toEqual({ do: "siteAct", title: "refresh:hardReload" });
  });
});
