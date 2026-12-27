// What is dragged onto the sidebar, off it, and along its dock.
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { css, mac, number } from "./mac";
import { inSpace, row, theWindow } from "./window";

/** What a drag carries, as each side of it reads it. */
function carrying(data: Record<string, string>) {
  return { types: Object.keys(data), getData: (type: string) => data[type] ?? "", setData(type: string, value: string) { data[type] = value; this.types = Object.keys(data); }, dropEffect: "none", effectAllowed: "all" };
}

describe("the sidebar", () => {
  const w = theWindow();
  const crab = "Yor — A calmer way to browse", color = "OKLCH Color Picker & Converter";
  const box = (e: Element, y = 0) => { e.getBoundingClientRect = () => ({ x: 0, y, width: 300, height: 40, left: 0, right: 300, top: y, bottom: y + 40 }) as DOMRect; return e; };
  const today = () => w.now.spaces[0]!.todayList;
  /** Over a row, that share of its height down, and let go there. */
  function letGo(title: string, share: number, data: ReturnType<typeof carrying>, at: MouseEventInit = {}) {
    const row = box(w.row(title));
    w.fire(row, "dragover", { clientY: 40 * share, clientX: 50, ...at }, { dataTransfer: data });
    const kept = w.fire(row, "dragover", { clientY: 40 * share, clientX: 50, ...at }, { dataTransfer: data }).defaultPrevented;
    w.fire(row, "drop", at, { dataTransfer: data });
    return kept;
  }

  it("takes a link where it is let go, with the words it was under", () => {
    expect(letGo(color, 0.1, carrying({ "text/uri-list": "# a note\r\nhttps://a.example/", "text/html": `<a href="https://a.example/">A <b>link</b></a>`, "text/plain": "https://a.example/" }))).toBe(true);
    expect(w.last("dropLink")).toEqual({ do: "dropLink", id: today(), n: 1, url: "https://a.example/", name: "A link" });
  });
  it("takes a text, and leaves a file's place to the engine", () => {
    letGo(crab, 0.9, carrying({ "text/plain": "two words" }));
    expect(w.last("dropLink")).toEqual({ do: "dropLink", id: today(), n: 1, text: "two words" });
    letGo(crab, 0.1, carrying({ Files: "" }));
    expect(w.last("dropFiles")).toEqual({ do: "dropFiles", id: today(), n: 0 });
  });
  it("puts it in a folder, at its top under an open one's name, and nowhere on a tab's middle", () => {
    const folder = w.now.spaces[0]!.pinned.find((r) => r.title === "Launch")!;
    letGo("Launch", 0.5, carrying({ "text/plain": "a" }));
    expect(w.last("dropLink")).toMatchObject({ id: folder.id, n: 0 });
    w.sent = [];
    letGo("Launch", 0.9, carrying({ "text/plain": "b" }));
    expect(w.last("dropLink")).toMatchObject({ id: folder.id, n: 0 });
    w.sent = [];
    expect(letGo(color, 0.5, carrying({ "text/plain": "c" }))).toBe(false);
    expect(w.sent).toEqual([]);
  });
  it("copies a tab dragged with Ctrl or Alt", () => {
    for (const [held, share] of [[{ ctrlKey: true }, 0.1], [{ altKey: true }, 0.9], [{}, 0.1]] as const) {
      const data = carrying({});
      w.fire(w.row(color), "dragstart", {}, { dataTransfer: data });
      letGo(crab, share, data, held);
      expect(w.last("moveItem")).toEqual({ do: "moveItem", id: expect.any(String), url: today(), n: expect.any(Number), ...("ctrlKey" in held || "altKey" in held ? { on: true } : {}) });
    }
  });
  it("shades the other list while a row would go to it, not its own", () => {
    const over = (from: string, to: string) => {
      const data = carrying({});
      w.fire(w.row(from), "dragstart", {}, { dataTransfer: data });
      w.fire(box(w.row(to)), "dragover", { clientY: 4, clientX: 50 }, { dataTransfer: data });
      const parts = [...document.querySelectorAll<HTMLElement>("section:not([inert]) .band")].map((e) => e.dataset.part);
      w.fire(w.row(from), "dragend", {}, { dataTransfer: data });
      return parts;
    };
    expect(over(color, crab)).toEqual([]);
    expect(over(color, "Launch")).toEqual(["pinned"]);
  });
  it("says where the favorites go while there are none, and takes the first", () => {
    const card = () => document.querySelector<HTMLElement>("section:not([inert]) .card"), space = () => w.now.spaces[0]!;
    const tell = (favoritesCard?: boolean) => w.retell((s) => ({ ...s, spaces: s.spaces.map((x, i) => (i ? x : { ...x, favorites: [], favoritesCard })) }));
    tell(true);
    expect(card()!.textContent).toContain("Drag to add Favorites");
    expect(card()!.querySelector("p")!.style.width).toBe("");   // Arc's own, for two lines
    card()!.querySelector("button")!.click(); flushSync();
    expect(w.last("act")).toEqual({ do: "act", id: space().id, title: "closeFavoritesCard" });
    w.fire(w.row(color), "dragstart", {}, { dataTransfer: carrying({}) });
    expect([card()!.classList.contains("dragging"), !!card()!.querySelector("button")]).toEqual([true, false]);
    w.fire(card()!, "dragover", {}, { dataTransfer: carrying({}) });
    expect(card()!.classList.contains("over")).toBe(true);
    w.fire(card()!, "drop", {}, { dataTransfer: carrying({}) });
    expect(w.last("moveItem")).toMatchObject({ url: space().favoritesList, n: 0 });
    // Closed, it comes back for a tab over the space's name, not for a folder.
    tell();
    expect(card()).toBeNull();
    const name = document.querySelector("section:not([inert]) h1")!;
    for (const [title, back] of [["Launch", false], [color, true]] as const) {
      w.fire(w.row(title), "dragstart", {}, { dataTransfer: carrying({}) });
      w.fire(name, "dragover", {}, { dataTransfer: carrying({}) });
      expect(!!card(), title).toBe(back);
      w.fire(w.row(title), "dragend", {}, { dataTransfer: carrying({}) });
    }
    expect(card()).toBeNull();
  });
  it("takes a tab of another window", () => {
    const id = w.now.spaces[1]!.today[0]!.id, data = carrying({ [`application/x-cra-row.${id.toLowerCase()}`]: "", "text/uri-list": "https://a.example/" });
    // The demo's ids are not all in capitals, as the shell's are.
    letGo(crab, 0.1, data);
    expect(w.last("moveItem")).toMatchObject({ id: id.toUpperCase(), url: today(), n: 0 });
    expect(w.last("dropLink")).toBeUndefined();
  });
  it("lets a tab out where nothing takes it, but not one that was taken", () => {
    const start = () => { const data = carrying({}); w.fire(w.row(color), "dragstart", {}, { dataTransfer: data }); return data; };
    w.fire(w.row(color), "dragend", { screenX: 1500, screenY: 700 }, { dataTransfer: start() });
    expect(w.last("tearOff")).toEqual({ do: "tearOff", id: expect.any(String), x: 1500, y: 700 });
    w.sent = [];
    w.fire(w.row(color), "dragend", { screenX: 1500, screenY: 700 }, { dataTransfer: { ...start(), dropEffect: "copy" } });
    expect(w.last("tearOff")).toBeUndefined();
    w.fire(w.row(color), "dragend", {}, { dataTransfer: start() });
    expect(w.last("tearOff")).toBeUndefined();
    w.fire(w.row("Launch"), "dragstart", {}, { dataTransfer: carrying({}) });
    w.fire(w.row("Launch"), "dragend", {}, { dataTransfer: carrying({}) });
    expect(w.last("tearOff")).toBeUndefined();
  });
  it("dims the row the pointer carries, draws Arc's ring and line where it lands, and says what a folder does with it [SidebarListMetrics, DropBadgeView]", async () => {
    w.fire(w.row(color), "dragstart", {}, { dataTransfer: carrying({}) });
    expect(w.row(color).classList.contains("dim"), "its picture is taken first").toBe(false);
    await new Promise((r) => setTimeout(r));
    flushSync();
    expect(w.row(color).classList.contains("dim"), "over no list yet").toBe(false);
    w.fire(box(w.row("Launch")), "dragover", { clientY: 20 }, { dataTransfer: carrying({}) });
    expect(w.row("Launch").querySelector(".drop")?.textContent).toBe("Move to Folder");
    expect(w.row(color).classList.contains("dim")).toBe(true);
    w.fire(w.row(color), "dragend", {}, { dataTransfer: carrying({}) });
    expect([w.row(color).classList.contains("dim"), !!w.row("Launch").querySelector(".drop")]).toEqual([false, false]);
    const list = mac("Sidebar/List/SpaceListView");
    expect(css("DropLine.svelte", ".insertion::before")).toContain(`left: calc(var(--rowLeading) - ${number(list, "dropLead")}px); right: ${number(list, "dropTrail")}px; height: ${number(list, "dropRing")}px;`);
    expect(css("DropLine.svelte", ".insertion.shown")).toContain(`opacity: ${number(list, "dropLineAlpha")};`);
  });
  it("opens a slot among the favorites under what is dragged over them [SpaceColumnView.dropSlot]", () => {
    const four = ["a", "b", "c"].map((id) => row(id, id));
    w.retell((s) => inSpace(s, { favorites: four }));
    const grid = document.querySelector<HTMLElement>(".favorites")!, order = () => [...grid.children].map((e) => (e as HTMLElement).style.order), title = w.now.spaces[0]!.today[0]!.title;
    grid.getBoundingClientRect = () => ({ x: 0, y: 0, width: 300, height: 47 }) as DOMRect;
    w.fire(w.row(title), "dragstart", {}, { dataTransfer: carrying({}) });
    w.fire(grid, "dragover", { clientX: 100, clientY: 20 }, { dataTransfer: carrying({}) });
    expect(order()).toEqual(["0", "2", "3", "1"]);
    w.fire(grid, "drop", {}, { dataTransfer: carrying({}) });
    expect(w.last("moveItem")).toMatchObject({ url: w.now.spaces[0]!.favoritesList, n: 1 });
    expect(order()).toEqual(["", "", ""]);
    // A favorite waits in the slot unseen, which stays as it leaves the tiles.
    w.fire(grid.children[0]!, "dragstart", {}, { dataTransfer: carrying({}) });
    w.fire(grid, "dragover", { clientX: 290, clientY: 20 }, { dataTransfer: carrying({}) });
    w.fire(grid, "dragleave", {}, { dataTransfer: carrying({}) });
    expect([order(), grid.children[0]!.classList.contains("waits")]).toEqual([["2", "0", "1"], true]);
    w.fire(grid.children[0]!, "dragend", {}, { dataTransfer: carrying({}) });
  });
});

describe("the dock", () => {
  const w = theWindow();
  const cell = (n: number) => document.querySelectorAll<HTMLElement>(".dock .space")[n]!;
  it("moves a tab to the space it is let go on, and opens one it is held over", () => {
    const [here, there] = w.now.spaces, id = here!.today[0]!.id, data = carrying({});
    w.fire(w.row(here!.today[0]!.title), "dragstart", {}, { dataTransfer: data });
    vi.useFakeTimers();
    w.fire(cell(1), "dragover", {}, { dataTransfer: data });
    // SpaceDock.dragSwitchDelay (#2320, item 24).
    vi.advanceTimersByTime(190);
    expect(w.last("focusSpace")).toBeUndefined();
    vi.advanceTimersByTime(20);
    vi.useRealTimers();
    flushSync();
    expect(w.last("focusSpace")).toEqual({ do: "focusSpace", id: there!.id });
    w.fire(cell(1), "drop", {}, { dataTransfer: data });
    expect(w.last("dropOnSpace")).toEqual({ do: "dropOnSpace", id, url: there!.id });
  });
  it("reorders its spaces by a drag, and takes a shaky click for one", () => {
    const id = w.now.spaces[0]!.id;
    cell(0).setPointerCapture = () => {};
    cell(0).getBoundingClientRect = () => ({ width: 34 }) as DOMRect;
    vi.useFakeTimers();
    w.fire(cell(0), "pointerdown", { clientX: 10, clientY: 10 });
    w.fire(cell(0), "pointermove", { clientX: 14, clientY: 10 });
    expect(cell(0).style.translate).toBe("4px");
    w.fire(cell(0), "pointerup");
    w.fire(cell(0), "click");
    expect(w.last("focusSpace")).toEqual({ do: "focusSpace", id });
    w.sent = [];
    w.fire(cell(0), "pointerdown", { clientX: 10, clientY: 10 });
    w.fire(cell(0), "pointermove", { clientX: 40, clientY: 10 });
    expect([cell(0), cell(1)].map((c) => c.style.translate)).toEqual(["30px", "-100%"]);
    w.fire(cell(0), "pointerup");
    w.fire(cell(0), "click");
    vi.advanceTimersByTime(160);
    vi.useRealTimers();
    flushSync();
    expect(w.last("library")).toEqual({ do: "library", title: "moveSpace", id, n: 1 });
    expect(w.last("focusSpace")).toBeUndefined();
  });
});
