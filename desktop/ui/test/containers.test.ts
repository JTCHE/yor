import { describe, expect, it } from "vitest";
import type { Row, SettingsState, ShellState, Space } from "../src/host";
import { spaceMenu, tabMenu, type MenuItem } from "../src/menus";
import { theWindow } from "./window";

const list = [{ id: "c1", name: "Personal", color: "#37ADFF" }, { id: "c2", name: "Work", color: "#FF9F00" }];
const under = (items: MenuItem[], title: string) => (items.find((i) => i !== "line" && i.title === title) as Exclude<MenuItem, "line"> | undefined)?.under?.map((i) => (i === "line" ? "—" : `${i.on ? "✓" : ""}${i.dot ?? ""} ${i.title}`));

describe("Containers", () => {
  const w = theWindow();
  const at = (s: ShellState) => ({ space: s.spaces.find((x) => x.id === s.focusedSpace)! });
  const within = (change: (space: Space, row: Row) => void) => (s: ShellState): ShellState => { const { space } = at(s); change(space, space.today[0]!); return s; };

  it("are in the tab's menu, with their dots", () => {
    w.retell(within((space, row) => { space.containers = { list }; row.container = list[1]; }));
    const s = w.now, { space } = at(s), row = space.today[0]!;
    const items = tabMenu(row, false, space, s);
    expect(under(items, "Move to Container")).toEqual([" No Container", "—", "#37ADFF Personal", "✓#FF9F00 Work", "—", " New Container"]);
    const menu = items.find((i) => i !== "line" && i.title === "Move to Container") as { under: { run?: unknown }[] };
    expect(menu.under.map((i) => i.run).filter(Boolean)).toEqual([{ do: "act", id: row.id, title: "moveToContainer" }, { do: "act", id: row.id, title: "moveToContainer", url: "c1" },
      { do: "act", id: row.id, title: "moveToContainer", url: "c2" }, { do: "act", id: row.id, title: "newContainer" }]);
    expect(under(tabMenu({ ...row, container: undefined }, false, { ...space, containers: { list, off: true } }, s), "Move to Container")).toBeUndefined();
    expect(under(tabMenu(row, false, { ...space, containers: { list, off: true } }, s), "Move to Container")).toBeDefined();
    expect(under(tabMenu(row, false, { ...space, containers: undefined }, s), "Move to Container")).toBeUndefined();
  });
  it("and one can be the space's", () => {
    w.retell(within((space) => { space.containers = { list, usual: "c1" }; space.menu = { ...space.menu!, header: [["rename", "defaultContainer"]] }; }));
    const s = w.now, { space } = at(s);
    expect(under(spaceMenu(space, s, "header"), "Default Container")).toEqual([" No Container", "—", "✓#37ADFF Personal", "#FF9F00 Work"]);
  });
  it("show on the row", () => {
    w.retell(within((_, row) => { row.container = list[0]; }));
    expect(document.querySelectorAll(".row > .container")).toHaveLength(1);
    w.retell(within((_, row) => { row.container = undefined; }));
    expect(document.querySelectorAll(".row > .container")).toHaveLength(0);
  });
  it("have their page in Settings", () => {
    const settings = { page: "containers", tab: "tabs", tabs: [{ id: "tabs", title: "Tabs & Links", first: "behavior", pages: [{ id: "containers", title: "Containers" }] }],
      sections: [{ rows: [{ id: "tabContainersEnabled", title: "Use tab containers", detail: "", value: "on" }] }],
      containers: { intro: "Intro", colours: [{ id: "blue", title: "Blue", color: "#37ADFF" }, { id: "red", title: "Red", color: "#FF613D" }], cards: [{ rows: list, add: "Add Container to Default" }, { profile: "p", title: "Work", rows: [], add: "Add Container to Work" }] } } as unknown as SettingsState;
    w.retell((s) => ({ ...s, settings }));
    const press = (name: string) => { w.fire(document.querySelector(`[role=dialog] [aria-label="${name}"]`)!, "click"); return w.last("containers"); };
    press("Colour: Personal");
    const colours = [...document.querySelectorAll<HTMLElement>("[role=dialog] [role=menuitemradio]")];
    expect(colours.map((c) => [c.textContent, c.getAttribute("aria-checked")])).toEqual([["Blue", "true"], ["Red", "false"]]);
    w.fire(colours[1]!, "click");
    expect(w.last("containers")).toEqual({ do: "containers", title: "colour", id: "c1", text: "red" });
    expect(document.querySelector("[role=dialog] [role=menuitemradio]")).toBeNull();
    expect(press("Clear Data… Work")).toEqual({ do: "containers", title: "clear", id: "c2" });
    expect(press("Remove Work")).toEqual({ do: "containers", title: "remove", id: "c2" });
    expect([press("Add Container to Default"), press("Add Container to Work")]).toEqual([{ do: "containers", title: "add" }, { do: "containers", title: "add", id: "p" }]);
    const name = document.querySelector<HTMLInputElement>("[role=dialog] .line input")!;
    name.value = "Me";
    w.fire(name, "change");
    expect(w.last("containers")).toEqual({ do: "containers", title: "name", id: "c1", text: "Me" });
  });
});
