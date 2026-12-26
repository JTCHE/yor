import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import type { ShellState } from "../src/host";
import { renameWindow } from "../src/hand.svelte";
import { inSpace, row, theWindow } from "./window";

const crab = "Yor — A calmer way to browse", color = "OKLCH Color Picker & Converter";

describe("a call that shares a tab", () => {
  const w = theWindow();
  it("rings its pane of a split, and offers the other in its place", () => {
    const pane = (id: string, marks: { shared?: boolean; instead?: boolean }) => ({ ...row(id, id.toUpperCase()), ...marks });
    w.retell((s) => inSpace(s, { selectedTab: "x", today: [row("s", "2 Tabs", { folder: false, children: [pane("x", { shared: true, instead: true }), pane("y", { instead: true })], split: { vertical: false, named: false, full: false } })] }));
    const [x, y] = [...document.querySelectorAll("nav .split .cell")];
    expect(x!.classList.contains("shared")).toBe(true);
    expect(y!.classList.contains("shared")).toBe(false);
    expect(x!.querySelector(".instead")).toBeNull();
    w.fire(y!.querySelector(".instead")!, "click");
    expect(w.last("shareInstead")).toEqual({ do: "shareInstead", id: "y" });
  });
});

describe("tabs picked with Ctrl and Shift", () => {
  const w = theWindow();
  const picked = () => [...document.querySelectorAll("nav .row.picked, nav .row.selected")].map((e) => e.querySelector(".title")!.textContent);
  it("Ctrl picks a tab with the open one, Shift the range, and a click or Escape ends it", () => {
    w.fire(w.face(color), "click", { ctrlKey: true, detail: 1 });
    expect(w.last("picks")).toMatchObject({ title: "pick", on: false });
    expect(picked()).toEqual([crab, color]);
    expect(w.sent.some((c) => c.do === "selectTab")).toBe(false);
    w.key("Escape", 27);
    expect(w.last("key")).toEqual({ do: "key", code: 27, modifiers: 0 });
    expect(picked()).toEqual([crab]);
    w.fire(w.face("Hacker News"), "click", { shiftKey: true, detail: 1 });
    expect(w.last("picks")).toMatchObject({ title: "pick", on: true });
    expect(picked()).toEqual(["Hacker News", crab]);
    w.fire(w.face(color), "click", { detail: 1 });
    expect(picked()).toEqual([color]);
  });
  it("the open tab shows as the others do while it isn't picked", () => {
    w.fire(w.face(color), "click", { ctrlKey: true, detail: 1 });
    w.fire(w.face(crab), "click", { ctrlKey: true, detail: 1 });
    expect(picked()).toEqual([color]);
  });
  it("the open one in sight under its closed folder has a menu of its own", () => {
    const menu = (title: string) => [[{ action: "duplicate", title }]], inside = row("c", "Gamma");
    w.retell((s) => ({ ...inSpace(s, { selectedTab: "c", today: [], pinned: [row("a", "Alpha"), row("f", "Shut", { children: [inside], expanded: false, count: 1, peeked: [{ row: inside, list: "f", index: 0 }] })] }), picks: { ids: ["a", "c"], today: menu("One"), pinned: menu("One"), tucked: { c: menu("Both") } } }));
    expect(w.menu(w.row("Alpha"))).toEqual(["One"]);
    w.close();
    expect(w.menu(w.row("Gamma"))).toEqual(["Both"]);
    w.choose("Both");
    expect(w.last("picks")).toEqual({ do: "picks", id: "c", title: "duplicate" });
  });
  it("a press on the empty part ends it, and two clicks there open a new tab", () => {
    w.fire(w.face(color), "click", { ctrlKey: true, detail: 1 });
    const rest = document.querySelector(".rest")!;
    w.fire(rest, "pointerdown");
    expect(w.last("picks")).toEqual({ do: "picks", title: "clear" });
    expect(picked()).toEqual([crab]);
    w.fire(rest, "dblclick");
    expect(w.last("perform")).toEqual({ do: "perform", title: "newTab" });
  });
  it("has a menu for all of them", () => {
    w.fire(w.face(color), "click", { ctrlKey: true, detail: 1 });
    const id = w.now.spaces[0]!.today[1]!.id;
    expect(w.menu(w.row(color))).toEqual(["Copy Links", "Share 2 Items…", "—", "(Change Icon…)", "(Mute)", "—", "Open in Split View", "Duplicate", "Move to ▸", "New Folder with 2 Items", "—", "Archive Tabs", "(Archive Tabs Below)"]);
    w.choose("Move to", "Nuit");
    expect(w.last("picks")).toEqual({ do: "picks", id, title: "moveTo", url: "nuit" });
    w.menu(w.row(color));
    w.choose("Move to", "New Space…");
    expect(w.last("picks")).toEqual({ do: "picks", id, title: "moveTo" });
    w.menu(w.row(color));
    w.choose("Copy Links");
    expect(w.last("picks")).toEqual({ do: "picks", id, title: "copyLinks" });
    // Another row has its own.
    expect(w.menu(w.row("Hacker News"))[0]).toBe("Copy Link");
  });
});

describe("a click on a row", () => {
  const w = theWindow();
  it("twice names a tab, with Alt splits it with the open one, the middle button closes it", () => {
    const id = w.now.spaces[0]!.today[1]!.id;
    w.fire(w.face(color), "click", { altKey: true, detail: 1 });
    expect(w.last("act")).toEqual({ do: "act", id, title: "openInSplit" });
  });
  it("two clicks", () => {
    const [open, other] = w.now.spaces[0]!.today.map((r) => r.id);
    w.fire(w.face(crab), "click", { altKey: true, detail: 1 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: open });
    w.fire(w.face(color), "auxclick", { button: 1 });
    expect(w.last("act")).toEqual({ do: "act", id: other, title: "middleClick" });
    w.fire(w.face(crab), "click", { detail: 2 });
    expect(w.last("act")).toEqual({ do: "act", id: open, title: "rename" });
  });
  it("on a pinned tab that opens in Today, asks for a copy each time (#2420)", () => {
    const id = w.now.spaces[0]!.today[0]!.id, tell = w.retell((s) => ({ ...s, spaces: s.spaces.map((sp) => ({ ...sp, today: sp.today.map((r) => (r.id === id ? { ...r, opensInToday: true } : r)) })) }));
    w.fire(w.face(crab), "click", { detail: 2 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id, title: "row" });
    w.fire(w.face(crab), "click", { ctrlKey: true, detail: 1 });
    expect(w.last("picks")).toEqual({ do: "picks", id, title: "pick", on: false });
    w.sent.length = 0;
    w.fire(w.face(crab), "click", { altKey: true, detail: 1 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id });
    tell({ ...w.now, spaces: w.now.spaces.map((sp) => ({ ...sp, today: sp.today.map((r) => ({ ...r, opensInToday: undefined })) })) });
  });
  it("a folder opens and closes; two quick ones on its name undo that and rename it", () => {
    const now = vi.spyOn(performance, "now"), id = w.now.spaces[0]!.pinned[0]!.id, name = () => w.row("Launch").querySelector(".title")!;
    const does = () => w.sent.filter((c) => ["toggleFolder", "act"].includes(c.do)).map((c) => ("title" in c ? c.title : c.do));
    now.mockReturnValue(1000);
    w.fire(name(), "click", { detail: 1 });
    now.mockReturnValue(1000 + renameWindow + 1);
    w.fire(name(), "click", { detail: 2 });
    expect(does()).toEqual(["toggleFolder", "toggleFolder"]);
    now.mockReturnValue(9000);
    w.fire(name(), "click", { detail: 1 });
    now.mockReturnValue(9000 + renameWindow);
    w.fire(name(), "click", { detail: 2 });
    expect(does().slice(2)).toEqual(["toggleFolder", "toggleFolder", "rename"]);
    expect(w.last("act")).toMatchObject({ id });
    now.mockRestore();
  });
  it("a favorite: Alt opens it beside the open tab, once, and is a plain click where there is nothing to split with [FavoriteClick]", () => {
    const show = (open: ReturnType<typeof row>, more = {}) => w.retell((s) => inSpace(s, { selectedTab: open.id, today: [open], favorites: [row("f", "Mail", { away: true })], ...more }));
    const click = (at: MouseEventInit) => { w.sent = []; w.fire(document.querySelector("[data-tile=f]")!, "click", { detail: 1, ...at }); return w.sent.filter((c) => ["act", "selectTab"].includes(c.do)); };
    const split = [{ do: "act", id: "f", title: "openInSplit" }], plain = [{ do: "selectTab", id: "f" }];
    show(row("a", "Alpha"));
    expect(click({ altKey: true })).toEqual(split);
    expect(click({ altKey: true, detail: 2 }), "the second of two quick ones").toEqual([]);
    expect(click({ altKey: true, shiftKey: true })).toEqual(plain);
    show(row("a", "New Tab", { url: "about:blank" }));
    expect(click({ altKey: true })).toEqual(plain);
    show(row("a", "Alpha"), { selectedTab: "f" });
    expect(click({ altKey: true }), "itself").toEqual(plain);
    show(row("a", "Alpha"), { lent: { lit: undefined } });
    expect(click({ altKey: true }), "open in another window").toEqual(plain);
  });
  it("a favorite: Ctrl puts its page in a tab, two clicks go back to its page", () => {
    w.retell((s) => ({ ...s, spaces: s.spaces.map((x, i) => (i ? x : { ...x, favorites: x.favorites.map((f, n) => ({ ...f, away: !n })) })) }));
    const [away, home] = w.now.spaces[0]!.favorites, tile = (n: number) => document.querySelectorAll(".favorites button")[n]!;
    w.fire(tile(0), "click", { ctrlKey: true, detail: 1 });
    expect(w.last("act")).toEqual({ do: "act", id: away!.id, title: "separateFavorite" });
    w.fire(tile(0), "click", { detail: 2 });
    expect(w.last("act")).toEqual({ do: "act", id: away!.id, title: "backToPinned" });
    w.fire(tile(1), "click", { detail: 2 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: home!.id });
    w.fire(tile(1), "auxclick", { button: 1 });
    expect(w.last("act")).toEqual({ do: "act", id: home!.id, title: "middleClick" });
  });
  it("fades a pane that isn't loaded, or a renamed split with none [UnloadedTabFade]", () => {
    const panes = [{ ...row("x", "X"), faded: true }, row("y", "Y")], split = { vertical: false, named: false, full: false };
    w.retell((s) => inSpace(s, { today: [row("s", "2 Tabs", { folder: false, children: panes, split })] }));
    expect([...document.querySelectorAll("nav .split .cell")].map((c) => c.classList.contains("faded"))).toEqual([true, false]);
    w.retell((s) => inSpace(s, { today: [row("s", "Work", { folder: false, children: panes, split: { ...split, named: true }, faded: true })] }));
    expect(document.querySelector("nav .split .named")!.classList.contains("faded")).toBe(true);
  });
  it("a renamed split opens on the pane used last", () => {
    w.retell((s) => inSpace(s, { today: [row("s", "Work", { children: [row("p1", "One"), row("p2", "Two")], folder: false, split: { vertical: false, named: true, full: false, last: "p2" } })] }));
    w.fire(document.querySelector("nav .named")!, "click", { detail: 1 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: "p2" });
  });
  it("× archives a pinned tab in the background; − keeps one that is open, away or in sight", () => {
    w.retell((s) => inSpace(s, { pinned: [row("a", "Alpha"), row("b", "Beta", { away: true }), row("f", "Shut", { children: [row("c", "Gamma")], expanded: false, count: 1, peeked: [{ row: row("c", "Gamma"), list: "f", index: 0 }] })] }));
    const x = (title: string) => w.row(title).querySelector<HTMLElement>(".close")!;
    x("Alpha").click();
    expect(w.last("act")).toEqual({ do: "act", id: "a", title: "archive" });
    expect(["Beta", "Gamma"].map((t) => x(t).ariaLabel ?? x(t).getAttribute("aria-label"))).toEqual(["Close and Keep Pinned Beta", "Close and Keep Pinned Gamma"]);
    x("Beta").click();
    expect(w.last("closeTab")).toEqual({ do: "closeTab", id: "b" });
    x("Shut").click();
    expect(w.last("act")).toEqual({ do: "act", id: "f", title: "closeInSight" });
  });
});

describe("the New Tab row", () => {
  const w = theWindow();
  it("offers the clipboard while Ctrl is held over it", () => {
    const row = () => document.querySelector<HTMLElement>("section:not([inert]) .new")!, over = (type: string, ctrlKey: boolean) => { row().dispatchEvent(new PointerEvent(type, { ctrlKey, bubbles: true })); flushSync(); };
    // `retell` makes the window anew.
    const tell = w.retell((s) => s);
    over("pointerenter", false);
    expect(w.last("newTabPaste")).toBeUndefined();
    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Control", ctrlKey: true }));
    expect(w.last("newTabPaste")).toEqual({ do: "newTabPaste", on: true });
    tell({ ...w.now, newTabPaste: { title: "Paste and Go", text: "https://row.test/" } });
    expect(row().textContent).toBe("Paste and Gohttps://row.test/");
    row().dispatchEvent(new MouseEvent("click", { ctrlKey: true, bubbles: true }));
    expect(w.last("newTabPaste")).toEqual({ do: "newTabPaste" });
    over("pointerleave", true);
    expect(w.last("newTabPaste")).toEqual({ do: "newTabPaste", on: false });
  });
});

describe("the rows' menus", () => {
  const w = theWindow();
  const places = [{ id: "f", title: "Shelf", depth: 0 }, { id: "g", title: "Inner", depth: 1 }];
  const swatches = [{ id: "neutral", css: "gray" }, { id: "green", css: "green" }];
  const tell = (more: Partial<ShellState> = {}) => w.retell((s) => ({ ...inSpace(s, { places, selectedTab: "a", favorites: [row("v", "Mail", { awake: true })],
    pinned: [row("p", "Docs"), row("f", "Shelf", { children: [row("g", "Inner", { children: [row("i", "Leaf")] })] })], today: [row("a", "Alpha", { awake: true, audible: true }), row("b", "Beta"), row("t", "Tidied", { kind: "tabs", children: [row("u", "Under")] })] }), ...more }));
  it("a tab of Today", () => {
    tell();
    expect(w.menu(w.row("Beta"))).toEqual(["Copy Link", "Share ▸", "—", "Change Icon…", "Rename…", "(Mute)", "Cast…", "—", "Open in Split View", "Duplicate", "Add to Favorites", "Move to ▸", "Move to Folder ▸", "—", "(Unload Tab)", "Archive Tab", "Archive Tabs Below"]);
    w.choose("Move to Folder", "Inner");
    expect(w.last("act")).toEqual({ do: "act", id: "b", title: "moveToFolder", url: "g" });
    // With headers made by hand, one of its own; not one under a header already.
    tell({ newHeader: "New Header with 1 Item" });
    expect(w.menu(w.row("Beta"))).toContain("New Header with 1 Item");
    w.choose("New Header with 1 Item");
    expect(w.last("act")).toEqual({ do: "act", id: "b", title: "newHeader" });
    expect([w.menu(w.row("Under")), w.menu(w.row("Docs"))].flat()).not.toContain("New Header with 1 Item");
    tell();
    const open = w.menu(w.row("Alpha"));
    expect(open).toContain("Mute"); expect(open).toContain("Add Split View"); expect(open).toContain("Customize Page…"); expect(open).toContain("Unload Tab");
    w.choose("Cast…");
    expect(w.last("act")).toEqual({ do: "act", id: "a", title: "cast" });
    w.menu(w.row("Alpha"));
    w.choose("Move to", "New Space…");
    expect(w.last("act")).toEqual({ do: "act", id: "a", title: "newSpaceWith" });
  });
  it("while Alt is held two rows are another, as under the Mac's Option [NSMenuItem.isAlternate]", () => {
    const alt = (type: string, key = "Alt") => { const e = new KeyboardEvent(type, { key, bubbles: true, cancelable: true }); document.body.dispatchEvent(e); flushSync(); return e.defaultPrevented; };
    const last = () => w.items(document.querySelector(".menu")!).slice(-2);
    tell();
    w.menu(w.row("Alpha"));
    expect(alt("keydown", "Shift")).toBe(false);
    expect(last()).toEqual(["Archive Tab", "Archive Tabs Below"]);
    // The system's own use of the key waits.
    expect([alt("keydown"), last()]).toEqual([true, ["Archive Other Tabs", "(Archive Tabs Above)"]]);
    expect([alt("keyup"), last()]).toEqual([true, ["Archive Tab", "Archive Tabs Below"]]);
    // Pressed before the menu came, the pointer tells of it.
    w.fire(document.body, "pointermove", { altKey: true });
    w.choose("Archive Other Tabs");
    expect(w.last("act")).toEqual({ do: "act", id: "a", title: "archiveOthers" });
    w.menu(w.row("Beta"));
    expect(last()).toEqual(["Archive Tab", "Archive Tabs Below"]);
    alt("keydown");
    w.choose("Archive Tabs Above");
    expect(w.last("act")).toEqual({ do: "act", id: "b", title: "archiveAbove" });
    alt("keyup");
  });
  it("Share is a submenu, and Windows' own panel there [SharePicker.addMenu]", () => {
    tell();
    w.menu(w.row("Beta")); w.choose("Share");
    expect(w.items(document.querySelector(".menu .under")!)).toEqual(["Copy Link", "Email Link…"]);
    w.choose("Email Link…");
    expect(w.last("act")).toEqual({ do: "act", id: "b", title: "mailLink" });
    tell({ sharePanel: true });
    w.menu(w.row("Beta")); w.choose("Share…");
    expect(w.last("act")).toEqual({ do: "act", id: "b", title: "shareLink" });
  });
  it("its own space and folder are marked, and choosing them does nothing", () => {
    tell();
    w.menu(w.row("Leaf"));
    w.choose("Move to Folder");
    expect([...document.querySelectorAll("[role=menuitem]:has(.on)")].map((e) => e.textContent!.replace("✓", ""))).toEqual(["Inner"]);
    const before = w.sent.length;
    w.choose("Inner");
    expect(w.sent.slice(before).filter((c) => c.do === "act")).toEqual([]);
  });
  it("a pinned tab and a favorite", () => {
    tell();
    expect(w.menu(w.row("Docs"))).toEqual(["Copy Link", "Share ▸", "—", "Change Icon…", "Rename…", "Edit Pinned URL…", "(Replace Pinned URL with Current)", "(Mute)", "Cast…", "—", "Open in Split View", "Duplicate", "Add to Favorites", "Move to ▸", "Move to Folder ▸", "—", "(Unload Tab)", "Remove Pin"]);
    w.choose("Edit Pinned URL…");
    expect(w.last("act")).toEqual({ do: "act", id: "p", title: "editPinned" });
    expect(w.menu(document.querySelector(".favorites button")!)).toEqual(["Copy Link", "Share ▸", "—", "Change Icon…", "Tile Color ▸", "Rename…", "Edit Pinned URL…", "(Replace Pinned URL with Current)", "(Mute)", "—", "Open in Split View", "Duplicate", "—", "Unload Tab", "Close Tab", "Remove Favorite"]);
  });
  it("a folder, and Tidy Tabs' header", () => {
    tell();
    expect(w.menu(w.row("Shelf"))).toEqual(["Open All in New Tabs", "—", "Change Icon…", "Rename…", "New Folder Inside", "Icon Color ▸", "—", "Share Folder…", "Duplicate", "Move to ▸", "—", "Delete Folder (archives tabs)"]);
    expect(w.menu(w.row("Tidied"))).toEqual(["Remove header"]);
    const before = w.sent.length;
    w.fire(w.face("Tidied"), "click", { detail: 1 });
    expect(w.sent.slice(before).some((c) => c.do === "toggleFolder")).toBe(false);
    [...w.row("Tidied").querySelectorAll<HTMLElement>(".close")].forEach((b) => b.click());
    expect(w.sent.filter((c) => c.do === "act").slice(-2)).toEqual([{ do: "act", id: "t", title: "createFolder" }, { do: "act", id: "t", title: "closeTabs" }]);
  });
  it("on cards, a group's are Dia's, with its colours", () => {
    tell({ cards: true, groups: { swatches, recents: [{ id: "#102030", css: "#102030" }], tabs: true } });
    expect(w.menu(w.row("Shelf"))).toEqual(["Open All in New Tabs", "—", "◉", "—", "Rename…", "Change Icon…", "—", "Unpin", "—", "New Tab in Group", "New Group", "—", "Separate Tabs", "Duplicate", "—", "Copy All Links", "Share Group…", "Move to ▸", "—", "Delete"]);
    document.querySelector<HTMLElement>("[aria-label=Green]")!.click();
    expect(w.last("act")).toEqual({ do: "act", id: "f", title: "colour:green" });
    expect(w.menu(w.row("Tidied"))).toEqual(["◉", "—", "Pin", "—", "New Tab in Group", "—", "Separate Tabs", "Duplicate", "—", "Copy All Links", "Share Group…", "—", "Close"]);
    document.querySelector<HTMLElement>(".wheel")!.click(); flushSync();
    expect([document.querySelector(".menu"), document.querySelector("[role=dialog] b")!.textContent]).toEqual([null, "Custom Color"]);
    document.querySelector<HTMLElement>("[role=dialog] .back")!.click(); flushSync();
    expect(document.querySelector("[role=dialog]")).toBeNull();
    expect(w.items(document.querySelector(".menu")!).slice(0, 3)).toEqual(["◉", "—", "Pin"]);
    const tab = w.menu(w.row("Beta"));
    expect(tab.slice(3, 5)).toEqual(["Change Icon…", "Tab Color ▸"]);
    expect(tab.slice(tab.indexOf("Duplicate"), -3)).toEqual(["Duplicate", "Add to Favorites", "New Group with Tab", "Move to Group ▸", "Move to ▸", "—"]);
  });
  it("a card is round an open group, in its colour, and its header has the chevron", () => {
    tell({ cards: true, groups: { swatches, recents: [] } });
    expect(document.querySelectorAll("nav .card")).toHaveLength(3);
    expect(w.row("Inner").closest(".card")!.parentElement!.closest(".card")).toBe(w.row("Shelf").closest(".card"));
    expect(w.row("Shelf").querySelector(".turn:not(.shut)")).not.toBeNull();
    expect(w.row("Shelf").querySelector(".close")).toBeNull();
  });
  it("a split", () => {
    const pane = (id: string) => row(id, id.toUpperCase());
    w.retell((s) => inSpace(s, { selectedTab: "x", today: [row("s", "2 Tabs", { folder: false, children: [pane("x"), pane("y")], split: { vertical: false, named: false, full: false } }), row("b", "Beta")] }));
    expect(w.menu(document.querySelector("nav .row.split")!)).toEqual(["Share Split View…", "—", "Separate All Tabs", "Add Tab…", "Convert to Vertical Split View", "—", "Tab Options", "X ▸", "Y ▸", "—", "Change Icon…", "Rename…", "—", "Duplicate", "Move to ▸", "—", "Archive Item", "Archive Tabs Below"]);
    // SidebarMenus' menu of a pane.
    w.choose("X");
    expect(w.items(document.querySelector(".menu .under")!)).toEqual(["Separate from Split View", "—", "Share ▸", "(Mute)", "Copy Link", "Copy link as Markdown", "—", "Archive Item"]);
  });
  it("Ctrl+Z in the name of a group just made takes it back, once nothing is typed", () => {
    tell({ renaming: "f" });
    const name = document.querySelector<HTMLInputElement>("nav input")!;
    name.value = "Sh"; w.key("z", 90, { ctrlKey: true }, name);
    expect(w.sent.some((c) => c.do === "act" && c.title === "undoNew")).toBe(false);
    name.value = "Shelf"; w.key("z", 90, { ctrlKey: true }, name);
    expect(w.last("act")).toEqual({ do: "act", id: "f", title: "undoNew" });
  });
  it("Ctrl+Z goes to the shell from the sidebar", () => {
    w.key("z", 90, { ctrlKey: true });
    expect(w.last("key")).toEqual({ do: "key", code: 90, modifiers: 1 });
  });
});
