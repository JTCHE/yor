// What the pointer's rest brings in the sidebar: help, a tab's card, and the way back to the open tab.
import { flushSync } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { cardTop, caps, measures, past, placed, renameHint, site } from "../src/hangs";
import type { Row, ShellState } from "../src/host";
import tipsText from "../src/Tips.svelte?raw";
import { theWindow } from "./window";

describe("a bubble", () => {
  const room = { w: 1000, h: 700 }, size = { w: 100, h: 28 }, box = { x: 100, y: 100, width: 32, height: 32 };
  it("goes where Arc puts it", () => {
    expect(placed("corner", box, { x: 0, y: 0 }, size, room)).toEqual({ x: 124, y: 123, over: false, points: true });
    expect(placed("pointer", box, { x: 110, y: 105 }, size, room)).toEqual({ x: 123, y: 119, over: false, points: true });
    expect(placed("above", box, { x: 0, y: 0 }, size, room)).toEqual({ x: 66, y: 68.25, over: false, points: false });
    expect(placed("trailing", box, { x: 0, y: 0 }, size, room)).toEqual({ x: 135.5, y: 102, over: false, points: false });
  });
  it("stays in the window, over the pointer when there is no room under it", () => {
    expect(placed("pointer", box, { x: 990, y: 690 }, size, room)).toEqual({ x: 896, y: 655, over: true, points: true });
    // A button's no longer lies on it once the window's edge pushed it along (#1815).
    expect(placed("corner", { ...box, x: 980 }, { x: 0, y: 0 }, size, room)).toMatchObject({ x: 896, points: false });
    expect(placed("above", { ...box, x: 0 }, { x: 0, y: 0 }, size, room).x).toBe(4);
  });
  it("shows a cap for each key", () => {
    expect(caps("Ctrl+Shift+T")).toEqual(["Ctrl", "Shift", "T"]);
    expect(caps("Ctrl++")).toEqual(["Ctrl", "+"]);
    expect(caps()).toEqual([]);
  });
  it("says one tab can be renamed", () => {
    expect(renameHint("a", false)).toEqual({ shows: true, hinted: "a" });
    expect(renameHint("b", false, "a")).toEqual({ shows: false, hinted: "a" });
    expect(renameHint("a", true, "a")).toEqual({ shows: false, hinted: undefined });
  });
});

it("a card stays in the window, and names its site", () => {
  expect([cardTop(300, 90, 700), cardTop(30, 90, 700), cardTop(690, 90, 700)]).toEqual([255, 18, 592]);
  expect([site("https://www.a.example/b"), site("chrome://newtab/"), site(undefined)]).toEqual(["a.example", undefined, undefined]);
});
it("a row is past an edge only wholly", () => {
  const list = { top: 100, bottom: 200 };
  expect([past({ top: 60, bottom: 100 }, list), past({ top: 61, bottom: 101 }, list), past({ top: 200, bottom: 240 }, list), past({ top: 0, bottom: 9 }, { top: 5, bottom: 5 })]).toEqual(["top", undefined, "bottom", undefined]);
});

describe("the sidebar", () => {
  const w = theWindow();
  const crab = "Yor — A calmer way to browse", color = "OKLCH Color Picker & Converter";
  beforeEach(() => { vi.useFakeTimers(); });
  afterEach(() => { vi.useRealTimers(); });
  const over = (on: Element) => w.fire(on, "pointermove", { clientX: 40, clientY: 40 });
  const wait = (ms: number) => { vi.advanceTimersByTime(ms); flushSync(); };
  const said = () => [...document.querySelectorAll(".tip[role=tooltip]")].at(-1)?.querySelector("b")?.textContent;
  const card = () => document.querySelector(".tabCard");
  const cards = () => w.retell((s: ShellState) => ({ ...s, tabCards: true }));

  it("lists a closed folder's tabs beside it, and takes the keys", () => {
    const at = (s: ShellState) => s.spaces[0]!.pinned.find((r) => r.folder && r.children.some((c) => !c.folder))!;
    const folder = at(w.now), tabs = folder.children.filter((c) => !c.folder && !c.split);
    const closed = (s: ShellState): ShellState => ({ ...s, folderPreviews: true, spaces: s.spaces.map((sp) => ({ ...sp, pinned: sp.pinned.map((r) => (r.id === folder.id ? { ...r, expanded: false, count: tabs.length } : r)) })) });
    const tell = w.retell(closed), face = () => w.row(folder.title).querySelector(".open")!;
    over(face());
    wait(370);
    expect(w.last("folderPreview")).toBeUndefined();
    wait(20);
    expect(w.last("folderPreview")).toEqual({ do: "folderPreview", title: "open", id: folder.id, on: false });
    const preview = { id: folder.id, title: folder.title, tabs: tabs.map((c, i) => ({ id: c.id, age: `${i + 1} hours ago` })), adds: true, height: 200 };
    tell({ ...w.now, folderPreview: preview });
    const box = document.querySelector<HTMLElement>(".folderPreview")!, field = box.querySelector("input")!, names = () => [...box.querySelectorAll("b")].map((b) => b.textContent);
    expect([document.activeElement === field, box.style.width, box.style.height, field.placeholder]).toEqual([true, "240px", "200px", `Search ${folder.title}…`]);
    expect(names()).toEqual([...tabs.map((c) => c.title), "New Tab"]);
    expect(box.querySelector("small")!.textContent).toBe("1 hours ago");
    // Round from the first to the last, which is New Tab.
    w.key("ArrowUp", 38, {}, field);
    expect(box.querySelector(".lit b")!.textContent).toBe("New Tab");
    w.key("Enter", 13, {}, field);
    expect(w.last("act")).toEqual({ do: "act", id: folder.id, title: "newTabInGroup" });
    field.value = "nothing at all"; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    expect([names(), box.querySelector("p")?.textContent]).toEqual([["New Tab"], "No tabs matching that search 🤔"]);
    field.value = tabs[0]!.title.slice(0, 4); field.dispatchEvent(new Event("input", { bubbles: true })); flushSync();
    // Typed in, it stays without the pointer.
    w.fire(document.body, "pointermove");
    w.sent.length = 0;
    wait(500);
    expect(w.last("folderPreview")).toBeUndefined();
    expect(w.menu(box.querySelector(".tab")!)).toEqual(["Copy Link", "Open in Split View", "Duplicate", "—", "Archive"]);
    w.choose("Duplicate");
    expect(w.last("folderPreview")).toEqual({ do: "folderPreview", title: "duplicate", id: tabs[0]!.id });
    w.key("Escape", 27, {}, field);
    expect(w.last("folderPreview")).toEqual({ do: "folderPreview", title: "close" });
    tell({ ...w.now, folderPreview: undefined, folderPreviews: undefined });
    w.sent.length = 0;
    over(w.face(color)); over(face());
    wait(500);
    expect(w.last("folderPreview")).toBeUndefined();
  });
  it("lists a Split View as one row, with its icons side by side (#2488)", () => {
    const at = w.now.spaces[0]!.pinned.find((r) => r.folder && r.children.some((c) => !c.folder))!;
    const [a, b] = [{ ...w.now.spaces[0]!.today[0]!, id: "pa", title: "Docs", url: "https://docs.test/" }, { ...w.now.spaces[0]!.today[0]!, id: "pb", title: "Chat", url: "https://chat.test/", unread: true }];
    const split = { ...a, id: "duo", title: "Docs", split: { vertical: false, named: false, full: false }, children: [a, b] };
    const row = { id: "duo", age: "Just now", split: { panes: ["pa", "pb"], titles: ["Docs", "Chat"], tip: "Docs\nChat", opens: "pb" } };
    const tell = w.retell((s) => ({ ...s, spaces: s.spaces.map((sp) => ({ ...sp, pinned: sp.pinned.map((r) => (r.id === at.id ? { ...r, expanded: false, children: [split] } : r)) })) }));
    tell({ ...w.now, folderPreview: { id: at.id, title: at.title, tabs: [row], adds: false, height: 98 } });
    const box = document.querySelector<HTMLElement>(".folderPreview")!, tab = () => box.querySelector<HTMLElement>(".tab");
    expect([box.querySelectorAll(".tab").length, tab()!.querySelectorAll("i").length, [...tab()!.querySelectorAll("b")].map((n) => n.textContent), tab()!.title, tab()!.querySelectorAll("em").length]).toEqual([1, 2, ["Docs", "Chat"], "Docs\nChat", 1]);
    const field = box.querySelector("input")!, find = (text: string) => { field.value = text; field.dispatchEvent(new Event("input", { bubbles: true })); flushSync(); return !!tab(); };
    expect(["chat docs", "chat.test", "mail"].map(find)).toEqual([true, true, false]);
    find("");
    expect(w.menu(tab()!)).toEqual(["Copy Links", "Duplicate", "—", "Archive"]);
    w.choose("Copy Links");
    expect(w.last("folderPreview")).toEqual({ do: "folderPreview", title: "copyLinks", id: "duo" });
    w.fire(tab()!, "click");
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: "pb" });
    tell({ ...w.now, folderPreview: undefined });
  });
  it("shows what the system's own bubbles would say, keys apart, and gives the title back", () => {
    const back = document.querySelector<HTMLElement>("aside [aria-label=Back]")!, bubble = () => document.querySelector("[role=tooltip]");
    w.retell((s) => ({ ...s, back: true, tipKeys: { ...s.tipKeys, goBack: "Ctrl+[" } }));
    const now = document.querySelector<HTMLElement>("aside [aria-label=Back]")!;
    expect(back.isConnected).toBe(false);
    expect(now.title).toBe("Go Back (Ctrl+[)");
    now.getBoundingClientRect = () => new DOMRect(100, 100, 20, 20);
    over(now);
    // The system shows nothing for a control without one.
    expect(now.hasAttribute("title")).toBe(false);
    wait(1600);
    expect([bubble()!.querySelector("b")!.textContent, ...[...bubble()!.querySelectorAll("kbd")].map((k) => k.textContent)]).toEqual(["Go Back", "Ctrl", "["]);
    expect(bubble()!.classList.contains("points")).toBe(true);
    over(document.querySelector("main")!);
    expect(now.title).toBe("Go Back (Ctrl+[)");
    expect(bubble()).toBeNull();
  });
  it("in Settings too, though what is under it is quiet", () => {
    w.tell({ do: "openSettings", title: "general" });
    w.retell((s) => s);
    const find = document.querySelector<HTMLElement>(".veil [title^='Search Settings']")!;
    over(find);
    wait(1600);
    expect(document.querySelector("[role=tooltip] b")!.textContent).toBe("Search Settings");
    over(document.querySelector("aside .new")!);
    expect(document.querySelector("[role=tooltip]")).toBeNull();
  });
  it("goes when the pointer leaves the folder and the list", () => {
    const folder = w.now.spaces[0]!.pinned.find((r) => r.folder)!;
    w.retell((s) => ({ ...s, folderPreviews: true, folderPreview: { id: folder.id, title: "", tabs: [], adds: false, height: 98 }, spaces: s.spaces.map((sp) => ({ ...sp, pinned: sp.pinned.map((r) => (r.id === folder.id ? { ...r, expanded: false, count: 1 } : r)) })) }));
    over(w.row(folder.title).querySelector(".open")!);
    over(w.face(color));
    wait(90);
    expect(w.last("folderPreview")).toBeUndefined();
    wait(20);
    expect(w.last("folderPreview")).toEqual({ do: "folderPreview", title: "close" });
  });
  it("shows what a favorite's site has, and the meeting to join", () => {
    const [cal, other] = w.now.spaces[0]!.favorites, tiles = () => [...document.querySelectorAll<HTMLElement>(".favorites button")];
    const link = [{ id: "never", title: "Never", on: true }];
    const favorite = (f: Row): Row => (f.id === cal!.id ? { ...f, previews: true, countdown: "12m", calendar: { on: true, status: "Last fetch: Just now", hover: true, countdown: true, link } } : f);
    const tell = w.retell((s) => ({ ...s, spaces: s.spaces.map((sp, i) => (i ? sp : { ...sp, selectedTab: "none", favorites: sp.favorites.map(favorite) })) }));
    const find = () => document.querySelector<HTMLElement>(".sitePreview"), said = () => w.sent.filter((c) => c.do === "sitePreview").map((c) => (c as { title: string }).title);
    expect(tiles()[0]!.querySelector("small")!.textContent).toBe("12m");
    w.sent.length = 0;
    over(tiles()[0]!);
    expect(w.last("sitePreview")).toEqual({ do: "sitePreview", title: "hover", id: cal!.id });
    const day = { id: cal!.id, kind: "day" as const, beside: false, height: 255, hours: ["12 AM", "1 AM"], now: 525, scroll: 491, plus: { title: "New Event", url: "https://c.test/new" }, gear: { fetched: "Last fetch: Just now", off: "Disable Live Calendar" },
      events: [{ title: "Call", time: "9:00 – 9:20", top: 378, height: 14, column: 1, columns: 2, past: false, compact: true, url: "https://c.test/e", join: "https://zoom.us/j/1" }] };
    tell({ ...w.now, sitePreview: day });
    wait(240);
    expect(find()).toBeNull();
    wait(20);
    expect(find()!.querySelector(".day")).toBeNull();
    const event = find()!.querySelector<HTMLElement>(".event")!;
    expect([find()!.style.width, find()!.style.height, event.style.top, event.style.left, event.style.height]).toEqual(["238px", "255px", "379px", "50%", "12px"]);
    // Told again with the rest of the window, the day stays where it was scrolled to.
    const hours = find()!.querySelector<HTMLElement>(".scroll")!;
    expect(hours.scrollTop).toBe(491);
    hours.scrollTop = 120;
    tell({ ...w.now, sitePreview: { ...day } });
    expect(hours.isConnected && hours.scrollTop).toBe(120);
    find()!.querySelector<HTMLElement>(".gear")!.click(); flushSync();
    expect(w.items(document.querySelector(".menu")!)).toEqual(["(Last fetch: Just now)", "Refresh", "—", "Disable Live Calendar"]);
    w.choose("Refresh");
    expect(said()).toEqual(["hover", "refresh"]);
    find()!.querySelector<HTMLElement>(".join")!.click(); flushSync();
    expect([w.last("sitePreview"), find()]).toEqual([{ do: "sitePreview", title: "join", id: cal!.id, url: "https://zoom.us/j/1" }, null]);
    // Left for a tile with no card.
    over(tiles()[1]!); over(tiles()[0]!);
    wait(260);
    expect(find()).not.toBeNull();
    over(tiles()[1]!);
    wait(140);
    expect(find()).not.toBeNull();
    wait(20);
    expect([w.last("sitePreview"), find(), other!.previews]).toEqual([{ do: "sitePreview", title: "close" }, null, undefined]);
    expect(w.menu(tiles()[0]!)[0]).toBe("Live Calendar ▸");
    w.key("Escape", 27);

    tell({ ...w.now, sitePreview: undefined, meeting: { id: cal!.id, title: "Stand-up", time: "In 2 min · 9:00 – 9:20" } });
    expect(find()!.textContent).toContain("Stand-upIn 2 min");
    find()!.querySelector<HTMLElement>(".dismiss")!.click();
    expect(w.last("meeting")).toEqual({ do: "meeting", title: "dismiss" });
  });
  it("shows a pinned tab's pull request, mail and pages", () => {
    const tab = w.now.spaces[0]!.pinned.find((r) => !r.folder && !r.split && r.id !== w.now.spaces[0]!.selectedTab)!;
    const tell = w.retell((s) => ({ ...s, tabCards: true, spaces: s.spaces.map((sp) => ({ ...sp, pinned: sp.pinned.map((r) => (r.id === tab.id ? { ...r, previews: true } : r)) })) }));
    const card = (more: Partial<NonNullable<ShellState["sitePreview"]>>) => { tell({ ...w.now, sitePreview: { id: tab.id, beside: true, kind: "empty", ...more } }); return document.querySelector<HTMLElement>(".sitePreview")!; };
    over(w.face(tab.title));
    wait(260);
    expect(document.querySelector(".tabCard")).toBeNull();
    const pull = card({ kind: "pull", text: "Fix it", pull: { url: "https://github.com/a/b/pull/1", line: "a/b#1", draft: true, states: true, waits: true, checks: "failed", done: "3/5", failing: ["lint"], more: "and 1 more", labels: [{ name: "bug", color: "red", ink: "red" }], extra: 2 } });
    // What is in the card isn't styled as the card.
    expect(pull.querySelector(".pull")).toBeNull();
    expect([...pull.querySelectorAll(".state, .failing, em, .extra")].map((n) => n.textContent!.trim())).toEqual(["Draft", "3/5", "lint", "bug", "+2"]);
    expect(card({ kind: "empty", text: "Nothing", leaf: true }).textContent!.trim()).toBe("Nothing🍃");
    expect(card({ kind: "pages", height: 77.5, rows: [{ title: "Roadmap", age: "2m", url: "https://linear.app/a" }] }).querySelector(".page")!.textContent).toContain("Roadmap");
    card({ kind: "mails", height: 84, rows: [{ title: "Ada", subject: "Lunch", text: "At one", age: "3h", url: "https://m.test/1" }] }).querySelector<HTMLElement>(".mail")!.click();
    expect(w.last("sitePreview")).toEqual({ do: "sitePreview", title: "open", id: tab.id, url: "https://m.test/1" });
  });
  it("has a dot on a favorite with something unread, and its menu's row", () => {
    const tile = () => document.querySelector<HTMLElement>(".favorites button")!;
    w.retell((s) => ({ ...s, spaces: s.spaces.map((sp) => ({ ...sp, favorites: sp.favorites.map((f, i) => (i ? f : { ...f, badge: ["#EA4335", "#EA4335"], badges: true })) })) }));
    expect(document.querySelectorAll(".favorites .dot").length).toBe(1);
    expect(w.menu(tile())[0]).toBe("Show Unread Badge✓");
    w.choose("Show Unread Badge");
    expect((w.last("act") as { title: string }).title).toBe("unreadBadge");
  });
  it("has a tab's name after 1.5 s, and says once that it can be renamed", () => {
    over(w.face(color));
    wait(1490);
    expect(said()).toBeUndefined();
    wait(20);
    expect(said()).toBe(color);
    expect(document.querySelector(".tip small")!.textContent).toBe("Double-click to rename");
    w.fire(w.face(color), "pointerdown");
    wait(100);
    expect(said()).toBeUndefined();
  });
  it("shows the next button's at once, but never a tab's", () => {
    const tell = w.retell((s) => ({ ...s, tipKeys: { space1: "Ctrl+1" } }));
    void tell;
    const cells = document.querySelectorAll(".dock .space");
    over(cells[0]!);
    wait(560);
    expect(said()).toBe(w.now.spaces[0]!.title);
    expect([...document.querySelectorAll(".tip kbd")].map((k) => k.textContent)).toEqual(["Ctrl", "1"]);
    over(cells[1]!);
    expect(said()).toBe(w.now.spaces[1]!.title);
    over(w.face(crab));
    wait(100);
    expect(said()).toBeUndefined();
  });
  it("speaks for the smallest control, and not over a menu", () => {
    over(w.row(color).querySelector(".close")!);
    wait(1610);
    expect(said()).toBe("Archive this tab");
    w.menu(w.row(color));
    wait(100);
    expect(said()).toBeUndefined();
  });

  it("has no card but with the setting, and then no name", () => {
    over(w.face(color));
    wait(300);
    expect(card()).toBeNull();
    cards();
    over(w.face(color));
    wait(240);
    expect(card()).toBeNull();
    wait(20);
    expect(card()!.querySelector("b")!.textContent).toBe(color);
    wait(2000);
    expect(said()).toBeUndefined();
  });
  it("does what its card's buttons say", () => {
    cards();
    const id = w.now.spaces[0]!.today.find((r) => r.title === color)!.id;
    const press = (name: string) => { over(w.row(crab)); over(w.face(color)); wait(260); card()!.querySelector<HTMLElement>(`[aria-label="${name}"]`)!.click(); flushSync(); expect(card()).toBeNull(); };
    press("Pin Tab");
    expect(w.last("pinTab")).toEqual({ do: "pinTab", id });
    press("Add to Favorites");
    expect(w.last("favoriteTab")).toEqual({ do: "favoriteTab", id });
    press("Open in Split View");
    expect(w.last("act")).toEqual({ do: "act", id, title: "openInSplit" });
  });
  it("unpins from a pinned tab's card, and adds a pane from the open one's", () => {
    cards();
    const named = (title: string) => { over(w.face(title)); wait(260); return [...card()!.querySelectorAll("[aria-label]")].map((e) => e.getAttribute("aria-label")); };
    expect(named("Hacker News")).toEqual(["Unpin Tab", "Add to Favorites", "Open in Split View"]);
    w.fire(w.face(crab), "pointerdown");
    expect(named(crab)).toEqual(["Pin Tab", "Add to Favorites", "Add Split View"]);
  });
  it("keeps the card under the pointer, and lets it go 0.15 s after, or at a press", () => {
    cards();
    over(w.face(color));
    wait(260);
    w.fire(document.querySelector(".address, header")!, "pointermove");
    wait(100);
    w.fire(card()!, "pointerenter", { bubbles: false });
    wait(500);
    expect(card()).not.toBeNull();
    w.fire(card()!, "pointerleave", { bubbles: false });
    wait(160);
    expect(card()).toBeNull();
    over(w.face(color));
    wait(260);
    expect(card()).not.toBeNull();
    w.fire(w.face(color), "pointerdown");
    expect(card()).toBeNull();
  });

  it("has a way back to the open tab once it is scrolled away", () => {
    vi.useRealTimers();
    const nav = document.querySelector<HTMLElement>("section:not([inert]) nav")!, row = document.querySelector("nav [aria-current=page]")!.closest(".row")!;
    const at = (e: Element, top: number, height: number) => { e.getBoundingClientRect = () => ({ x: 0, y: top, top, bottom: top + height, left: 0, right: 300, width: 300, height }) as DOMRect; };
    const find = () => document.querySelector<HTMLElement>("[aria-label='Scroll to the open tab']");
    at(nav, 100, 200);
    at(row, 150, 40);
    w.fire(nav, "scroll");
    expect(find()).toBeNull();
    at(row, 20, 40);
    w.fire(nav, "scroll");
    expect(find()).not.toBeNull();
    find()!.click();
    flushSync();
    at(row, 180, 40);
    w.fire(nav, "scroll");
    expect(find()).toBeNull();
  });
});

it("the measures are CraCore's", () => { expect([measures.jump.side, measures.tip.tabMs, measures.cardMs.show]).toEqual([28, 1500, 250]); });

describe("a tip's keys", () => {
  const w = theWindow();
  beforeEach(() => { vi.useFakeTimers(); });
  afterEach(() => { vi.useRealTimers(); });
  const wait = (ms: number) => { vi.advanceTimersByTime(ms); flushSync(); };
  const tips = () => document.querySelectorAll(".tip[role=tooltip]").length, down = () => [...document.querySelectorAll(".tip kbd")].map((k) => k.classList.contains("down"));
  const over = (on: Element) => w.fire(on, "pointermove", { clientX: 40, clientY: 40 });

  it("go down as they are held, and its shortcut sends it away until the pointer comes back", () => {
    const tell = w.retell((s) => s), library = document.querySelector("[aria-label='Library']")!, keys = w.now.tipKeys!.openLibrary!;
    const told = (tip: object) => tell({ ...w.now, tip: { keys, held: 0, ...tip } });
    over(library);
    wait(1700);
    expect(w.last("tip")).toEqual({ do: "tip", text: keys, n: 0 });
    expect(down()).toEqual([false, false, false]);
    w.key("Control", 17, { ctrlKey: true });
    expect(w.last("tipKey")).toEqual({ do: "tipKey", n: 17, x: 1, on: true });
    told({ held: 1 });
    expect(down()).toEqual([true, false, false]);
    // In a tenth of a second [TooltipKeys.sink].
    expect(tipsText).toContain("transition: padding 0.1s ease-in-out, line-height 0.1s ease-in-out;");
    told({ held: 5 });
    expect(down()).toEqual([true, true, false]);
    told({ held: 5, fired: true });
    expect(down()).toEqual([true, true, true]);
    wait(190);
    expect(tips()).toBe(1);
    wait(20);
    expect(w.last("tip")).toEqual({ do: "tip" });
    tell({ ...w.now, tip: undefined });
    wait(400);
    over(library);
    wait(3000);
    expect(tips()).toBe(0);
    over(document.body);
    over(library);
    wait(1700);
    expect(tips()).toBe(1);
    told({ gone: true });
    wait(100);
    expect(tips()).toBe(0);
  });
});
