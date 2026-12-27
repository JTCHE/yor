import { flushSync, mount, unmount } from "svelte";
import { inkOf } from "../src/extensionIcons.svelte";
import { afterEach, describe, expect, it, vi } from "vitest";
import Address from "../src/Address.svelte";
import CommandBar from "../src/CommandBar.svelte";
import Essentials from "../src/Essentials.svelte";
import type { Bar, Command, PaneState, RoutesState, Row, ShellState } from "../src/host";
import { appMenu, type MenuItem } from "../src/menus";
import PaneBar from "../src/PaneBar.svelte";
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
      { title: "Help", under: [[{ title: "Cra Help", url: "https://help.test/" }]] }], [{ action: "quit", title: "Quit Yor" }]] } as unknown as ShellState);
    expect(rows(items)).toEqual(["New Tab", "—", "View", "Spaces", "Help", "—", "Quit Yor"]);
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
  it("runs an extension with its icon, pins it, and edits the page", () => {
    const items = appMenu({ appMenu: [[{ title: "Extensions", under: [[{ action: "run", title: "Buoy", extension: "b", icon: "AAAA" }, { action: "run", title: "Coral", extension: "c" }],
      [{ title: "Pin Extensions…", under: [[{ action: "pin", title: "Buoy", extension: "b", on: true }]] }]] }, { action: "undo", title: "Undo" }, { action: "about", title: "About Yor" }]] } as unknown as ShellState) as any[];
    expect(items[0].under[0]).toEqual({ title: "Buoy", space: { emoji: "", image: "AAAA" }, run: { do: "extensionAct", title: "run", url: "b" } });
    expect(items[0].under[1]).toMatchObject({ glyph: "puzzle" });
    expect(items[0].under[3].under[0]).toEqual({ title: "Buoy", space: { emoji: "", image: "AAAA" }, on: true, run: { do: "extensionAct", title: "pin", url: "b" } });
    expect(items.slice(1).map((i) => i.run)).toEqual([{ do: "menuAct", title: "undo" }, { do: "menuAct", title: "about" }]);
  });
});

describe("Toolbar Icons", () => {
  it("offers its own, one ink, a symbol or a picture", () => {
    const choices = (action: string, title: string, on?: boolean) => ({ action, title, extension: "b", ...(on ? { on } : {}) });
    const items = appMenu({ appMenu: [[{ title: "Toolbar Icons", symbols: ["key", "star"], under: [[{ title: "Buoy", extension: "b", under: [[choices("icon:original", "Original Icon"), choices("icon:monochrome", "Monochrome", true)],
      [{ title: "Symbol", extension: "b", symbol: "star", on: true }, choices("icon:choose", "Choose Image…")]] }]] }]] } as unknown as ShellState) as any[];
    const [original, mono, , symbol, choose] = items[0].under[0].under;
    expect([original.run, mono.on]).toEqual([{ do: "extensionAct", title: "icon:original", url: "b" }, true]);
    expect(symbol.under.map((s: any) => [s.title, s.space.symbol, !!s.on, s.run.title])).toEqual([["key", "key", false, "icon:symbol:key"], ["star", "star", true, "icon:symbol:star"]]);
    expect([!!choose.pick, choose.run]).toEqual([true, undefined]);
  });
  it("keeps what stands out from a plate, the dark on nothing, and a plain shape whole", () => {
    const dot = (r: number, g: number, b: number, a = 255) => [r, g, b, a], many = (n: number, d: number[]) => Array.from({ length: n }, () => d).flat();
    expect([...inkOf([...many(8, dot(20, 60, 200)), ...many(2, dot(255, 255, 255))])]).toEqual([...many(8, [0]), 255, 255]);
    expect([...inkOf([...many(2, dot(0, 0, 0)), ...many(2, dot(255, 255, 255)), ...many(2, dot(255, 0, 0)), ...many(2, dot(0, 0, 0, 0))])]).toEqual([255, 255, 0, 0, 255, 255, 0, 0]);
    expect([...inkOf([...many(4, dot(255, 255, 255)), ...many(4, dot(0, 0, 0, 0))])]).toEqual([255, 255, 255, 255, 0, 0, 0, 0]);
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
    expect([...by<HTMLSelectElement>("Match").options].map((o) => [o.value, o.text])).toEqual([["equals", "Is equal to"], ["contains", "Contains"], ["host", "Host equals"]]);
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
  HTMLElement.prototype.setPointerCapture = () => {};
  const three = (order = "abc"): RoutesState => state({ routes: [...order].map((id) => ({ id, match: "contains" as const, text: `${id}.test`, to: { opens: "s1" } })) });
  const handle = (n: number): HTMLElement => document.querySelectorAll<HTMLElement>(".handle")[n]!;
  const pointer = (at: Element, type: string, clientY: number): void => { at.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, button: 0, clientY })); flushSync(); };
  const offsets = (): string[] => [...document.querySelectorAll<HTMLElement>(".route")].map((r) => r.style.translate);
  it("a route is dragged by its handle, and the others make room", async () => {
    // promise: #2529
    show(Routes, { routes: state(), spaces });
    expect(document.querySelector(".handle")).toBeNull();   // one alone has no order
    void unmount(shown!);
    show(Routes, { routes: three(), spaces });
    // Without a layout each row is the 24 pixels under it.
    pointer(handle(0), "pointerdown", 100); pointer(handle(0), "pointermove", 101);
    expect(document.querySelector(".held")).toBeNull();   // a press isn't a drag
    pointer(handle(0), "pointermove", 113);
    expect(offsets()).toEqual(["0px 13px", "", ""]);
    pointer(handle(0), "pointermove", 130);
    expect(offsets()).toEqual(["0px 30px", "0px -24px", ""]);
    pointer(handle(0), "pointerup", 130);
    expect(offsets()).toEqual(["0px 24px", "0px -24px", ""]);   // the last bit into its place
    await vi.waitFor(() => expect(sent.at(-1)).toEqual({ do: "routes", title: "move", id: "a", n: 1 }));
  });
  it("Escape puts it back, and a second one closes the sheet", async () => {
    show(Routes, { routes: three(), spaces });
    pointer(handle(2), "pointerdown", 100); pointer(handle(2), "pointermove", 40);
    expect(offsets()).toEqual(["0px 24px", "0px 24px", "0px -56px"]);   // over the first, and no farther than the list
    const escape = (): void => { window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true })); flushSync(); };
    escape();
    expect(offsets()).toEqual(["", "", ""]);
    await vi.waitFor(() => expect(document.querySelector(".held")).toBeNull());
    expect(sent).toEqual([]);
    escape();
    expect(sent.at(-1)).toEqual({ do: "routes", title: "close" });
  });
  it("a right click on a route adds an address, or removes the route", () => {
    show(Routes, { routes: state(), spaces });
    const ask = () => { document.querySelector(".route")!.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, clientX: 9, clientY: 9 })); flushSync(); return [...document.querySelectorAll<HTMLElement>("[role=menuitem]")]; };
    expect(ask().map((r) => r.textContent!.trim())).toEqual(["Add Address", "Remove Route"]);
    ask()[0]!.click(); flushSync();
    expect(sent.at(-1)).toEqual({ do: "routes", title: "addAddress", id: "r1" });
    ask()[1]!.click();
    expect(sent.at(-1)).toEqual({ do: "routes", title: "remove", id: "r1" });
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

describe("the address edited in place", () => {
  const tab = { id: "t1", title: "Page", url: "https://site.test/a?b" } as Row;
  const shell = (more: Partial<ShellState> = {}) => ({ spaces: [], ...more }) as unknown as ShellState;
  const field = () => document.querySelector<HTMLInputElement>("input[aria-label='Edit address']");
  it("in the sidebar: all selected, Return goes there, Escape puts it back", () => {
    show(Address, { shell: shell({ editAddress: tab.url }), tab, open: () => {} });
    document.querySelector<HTMLElement>("[data-address]")!.click(); flushSync();
    expect([field()!.value, field()!.selectionStart, field()!.selectionEnd, document.activeElement === field()]).toEqual([tab.url, 0, tab.url!.length, true]);
    type(field()!, "other.test");
    field()!.dispatchEvent(new KeyboardEvent("keydown", { key: "Enter", bubbles: true })); flushSync();
    expect(sent).toEqual([{ do: "address", id: "t1", title: "other.test" }]);
    expect(field()).toBeNull();
    document.querySelector<HTMLElement>("[data-address]")!.click(); flushSync();
    field()!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true })); flushSync();
    expect([sent.at(-1), field()]).toEqual([{ do: "address", id: "t1", title: "" }, null]);
  });
  it("without the setting, and without a page, it opens its panel", () => {
    show(Address, { shell: shell(), tab, open: () => {} });
    document.querySelector<HTMLElement>("[data-address]")!.click(); flushSync();
    expect([sent, field()]).toEqual([[{ do: "address" }], null]);
  });
  const pane = (more: Partial<PaneState> = {}): PaneState => ({ id: "p1", title: "Page", frame: { x: 0, y: 0, width: 900, height: 600 }, focused: false, empty: false, options: [],
    bar: { left: [{ kind: "reload", enabled: true, onHover: false }], right: [], lead: "", host: "site.test", path: "", fill: "#fff", ink: "#000", dim: "#555", hover: "#eee", loading: false } as unknown as PaneState["bar"], ...more });
  it("in a pane's bar, which takes the focus", () => {
    show(PaneBar, { pane: pane({ edit: tab.url }), shell: shell(), width: 900, several: false, icons: {}, open: () => {} });
    by("Address").click(); flushSync();
    expect(sent).toEqual([{ do: "paneAct", id: "p1", title: "focus" }]);
    expect(field()!.value).toBe(tab.url);
    field()!.blur(); flushSync();
    expect(field()).toBeNull();
  });
  it("Refresh's right click has its menu", () => {
    let items: MenuItem[] = [];
    show(PaneBar, { pane: pane({ focused: true }), shell: shell({ reloadMenu: [[{ action: "reload", title: "Reload", keys: "Ctrl+R", on: true }], [{ action: "clearCookies", title: "Clear Cookies and Refresh" }]] }), width: 900, several: false, icons: {}, open: (i: MenuItem[]) => (items = i) });
    const reload = by("Reload");
    reload.dispatchEvent(new MouseEvent("auxclick", { bubbles: true, button: 1, shiftKey: true }));
    expect(sent.at(-1)).toEqual({ do: "reloadClick", id: "p1", n: 1, back: true });
    reload.dispatchEvent(new MouseEvent("click", { bubbles: true, ctrlKey: true }));
    expect(sent.at(-1)).toEqual({ do: "reloadClick", id: "p1", n: 0, on: true });
    by("Reload").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }));
    expect(items).toMatchObject([{ title: "Reload", on: true, run: { do: "perform", title: "reload" } }, "line", { title: "Clear Cookies and Refresh" }]);
  });
  it("the bar's address has its own menu, from the shell", () => {
    let items: MenuItem[] = [];
    const addressMenu = [[{ action: "copyURL", title: "Copy URL", keys: "Ctrl+Shift+C" }], [{ action: "fullURL", title: "Show Full URL" }, { action: "autoHide", title: "Automatically Hide Toolbar", on: true }]];
    show(PaneBar, { pane: pane({ focused: true, addressMenu }), shell: shell(), width: 900, several: false, icons: {}, open: (i: MenuItem[]) => (items = i) });
    by("Address").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }));
    expect(items).toEqual([{ title: "Copy URL", keys: "Ctrl+Shift+C", run: { do: "paneAct", id: "p1", title: "copyURL" } }, "line", { title: "Show Full URL", run: { do: "paneAct", id: "p1", title: "fullURL" } },
      { title: "Automatically Hide Toolbar", on: true, run: { do: "paneAct", id: "p1", title: "autoHide" } }]);
  });
  it("the command bar says what it asks the search engine, until told not to", () => {
    const bar = (notice: Bar["notice"]) => ({ placeholder: "", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 1, selection: "#000", fieldSelection: "#000", notice }) as Bar;
    show(CommandBar, { bar: bar({ badge: "rgb(1 2 3)" }) });
    expect(document.querySelector(".notice")).toBeNull();
    by("Search suggestions").click();
    expect(sent).toEqual([{ do: "barNotice", title: "show" }]);
    void unmount(shown!);
    show(CommandBar, { bar: bar({ fill: "rgb(48 47 99)", outline: "rgb(99 98 174)" }) });
    expect(document.querySelector(".notice p")!.textContent).toBe("We talk to your search engine to help us suggest results.Learn more about your data on Yor here.");
    press("here"); press("Search Settings…"); press("Dismiss");
    expect(sent).toEqual(["learnMore", "settings", "dismiss"].map((title) => ({ do: "barNotice", title })));
    expect(document.querySelector("[aria-label='Search suggestions']")).toBeNull();
  });
  it("the command bar hangs from the address it was opened on", () => {
    const at = document.createElement("div");
    at.dataset.address = "";
    at.getBoundingClientRect = () => new DOMRect(8, 40, 224, 36);
    document.body.append(at);
    const bar = { placeholder: "", query: "", push: { version: 1, text: "https://site.test/", selected: true }, previewVersion: 0, selected: 0, rows: [], places: 0, selection: "#000", fieldSelection: "#000", over: "sidebar" } as Bar;
    show(CommandBar, { bar });
    const panel = by("Command Bar");
    expect([panel.style.left, panel.style.top, panel.style.width]).toEqual(["8px", "40px", "352px"]);
  });
});
