// Settings ▸ Design in the window. The numbers are CraCore's (DesktopAppearanceTests).
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { centring, iconSize, overflows, squeezed, widths } from "../src/dock";
import { favoriteColumns, favoriteGrid } from "../src/favorites";
import type { Look, SettingRow, ShellState } from "../src/host";
import { fill, mainColour, outline, rim, sample } from "../src/tints";
import fits from "./fit-samples.json";
import samples from "./tint-samples.json";
import { inSpace, theWindow } from "./window";

describe("what CraCore says", () => {
  it.each(samples)("the colours of $name", (s) => {
    expect(sample(s.rgba, s.side)).toEqual(s.sample);
    expect(mainColour(s.rgba) ?? null).toBe(s.main);
    for (const dark of [false, true]) {
      const it = dark ? s.dark : s.light;
      expect(rim(s.main ?? undefined, dark)).toEqual({ colour: it.rim, alpha: it.rimAlpha });
      expect(fill(s.main ?? undefined, dark)).toEqual({ colour: it.fill, alpha: it.fillAlpha });
      expect(outline(s.sample, dark)).toEqual(it.logo);
    }
  });
  // SpaceDock.scroll(centring:): Arc's row of more spaces than fit, promised in #2429.
  it("a dock of too many spaces is cut off, the open one in the middle", () => {
    const cells = widths(50, 20, 200);
    expect([cells[0], cells[20], overflows(cells, 200)]).toEqual([8, 22, true]);
    expect([0, 20, 49].map((i) => centring(i, widths(50, i, 200), 200))).toEqual([0, 20 * 8 + 11 - 100, 49 * 8 + 22 - 200]);
    const few = widths(5, 1, 200);
    expect([overflows(few, 200), centring(1, few, 200)]).toEqual([false, 0]);
  });
  it("the dock's cells", () => {
    for (const d of fits.dock) {
      expect(widths(d.count, 1, d.room, d.narrow)).toEqual(d.widths);
      expect(squeezed(d.count, d.room, d.narrow)).toBe(d.squeezed);
      expect(iconSize(d.widths.at(-1)!)).toBe(d.icon);
    }
  });
  it("the favorites in a narrow sidebar", () => {
    for (const [count, width, most, narrow, tall, columns, gap, height] of fits.tiles as number[][]) {
      expect(favoriteColumns(count!, width!, most, !!narrow)).toBe(columns);
      const grid = favoriteGrid(count!, width!, most, false, !!narrow, tall);
      expect([grid.gap, grid.height ?? tall]).toEqual([gap, height]);
    }
  });
});

describe("Settings ▸ Design", () => {
  const w = theWindow();
  const look = (l: Partial<Look>) => w.retell((s) => ({ ...s, look: { margin: 10, corner: 6, ...l } }));
  const win = () => document.querySelector<HTMLElement>(".window")!;
  it("changes the look's variables, and only those", () => {
    expect(win().style.getPropertyValue("--rowHeight")).toBe("");
    look({ css: { rowHeight: 32, contentInset: 0, contentCornerRadius: 0 }, margin: 0, corner: 0, fills: true });
    expect(win().style.getPropertyValue("--rowHeight")).toBe("32px");
    expect(document.querySelector("main")!.classList.contains("fills")).toBe(true);
  });
  it("lights the open tab, in the space's own light", () => {
    const lit = (top: string) => ({ top, bottom: "#000", glow: "#0003", blur: 30, drop: 0.5 });
    look({ glow: { light: lit("#ffffffb3"), dark: lit("#12121280") } });
    const section = document.querySelector<HTMLElement>("section.glows")!, dark = w.now.spaces.find((s) => s.id === w.now.focusedSpace)!.palette.dark;
    expect(section.style.getPropertyValue("--litTop")).toBe(dark ? "#12121280" : "#ffffffb3");
    expect(section.style.getPropertyValue("--lit")).toBe("0 0.5px 30px #0003");
    expect(section.querySelectorAll(".row.selected > .lit").length).toBe(1);
  });
  it("fades what isn't loaded", () => {
    w.retell((s) => inSpace(s, { favorites: s.spaces[0]!.favorites.map((f, i) => ({ ...f, faded: !i })), today: s.spaces[0]!.today.map((r, i) => ({ ...r, faded: i === 1 })) }));
    expect(document.querySelectorAll(".favorites button.faded").length).toBe(1);
    expect(document.querySelectorAll("nav .row.faded").length).toBe(1);
  });
  it("gives the open favorite its site's rim, or all its logo's colours", () => {
    const open = (s: ShellState) => inSpace(s, { selectedTab: s.spaces[0]!.favorites[0]!.id });
    const tile = () => document.querySelector<HTMLElement>(".favorites button.selected")!.style;
    w.retell(open);
    const dark = w.now.spaces.find((s) => s.id === w.now.focusedSpace)!.palette.dark;
    expect(tile().getPropertyValue("--rim")).toBe(dark ? "#FFFFFF" : "#000000");
    expect(tile().getPropertyValue("--rimAlpha")).toBe(dark ? "0.14" : "0.17");
    look({ logoOutline: true });
    expect(tile().getPropertyValue("--rim")).toContain("conic-gradient(");
    expect(tile().getPropertyValue("--rimAlpha")).toBe("0.72");
  });
  it("paints a favorite's tile from its menu", () => {
    const id = w.now.spaces[0]!.favorites[0]!.id;
    w.menu(document.querySelector(".favorites button")!);
    w.choose("Tile Color", "Red");
    expect(w.last("act")).toEqual({ do: "act", id, title: "tile:#FF453A" });
    w.retell((s) => inSpace(s, { favorites: s.spaces[0]!.favorites.map((f, i) => (i ? f : { ...f, tile: "#123456" })) }));
    const tile = document.querySelector<HTMLElement>(".favorites button.painted")!;
    expect(tile.style.getPropertyValue("--tile")).toBe("#123456");
    // White over a dark one.
    expect(tile.style.getPropertyValue("--shade")).toBe("rgb(255 255 255 / 0.12)");
    w.menu(tile);
    w.choose("Tile Color");
    expect(w.items(document.querySelector(".menu.under")!)).toContain("Custom✓");
    w.choose("Other Color…");
    expect(document.querySelector(".menu")).toBeNull();
    // Cra's picker, on the tile's colour.
    const hex = document.querySelector<HTMLInputElement>("[aria-label='Hex value']")!;
    expect(hex.value).toBe("#123456");
    hex.value = "abcdef";
    w.fire(hex, "input"); w.key("Enter", 13, {}, hex);
    expect(w.last("act")).toEqual({ do: "act", id, title: "tile:#ABCDEF" });
    expect(document.querySelector(".recent")).toBeNull();
  });
  it("has three sliders in a row, and a menu that takes several ticks", () => {
    const rows: SettingRow[] = [
      { id: "tabSize", title: "Tab size", detail: "", value: "", lines: [{ id: "tabHeight", title: "Height", detail: "", value: "40", range: [28, 44] }, { id: "cornerRoundness", title: "Corners", detail: "", value: "100", range: [0, 200], step: 10, unit: "%" }] },
      { id: "fadeUnloadedTabs", title: "Fade", detail: "", value: "pinned", ticks: true, options: [{ value: "off", title: "Off" }, { value: "favorites", title: "Favorites", rule: true }, { value: "pinned", title: "Pinned tabs" }] },
    ];
    w.retell((s) => ({ ...s, settings: { page: "sidebar", tab: "design", tabs: [{ id: "design", title: "Design", first: "sidebar", pages: [] }], sections: [{ rows }] } }));
    const [height, corners] = [...document.querySelectorAll<HTMLInputElement>("[data-row=tabSize] input")];
    expect(corners!.step).toBe("10");
    expect(corners!.nextElementSibling!.textContent).toBe("100%");
    height!.value = "32";
    height!.dispatchEvent(new Event("input", { bubbles: true }));
    expect(w.last("setSetting")).toEqual({ do: "setSetting", title: "tabHeight", url: "32" });
    const tick = (n: number) => { document.querySelectorAll<HTMLElement>("[role=menuitemcheckbox]")[n]!.click(); return (w.last("setSetting") as { url?: string }).url; };
    expect(document.querySelector(".ticks summary")!.textContent).toBe("Pinned tabs");
    expect(tick(1)).toBe("favorites,pinned");
    expect(tick(2)).toBe("off");
    expect(tick(0)).toBe("off");
  });
  it("puts the sidebar on the right, under Windows' buttons", () => {
    const floating = { placed: false, edge: 0.3, spring: [1134, 54, 9.1], margin: 5, corner: 12 };
    const tell = w.retell((s) => ({ ...s, caption: true, sidebar: true, sidebarWidth: 264, addressInBar: false, navigationInBar: false, look: { margin: 10, corner: 6, right: true } }));
    const main = () => document.querySelector("main")!, strip = () => document.querySelector<HTMLElement>(".strip")!, header = () => document.querySelector("aside header")!;
    expect(win().classList.contains("right")).toBe(true);
    // The page has the window's whole height, and the strip over it ends where the sidebar starts.
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    expect([strip().style.left, strip().style.right]).toEqual(["0px", "264px"]);
    // Its own row is lower where the buttons leave it no room.
    expect([...header().classList]).toEqual(expect.arrayContaining(["topped", "lowered"]));
    tell({ ...w.now, sidebarWidth: 320 });
    expect(header().classList.contains("lowered")).toBe(false);
    // Hidden, the buttons are over the page again.
    tell({ ...w.now, sidebar: false });
    expect(win().style.getPropertyValue("--pageTop")).toBe("32px");
    expect(strip().style.right).toBe("0px");
    tell({ ...w.now, floating });
    expect(document.querySelector("aside.floating")!.classList.contains("right")).toBe(true);
    const handle = document.querySelector<HTMLElement>(".handle.floating")!;
    expect([handle.style.left, handle.style.right]).toEqual(["", "319px"]);
    expect(main().classList.contains("alone")).toBe(true);
  });
  it("leaves the screen to the page of a full screen window", () => {
    const tell = w.retell((s) => ({ ...s, caption: true, sidebar: true }));
    expect(document.querySelectorAll("[data-caption]").length).toBe(3);
    tell({ ...w.now, fullScreen: true });
    expect(document.querySelector("[data-caption]")).toBeNull();
    expect(document.querySelector(".strip")).toBeNull();
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    tell({ ...w.now, sidebar: false, look: { margin: 0, corner: 0, fills: true, css: { contentInset: 0, contentCornerRadius: 0 } } });
    expect(win().style.getPropertyValue("--pageTop")).toBe("0px");
    expect(w.last("pageBounds")).toMatchObject({ corner: 0 });
  });
  it("shows a group by its first tab's icon, whose picker has the folder too", () => {
    const [folder] = w.now.spaces[0]!.pinned.filter((r) => r.folder);
    const as = (look: object) => w.retell((s) => ({ ...s, spaces: s.spaces.map((sp) => ({ ...sp, pinned: sp.pinned.map((r) => (r.id === folder!.id ? { ...r, look } : r)) })) }) as ShellState);
    as({ logo: { icon: "AAAA" }, picks: "picked" });
    const icon = () => document.querySelector(`[data-icon="sidebar ${folder!.id}"]`)!;
    expect(icon().tagName).toBe("IMG");
    w.menu(w.row(folder!.title));
    w.choose("Change Icon…");
    const picker = document.querySelector(".popover.group")!;
    expect([...picker.querySelectorAll(".look [role=radio]")].map((b) => [b.textContent, b.getAttribute("aria-checked")])).toEqual([["Tab's Logo", "false"], ["Folder", "false"]]);
    (picker.querySelectorAll(".look button")[1] as HTMLElement).click(); flushSync();
    expect(w.last("setIcon")).toEqual({ do: "setIcon", id: folder!.id, title: "folder" });
    as({ logo: { empty: true }, picks: "logo" });
    expect(icon().classList.contains("slot")).toBe(true);
    as({});
    expect(icon().classList.contains("folder")).toBe(true);
  });
  it("offers a folder emoji with More folder icons, and its place", () => {
    const [folder] = w.now.spaces[0]!.pinned.filter((r) => r.folder);
    const as = (look: object) => w.retell((s) => ({ ...s, spaces: s.spaces.map((sp) => ({ ...sp, pinned: sp.pinned.map((r) => (r.id === folder!.id ? { ...r, look } : r)) })) }) as ShellState);
    as({});
    w.menu(w.row(folder!.title));
    w.choose("Change Icon…");
    expect([!!document.querySelector(".popover .look"), !!document.querySelector(".popover .tabs")]).toEqual([false, false]);
    document.querySelector(".popover")!.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true })); flushSync();
    as({ replaces: false });
    w.menu(w.row(folder!.title));
    w.choose("Change Icon…");
    const picker = document.querySelector(".popover.group")!, place = () => [...picker.querySelectorAll<HTMLElement>(".look [role=radio]")];
    expect([...picker.querySelectorAll(".top [role=radio]")].map((b) => b.textContent)).toEqual(["Emoji", "Icon"]);
    expect(place().map((b) => [b.textContent, b.getAttribute("aria-checked")])).toEqual([["Inside Folder", "true"], ["Replace Folder", "false"]]);
    place()[1]!.click(); flushSync();
    expect([w.last("tintIcon"), !!document.querySelector(".popover")]).toEqual([{ do: "tintIcon", id: folder!.id, on: true }, true]);
    picker.querySelector<HTMLElement>("[data-emoji]")!.click(); flushSync();
    expect(w.last("setIcon")).toEqual({ do: "setIcon", id: folder!.id, title: `emoji:${picker.querySelector("[data-emoji]")!.getAttribute("data-emoji")}` });
  });
  it("has the page's profile in a Little Window's address, and its menu", () => {
    const little = { id: "P", url: "http://a.test/", card: false, host: "a.test", insecure: true, space: "Space", chevron: false, tones: { light: false }, extensions: [], extensionsOpen: false };
    const tell = w.retell((s) => ({ ...s, little }) as unknown as ShellState);
    expect([document.querySelector(".chip"), !!document.querySelector(".search.insecure")]).toEqual([null, true]);
    tell({ ...w.now, little: { ...little, profile: "Work", profiles: [{ name: "Default", on: false }, { id: "W", name: "Work", on: true }] } } as unknown as ShellState);
    const chip = document.querySelector<HTMLElement>(".chip")!;
    // The padlock goes before the address.
    expect([chip.textContent, !!document.querySelector(".search"), !!document.querySelector(".address .lock svg")]).toEqual(["Work", false, true]);
    chip.click(); flushSync();
    expect(w.last("little")).toBeUndefined();
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Default", "Work✓"]);
    w.fingers({ phase: "began", touch: true });
    document.querySelector("header")!.dispatchEvent(new WheelEvent("wheel", { deltaX: 40, bubbles: true }));
    w.fingers({ phase: "ended", touch: true });
    expect(w.sent.filter((c) => c.do === "little").map((c) => [(c as { title: string }).title, (c as { x?: number }).x])).toEqual([["swipeBegan", undefined], ["swipe", -40], ["swipeEnded", undefined]]);
    w.choose("Default");
    expect(w.last("little")).toEqual({ do: "little", title: "profile" });
    tell({ ...w.now, little: undefined });
  });
  it("tells the shell of two fingers beside a Peek", () => {
    const peek = { id: "P", url: "https://a.test/", title: "A", phase: "shown", fill: "red", ink: "red" };
    const tell = w.retell((s) => ({ ...s, peek }) as unknown as ShellState), told = () => w.sent.filter((c) => c.do === "peek");
    const moves = (on: Element) => { on.dispatchEvent(new WheelEvent("wheel", { deltaX: -30, deltaY: 2, bubbles: true })); };
    w.sent.length = 0;
    moves(document.querySelector("main")!);
    w.fingers({ phase: "began", touch: false });
    moves(document.querySelector("main")!);
    expect(told()).toEqual([]);
    w.fingers({ phase: "began", touch: true });
    moves(document.querySelector("main")!);
    moves(document.querySelector("[data-peek]")!);
    moves(document.querySelector("aside")!);
    w.fingers({ phase: "ended", touch: true });
    expect(told()).toEqual([{ do: "peek", id: "P", title: "swipeBegan" }, { do: "peek", id: "P", title: "swipe", x: 30, y: -2 }, { do: "peek", id: "P", title: "swipeEnded" }]);
    tell({ ...w.now, peek: undefined });
  });
  it("moves a Peek's card, the engine's page and the hole for it with the fingers, and back", async () => {
    const peek = { id: "P", url: "https://a.test/", title: "A", phase: "shown", fill: "red", ink: "red" };
    const tell = w.retell((s) => ({ ...s, peek }) as unknown as ShellState), card = () => document.querySelector<HTMLElement>("[data-peek]")!.style.left;
    const home = card(), hole = document.querySelector<HTMLElement>(".grounds")!.style.clipPath;
    w.fingers({ phase: "began", touch: true });
    w.fire(document.querySelector("main")!, "wheel", {}, { deltaX: -200, deltaY: 0 });
    expect(w.last("peekTug")).toMatchObject({ x: 12, y: 0.988 });
    expect(card()).not.toBe(home);
    expect(document.querySelector<HTMLElement>(".grounds")!.style.clipPath).not.toBe(hole);
    w.fingers({ phase: "ended", touch: true });
    await vi.waitFor(() => { flushSync(); expect(card()).toBe(home); });
    expect(w.last("peekTug")).toMatchObject({ x: 0, y: 1 });
    tell({ ...w.now, peek: undefined });
  });
  it("rings the tab the switcher brought", () => {
    const id = w.now.spaces[0]!.today.find((r) => !r.split && !r.folder)!.id;
    const tell = w.retell((s) => ({ ...s, switcherRing: id }));
    expect(document.querySelectorAll("aside .ringed").length).toBe(1);
    tell({ ...w.now, switcherRing: undefined });
    expect(document.querySelectorAll("aside .ringed").length).toBe(0);
  });
  it("Edit Ad Block Filters… opens the person's own filters, which Done keeps and Cancel drops", () => {
    w.tell({ do: "openSettings", title: "privacy" });
    w.tell({ do: "setSetting", title: "blockLists", url: "" });
    const lists = w.now.settings!.blockLists!, edited = (edits: number) => ({ ...w.now, settings: { ...w.now.settings!, blockLists: { ...lists, personal: "||ads.example^\n", edits } } }) as ShellState;
    const tell = w.retell(() => edited(1)), box = () => document.querySelector<HTMLTextAreaElement>("[aria-label='Custom filters']")!;
    const type = () => { box().value = "||ads.example^\n||more.example^"; box().dispatchEvent(new Event("input", { bubbles: true })); flushSync(); };
    const push = (title: string) => { [...document.querySelectorAll<HTMLElement>("[aria-label='Block lists'] button")].find((b) => b.textContent === title)!.click(); flushSync(); };
    expect(box().value).toBe("||ads.example^\n");
    type();
    push("Cancel");
    expect([box(), w.last("blockLists")]).toEqual([null, undefined]);
    tell(edited(2));
    type();
    push("Done");
    expect(w.sent.slice(-2)).toEqual([{ do: "blockLists", title: "personal", url: "||ads.example^\n||more.example^" }, { do: "blockLists", title: "close" }]);
  });
  it("Settings lists the pinned tabs that can have keys, and says why some weren't taken", () => {
    w.tell({ do: "openSettings", title: "shortcuts" });
    const pin = { id: "pinnedTab:A", name: "Mail", detail: "Home · mail.example", keys: ["Ctrl+Alt+M"], gone: false }, gone = { id: "pinnedTab:B", name: "Unavailable Tab", detail: "", keys: ["Ctrl+Alt+N"], gone: true };
    const settings = (more: object = {}) => ({ ...w.now.settings!, pinShortcuts: { groups: [{ title: "Favorites", rows: [pin] }, { title: "Unavailable Tabs", rows: [gone] }], current: pin.id }, ...more });
    const tell = w.retell((s) => ({ ...s, settings: settings() }) as ShellState);
    const radio = (n: number) => { document.querySelectorAll<HTMLElement>("[aria-label='Shortcut Type'] button")[n]!.click(); flushSync(); };
    const names = () => [...document.querySelectorAll(".list .command")].map((e) => e.textContent), detail = () => document.querySelector(".detail")!.textContent!;
    expect(names()).not.toContain("MailHome · mail.example");
    radio(1);
    expect(names()).toEqual(["MailHome · mail.example", "Unavailable Tab"]);
    expect(detail()).toContain("Jump to this tab from any space.");
    expect([...document.querySelectorAll<HTMLButtonElement>(".chip")].map((c) => c.disabled)).toEqual([false, true]);
    const chip = document.querySelector<HTMLElement>(".chip")!;
    chip.click();
    flushSync();
    w.key("t", 84, { ctrlKey: true }, chip);
    expect(w.last("setShortcut")).toEqual({ do: "setShortcut", title: pin.id, n: 84, x: 1 });
    tell({ ...w.now, settings: settings({ shortcutNote: { id: pin.id, text: "“New Tab…” already uses this shortcut." } }) } as ShellState);
    expect(document.querySelector(".detail [role=alert]")!.textContent).toContain("already uses");
    const search = document.querySelector<HTMLInputElement>(".list input")!;
    search.value = "unavail";
    search.dispatchEvent(new Event("input", { bubbles: true }));
    flushSync();
    expect(names()).toEqual(["Unavailable Tab"]);
    document.querySelectorAll<HTMLElement>(".list .command")[0]!.click();
    flushSync();
    expect([detail().includes("inactive"), document.querySelector(".detail [role=alert]")]).toEqual([true, null]);
    [...document.querySelectorAll<HTMLElement>(".detail button")].find((b) => b.textContent === "Remove Shortcut")!.click();
    expect(w.last("resetShortcut")).toEqual({ do: "resetShortcut", title: gone.id });
    radio(0);
    expect(names()).not.toContain("Unavailable Tab");
  });
  it("draws a site's search in its colour", () => {
    window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
    const bar = { placeholder: "", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 5, selection: "red", fieldSelection: "red" };
    const tell = w.retell((s) => ({ ...s, bar }) as ShellState);
    expect(document.querySelector(".glow")).toBeNull();
    tell({ ...w.now, bar: { ...bar, scope: "YouTube", scopeLook: { pill: "rgb(255, 0, 0)", highlight: "rgb(255, 0, 0)", fill: "rgb(70, 30, 30)" } } } as ShellState);
    const box = document.querySelector<HTMLElement>(".bar[role=dialog]")!;
    expect([box.style.getPropertyValue("--pill"), box.style.backgroundColor]).toEqual(["rgb(255, 0, 0)", "rgb(70, 30, 30)"]);
    expect([box.classList.contains("dips"), !!document.querySelector(".glow"), !!box.querySelector(".wash")]).toEqual([true, true, true]);
    tell({ ...w.now, bar } as ShellState);
    expect([box.classList.contains("again"), !!document.querySelector(".glow"), box.style.backgroundColor]).toEqual([true, false, ""]);
    tell({ ...w.now, bar: undefined });
  });
  it("takes a divider by 18 px, over the pages' edges", () => {
    const pane = (id: string, x: number) => ({ id, title: id, frame: { x, y: 0, width: 426, height: 758 }, focused: x === 0, empty: false, options: [] });
    const tell = w.retell((s) => ({ ...s, panes: { panes: [pane("P1", 0), pane("P2", 436)], pins: [], dividers: [{ frame: { x: 426, y: 0, width: 10, height: 758 }, sideways: true }], grab: 4, pill: 0, pillHover: 0, glow: false } }) as never);
    const divider = document.querySelector<HTMLElement>(".divider")!;
    expect([divider.style.left, divider.style.width, divider.style.height]).toEqual(["422px", "18px", "758px"]);
    expect((w.last("notice") as { at: number[][] }).at.length).toBe(1);
    tell({ ...w.now, panes: undefined });
  });
  it("has a sheet of its own for the sites kept light", () => {
    const tell = w.retell((s) => ({ ...s, settings: { page: "pages", tab: "design", tabs: [{ id: "design", title: "Design", pages: [] }], sections: [], keepActive: { title: "Sites kept light", subtitle: "sub", empty: "none yet", footnote: "foot", sites: [], open: [] } } as never }));
    const sheet = document.querySelector("[role=dialog][aria-label='Sites kept light']")!;
    expect(["h2", "small", ".empty", ".foot"].map((e) => sheet.querySelector(e)!.textContent)).toEqual(["Sites kept light", "sub", "none yet", "foot"]);
    tell({ ...w.now, settings: undefined });
  });
  it("hides the title bar until it is needed", () => {
    const tell = w.retell((s) => ({ ...s, caption: true, sidebar: false, sidebarWidth: 264, hidesTitle: true, floatBar: { out: false, ms: [160, 120], title: true } }));
    // The page has its room, and what was in it is away.
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    expect(document.querySelector("[data-caption]")).toBeNull();
    expect(document.querySelector(".nav.top")).toBeNull();
    expect(w.last("barArea")).toMatchObject({ n: 32 });
    tell({ ...w.now, floatBar: { out: true, ms: [160, 120], title: true } });
    expect(document.querySelectorAll(".titleBar .hang [data-caption]").length).toBe(3);
    expect(document.querySelectorAll(".titleBar .hang .nav.top").length).toBe(1);
    expect(document.querySelector<HTMLElement>(".titleBar")!.style.left).toBe("0px");
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    expect((w.last("notice") as { at: number[][] }).at.length).toBe(1);
    // Beside the sidebar, which has the buttons of its own.
    tell({ ...w.now, sidebar: true });
    expect(document.querySelector<HTMLElement>(".titleBar")!.style.left).toBe("264px");
    expect(document.querySelector(".titleBar .nav.top")).toBeNull();
    tell({ ...w.now, floatBar: { out: false, ms: [160, 120], title: true } });
    expect(document.querySelector(".hang")).toBeNull();
    // A sidebar at the right has the window's buttons over it.
    tell({ ...w.now, look: { margin: 10, corner: 6, right: true } });
    expect(document.querySelectorAll("[data-caption]").length).toBe(3);
    tell({ ...w.now, look: undefined, hidesTitle: undefined, floatBar: undefined });
    expect(win().style.getPropertyValue("--pageTop")).toBe("32px");
  });
  it("leaves no bar behind when the window's buttons go elsewhere while it is out", async () => {
    const out = { sidebar: true, sidebarWidth: 264, hidesTitle: true, floatBar: { out: true, ms: [160, 120], title: true } };
    const tell = w.retell((s) => ({ ...s, caption: true, addressInBar: false, navigationInBar: false, ...out }));
    for (const next of [{ sideButtons: true }, {}]) {
      tell({ ...w.now, ...out, sideButtons: undefined });
      expect(document.querySelectorAll(".titleBar [data-caption]").length).toBe(3);
      tell({ ...w.now, hidesTitle: undefined, floatBar: undefined, ...next });
      await vi.waitFor(() => expect([document.querySelector(".titleBar"), document.querySelectorAll("[data-caption]").length]).toEqual([null, 3]));
    }
  });
  it("has the window's buttons at the sidebar's top", () => {
    const floating = { placed: false, edge: 0.3, spring: [1134, 54, 9.1], margin: 5, corner: 12 };
    const names = (which: string) => [...document.querySelectorAll<HTMLElement>(`${which} [data-caption]`)].map((e) => e.dataset.caption);
    const three = ["minimize", "maximize", "close"], header = () => document.querySelector("aside header")!;
    const tell = w.retell((s) => ({ ...s, caption: true, sidebar: true, sidebarWidth: 264, addressInBar: false, navigationInBar: false, sideButtons: true }));
    // The page starts at the window's top, and its own row is under the buttons where they leave it no room.
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    expect([names("aside header"), names("").length]).toEqual([three, 3]);
    expect([...header().classList]).toEqual(expect.arrayContaining(["led", "lowered"]));
    expect(document.querySelector("header .caption")!.classList.contains("left")).toBe(true);
    expect((w.last("windowButtons") as { names?: string[] }).names).toEqual(three);
    tell({ ...w.now, sidebarWidth: 320 });
    expect(header().classList.contains("lowered")).toBe(false);
    document.querySelector<HTMLElement>("header [data-caption=close]")!.click();
    expect(w.last("closeWindow")).toEqual({ do: "closeWindow" });
    // They go with it, and come back over the page.
    tell({ ...w.now, sidebar: false });
    expect([names("").length, document.querySelectorAll(".nav.top").length]).toEqual([0, 0]);
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    tell({ ...w.now, floating });
    expect(names("aside.floating header")).toEqual(three);
    // At the right they stay at the right.
    tell({ ...w.now, floating: undefined, sidebar: true, look: { margin: 10, corner: 6, right: true } });
    expect([names("aside header"), document.querySelector("header .caption")!.classList.contains("right")]).toEqual([three, true]);
    expect(document.querySelector<HTMLElement>(".strip")!.style.right).toBe("320px");
    // In full screen there are none.
    tell({ ...w.now, look: undefined, sideButtons: undefined, fullScreen: true });
    expect(names("")).toEqual([]);
  });
  it("draws the desktop's own buttons, its order and only those it has", () => {
    const look = (name: "close" | "minimize", width: number) => ({ name, width, size: [24, 24] as [number, number], active: { normal: `data:${name}`, hovered: `data:${name}-over` }, away: { normal: `data:${name}-away` } });
    const tell = w.retell((s) => ({ ...s, caption: true, sidebar: true, sidebarWidth: 264, addressInBar: false, navigationInBar: false, sideButtons: true }));
    const drawn = () => [...document.querySelectorAll<HTMLImageElement>("[data-caption] img")].map((e) => e.getAttribute("src"));
    const place = (more: object) => { w.place({ active: true, maximized: false, hovered: "", pressed: "", ...more }); flushSync(); };
    try {
      w.captions({ restored: [look("close", 34), look("minimize", 30)], ink: "dark" });
      expect([drawn(), document.querySelector("[data-caption] svg")]).toEqual([["data:close", "data:minimize"], null]);
      expect((w.last("windowButtons") as { names?: string[] }).names).toEqual(["close", "minimize"]);
      // They take less of the row, which needs no line of its own.
      expect(win().style.getPropertyValue("--captionWidths")).toBe("64px");
      expect(document.querySelector("aside header")!.classList.contains("lowered")).toBe(false);
      place({ hovered: "close" });
      expect(drawn()).toEqual(["data:close-over", "data:minimize"]);
      place({ hovered: "minimize", pressed: "minimize" });
      expect(drawn()).toEqual(["data:close", "data:minimize-over"]);
      place({ active: false });
      expect(drawn()).toEqual(["data:close-away", "data:minimize-away"]);
      // Maximized, until its own are drawn, they are the same.
      place({ maximized: true });
      expect(drawn().length).toBe(2);
      // Dark glyphs over a dark space are turned light, and painted ones are left alone.
      const dark = (yes: boolean): ShellState => ({ ...w.now, spaces: w.now.spaces.map((s) => ({ ...s, palette: { ...s.palette, dark: yes } })) });
      const over = () => document.querySelectorAll("[data-caption] img.over").length;
      tell(dark(false));
      expect(over()).toBe(0);
      tell(dark(true));
      expect(over()).toBe(2);
      w.captions({ restored: [look("close", 34)] });
      expect([over(), drawn().length]).toEqual([0, 1]);
      // A desktop with none: Windows'.
    } finally { w.captions({}); }
    expect([drawn().length, document.querySelectorAll("[data-caption] svg").length]).toEqual([0, 3]);
    tell({ ...w.now, sideButtons: undefined });
  });
  it("hides the page's bar until it is needed", () => {
    const bar = { left: [], right: [], lead: "", host: "one.test", path: "", loading: false };
    const panes = (s: ShellState, floats: boolean) => ({ ...s, caption: true, addressInBar: true, navigationInBar: true,
      panes: { panes: [{ id: s.spaces[0]!.selectedTab!, title: "One", frame: { x: 0, y: 0, width: 862, height: 758 }, focused: true, empty: false, bar, floats: floats || undefined, options: [] }], pins: [], dividers: [], pill: 0, pillHover: 0, glow: false },
      floatBar: floats ? { out: false, ms: [160, 120] } : undefined }) as ShellState;
    const tell = w.retell((s) => panes(s, false));
    expect(document.querySelectorAll("[data-bar]").length).toBe(1);
    // With its bar the page's top has the window's buttons; without it they have a strip of their own.
    expect(win().style.getPropertyValue("--pageTop")).toBe("10px");
    tell(panes(w.now, true));
    expect(document.querySelector("[data-bar]")).toBeNull();
    expect(win().style.getPropertyValue("--pageTop")).toBe("32px");
    expect(w.last("barArea")).toMatchObject({ n: 32 });
    const now = panes(w.now, true);
    tell({ ...now, floatBar: { out: true, ms: [160, 120] } });
    expect(document.querySelector(".hang [data-bar]")!.textContent).toContain("one.test");
    // The interface is over the page there, and takes its clicks.
    expect((w.last("notice") as { at: number[][] }).at.length).toBe(1);
    tell({ ...now, floatBar: { out: false, ms: [160, 120] } });
    expect(document.querySelector(".hang")).toBeNull();
  });
});
