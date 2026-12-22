import { flushSync, mount, unmount } from "svelte";
import { afterEach, describe, expect, it } from "vitest";
import Essentials from "../src/Essentials.svelte";
import type { Command, RoutesState, ShellState } from "../src/host";
import { appMenu, type MenuItem } from "../src/menus";
import QuickActions from "../src/QuickActions.svelte";
import Routes from "../src/Routes.svelte";

const sent: Command[] = [], send = (c: Command) => void sent.push(c);
let shown: Record<string, unknown> | undefined;
const show = (component: any, props: Record<string, unknown>) => { sent.length = 0; shown = mount(component, { target: document.body, props: { ...props, send } }) as Record<string, unknown>; flushSync(); };
afterEach(() => { if (shown) void unmount(shown); shown = undefined; document.body.innerHTML = ""; });
const by = <T extends HTMLElement>(label: string, n = 0) => document.querySelectorAll<T>(`[aria-label="${label}"]`)[n]!;
const type = (field: HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement, value: string) => { field.value = value; field.dispatchEvent(new Event("input", { bubbles: true })); field.dispatchEvent(new Event("change", { bubbles: true })); flushSync(); };
const press = (text: string) => { [...document.querySelectorAll("button")].find((b) => b.textContent!.trim() === text)!.click(); flushSync(); };

describe("the ⋯ menu", () => {
  const rows = (items: MenuItem[]) => items.map((i) => (i === "line" ? "—" : i.title));
  it("has the Mac's menus under it, each row with what it runs", () => {
    const items = appMenu({ appMenu: [[{ action: "newTab", title: "New Tab", keys: "Ctrl+T" }], [
      { title: "View", under: [[{ title: "Websites will use:" }, { action: "appearanceDark", title: "Dark", on: true }], [{ action: "fullScreenWindow", title: "Enter Full Screen" }]] },
      { title: "Spaces", under: [[{ action: "space1", title: "A space with a very long name" }, { action: "deleteSpace", title: "Delete Space…", off: true }]] },
      { title: "Help", under: [[{ title: "Cra Help", url: "https://help.test/" }]] }], [{ action: "quit", title: "Quit Cra" }]] } as unknown as ShellState);
    expect(rows(items)).toEqual(["New Tab", "—", "View", "Spaces", "Help", "—", "Quit Cra"]);
    const under = (n: number) => (items[n] as { under: MenuItem[] }).under as Exclude<MenuItem, "line">[];
    expect(rows(under(2))).toEqual(["Websites will use:", "Dark", "—", "Enter Full Screen"]);
    expect(under(2)[0]).toMatchObject({ note: true });
    expect(under(2)[1]).toMatchObject({ on: true, run: { do: "perform", title: "appearanceDark" } });
    expect(under(2)[3]!.run).toEqual({ do: "fullScreenWindow" });
    expect(under(3)[0]).toMatchObject({ title: "A space with a very long…", tip: "A space with a very long name", run: { do: "perform", title: "space1" } });
    expect(under(3)[1]).toMatchObject({ off: true });
    expect(under(4)[0]!.run).toEqual({ do: "openTab", url: "https://help.test/" });
    expect((items.at(-1) as { run: Command }).run).toEqual({ do: "quit" });
  });
});

describe("Essential Keyboard Shortcuts", () => {
  it("shows each command's keys, and closes with Escape or View All", () => {
    show(Essentials, { rows: [{ title: "Open a New Tab", detail: "Open the Command Bar", keys: ["Ctrl", "T"] }] });
    expect([...document.querySelectorAll("kbd")].map((k) => k.textContent)).toEqual(["CTRL", "T"]);
    press("View All");
    expect(sent).toEqual([{ do: "essentials", title: "all" }]);
    by("Essential Keyboard Shortcuts").dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
    expect(sent.at(-1)).toEqual({ do: "essentials" });
  });
});

describe("Air Traffic Control", () => {
  const spaces = [{ id: "s1", title: "Home" }, { id: "s2", title: "Work" }];
  const state = (more: Partial<RoutesState> = {}): RoutesState => ({ routes: [{ id: "r1", match: "contains", text: "mail.test", to: { opens: "s2" } }], usual: { opens: "little", little: "recent" }, ...more });
  it("says where a site's links open, and changes it", () => {
    show(Routes, { routes: state(), spaces });
    expect([by<HTMLSelectElement>("Match").value, by<HTMLInputElement>("URL").value, by<HTMLSelectElement>("Open in").value]).toEqual(["contains", "mail.test", "s2"]);
    type(by("Match"), "equals"); type(by("URL"), "mail.test/in"); type(by("Open in"), "s1");
    expect(sent.filter((c) => "title" in c && c.title === "match")).toEqual([{ do: "routes", title: "match", id: "r1", url: "equals" }]);
    expect(sent).toContainEqual({ do: "routes", title: "text", id: "r1", url: "mail.test/in" });
    expect(sent.at(-1)).toEqual({ do: "routes", title: "opens", id: "r1", url: "s1" });
    by("Remove").click(); press("New Route");
    expect(sent.slice(-2)).toEqual([{ do: "routes", title: "remove", id: "r1" }, { do: "routes", title: "add" }]);
  });
  it("only a Little Window has a space of its own, and the rest is Default's", () => {
    show(Routes, { routes: state(), spaces });
    expect(document.querySelectorAll("[aria-label='Little Window space']")).toHaveLength(1);
    type(by("Little Window space"), "s2");
    expect(sent.at(-1)).toEqual({ do: "routes", title: "little", url: "s2" });
    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }));
    expect(sent.at(-1)).toEqual({ do: "routes", title: "close" });
  });
  it("without a route it says what one is for", () => {
    show(Routes, { routes: state({ routes: [] }), spaces });
    expect(by("Air Traffic Control").textContent).toContain("Add a route to open matching links");
  });
});

describe("Quick Actions", () => {
  const actions = { rows: [{ alias: "hop", script: "return null" }, { alias: "reef", url: "https://reef.test/" }], template: "return 1", taken: 0 };
  it("adds an address or a script once there is something to save", () => {
    show(QuickActions, { actions });
    const add = [...document.querySelectorAll("button")].find((b) => b.textContent === "Add")!;
    expect(add.disabled).toBe(true);
    type(by("Alias"), "team"); type(by("URL"), "https://team.test/");
    expect(add.disabled).toBe(false);
    press("Add");
    expect(sent.at(-1)).toEqual({ do: "quickActions", title: "save", name: "team", url: "https://team.test/" });
    type(document.querySelector("select")!, "script");
    expect(by<HTMLTextAreaElement>("Quick Action JavaScript").value).toBe("return 1");
    press("Add");
    expect(sent.at(-1)).toEqual({ do: "quickActions", title: "save", name: "team", text: "return 1" });
  });
  it("edits one in place of itself, and takes one out", () => {
    show(QuickActions, { actions: { ...actions, problem: "That alias is already in use." } });
    expect(document.querySelector("[role=alert]")!.textContent).toBe("That alias is already in use.");
    by("Edit hop").click(); flushSync();
    expect([document.querySelector("[role=alert]"), by<HTMLInputElement>("Alias").value, by<HTMLTextAreaElement>("Quick Action JavaScript").value]).toEqual([null, "hop", "return null"]);
    press("Save");
    expect(sent.at(-1)).toEqual({ do: "quickActions", title: "save", name: "hop", path: "hop", text: "return null" });
    by("Remove hop").click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "quickActions", title: "remove", name: "hop" });
    expect(by<HTMLInputElement>("Alias").value).toBe("");
  });
});
