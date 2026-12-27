import { flushSync } from "svelte";
import { expect, it, vi } from "vitest";
import { landing, thrown } from "../src/flight";
import type { Command, LibraryState, ShellState } from "../src/host";
import { css } from "./mac";
import { theWindow } from "./window";

const w = theWindow();
const library: LibraryState = { page: "downloads", query: "", chips: [], days: [], more: false, canClear: false } as never;
const downloads = (d: ShellState["downloads"]) => w.retell((s) => ({ ...s, downloads: d }));

it("a downloaded picture shows itself, and a file goes out with the pointer", () => {
  downloads({ rows: [{ id: "p", name: "b.png", line: "", picture: "file", path: "/d/b.png", stamp: 7, menu: [] }, { id: "z", name: "a.zip", line: "", picture: "file", path: "/d/a.zip", menu: [] }] });
  const rows = () => [...document.querySelectorAll<HTMLElement>("ul[aria-label=Downloads] .row")], src = (i: number) => rows()[i]!.querySelector("img")!.getAttribute("src")!;
  expect(src(0)).toBe("./media/thumb.png?size=80&t=7&path=%2Fd%2Fb.png");
  expect(src(1)).toContain("chrome://fileicon/");
  rows()[0]!.querySelector("img")!.dispatchEvent(new Event("error"));
  flushSync();
  expect(src(0)).toContain("chrome://fileicon/");
  expect(w.fire(rows()[1]!, "dragstart").defaultPrevented).toBe(true);
  expect(w.last("downloadAct")).toEqual({ do: "downloadAct", title: "drag", url: "z" });
  // With its whole card, as it looks under the pointer (#1747).
  expect(w.last("dragFrom")).toEqual({ do: "dragFrom", at: [[0, 0, 0, 0]], corner: 10 });
  expect(css("Downloads.svelte", ".row")).toContain("border-radius: 10px");
});

it("a file goes out of the Library too, with its picture (24)", () => {
  const file = (id: string, path?: string) => ({ id, title: id, detail: "", download: { id, name: id, line: "", picture: "file" as const, path, menu: [] } });
  w.retell((s) => ({ ...s, library: { ...library, page: "downloads", days: [{ day: "Today", rows: [file("here", "/d/a.zip"), file("gone")] }] } }));
  const rows = () => [...document.querySelectorAll<HTMLElement>(".list .open")];
  expect(rows().map((r) => r.draggable)).toEqual([true, false]);
  expect(w.fire(rows()[0]!, "dragstart").defaultPrevented).toBe(true);
  expect(w.sent.slice(-2)).toEqual([{ do: "dragFrom", at: [[0, 0, 0, 0]], corner: 6 }, { do: "downloadAct", title: "drag", url: "here" }]);
  const media = { enabled: true, folders: [], pictureMenu: [], videoMenu: [], files: [{ path: "/p/a.png", name: "a.png", video: false, age: "", stamp: 1 }, { path: "/p/b.png", name: "b.png", video: false, age: "", stamp: 1, cloud: true }] };
  w.retell((s) => ({ ...s, library: { ...library, page: "media", media } }));
  const tiles = [...document.querySelectorAll<HTMLElement>(".tile")];
  w.sent = [];
  for (const tile of tiles) expect(w.fire(tile, "dragstart").defaultPrevented).toBe(true);
  expect(w.sent.filter((c) => c.do !== "dragFrom"), "not one that is only online").toEqual([{ do: "library", title: "mediaDrag", url: "/p/a.png" }]);
});

it("a renamed file says so for 8 seconds, but not from under the pointer", () => {
  vi.useFakeTimers();
  try {
    downloads({ renamed: { n: 3, old: "a.zip", new: "b.zip" } });
    const card = document.querySelector<HTMLElement>("[aria-label='Download renamed to: b.zip']")!, closes: Command = { do: "downloadRenamed", title: "close", n: 3 };
    expect(card.querySelector("s")!.textContent).toBe("a.zip");
    card.querySelector<HTMLElement>("[aria-label='Revert to original name']")!.click();
    expect(w.last("downloadRenamed")).toEqual({ do: "downloadRenamed", title: "undo", n: 3 });
    card.dispatchEvent(new MouseEvent("pointerenter"));
    vi.advanceTimersByTime(20_000);
    expect(w.sent).not.toContainEqual(closes);
    card.dispatchEvent(new MouseEvent("pointerleave"));
    vi.advanceTimersByTime(8000);
    expect(w.last("downloadRenamed")).toEqual(closes);
  } finally { vi.useRealTimers(); }
});

it("a download is thrown at the Library button, 90 px over the higher end", () => {
  const path = thrown({ x: 900, y: 200 }, { x: 30, y: 900 }), top = path.apexTime / path.duration, end = path.at(1);
  expect(path.apexTime).toBeCloseTo(Math.sqrt(180 / 2630), 6);
  expect(path.at(0)).toMatchObject({ x: 900, y: 200, size: 32, opacity: 0, turn: -45 });
  expect(path.at(top).y).toBeCloseTo(110, 6);
  expect(path.at(top).size).toBeCloseTo(48, 6);
  [end.x - 30, end.y - 900, end.size - 10, end.turn].forEach((v) => expect(v).toBeCloseTo(0, 6));
});

it("with the sidebar hidden, a button comes in for it to land on, and leaves 2 s later unless the pointer is on it", () => {
  vi.useFakeTimers();
  try {
    const flight = { n: 1, x: 40, y: 50 }, button = () => document.querySelector<HTMLElement>(".landing"), pass = (ms: number) => { vi.advanceTimersByTime(ms); flushSync(); };
    downloads({ flight });
    expect(button()).toBeNull();
    const hidden = (more: Partial<ShellState> = {}) => w.retell((s) => ({ ...s, sidebar: false, floating: undefined, library: undefined, downloads: { flight }, ...more }) as ShellState);
    const tell = hidden();
    expect(button()!.style.width).toBe("46px");
    expect(button()!.querySelector("button")!.getAttribute("aria-label")).toBe("View Library");
    // Nothing flies here: it lands at once, with its badge.
    expect(button()!.querySelector(".badge")).not.toBeNull();
    button()!.dispatchEvent(new MouseEvent("pointerenter"));
    tell({ ...w.now, downloads: {} });
    pass(5000);
    expect(button()).not.toBeNull();
    button()!.dispatchEvent(new MouseEvent("pointerleave"));
    pass(landing.stays);
    expect(button()).toBeNull();
    // Told again meanwhile, the same flight is no other download.
    downloads({ flight: { ...flight, n: 2 } });
    const again = hidden({ downloads: { flight: { ...flight, n: 2 } } });
    pass(landing.stays / 2);
    again({ ...w.now, downloads: { flight: { ...flight, n: 2 } } });
    pass(landing.stays / 2);
    expect(button()).toBeNull();
    flight.n = 3;
    hidden();
    button()!.querySelector("button")!.click();
    flushSync();
    expect(w.last("library")).toEqual({ do: "library", title: "show", url: "downloads" });
    expect(button()).toBeNull();
    hidden({ page: { ...w.now.page, full: true } } as Partial<ShellState>);
    expect(button()).toBeNull();
  } finally { vi.useRealTimers(); }
});

it("over a landing button it stops at the badge's size", () => {
  expect(thrown({ x: 900, y: 200 }, { x: 30, y: 900 }, landing.badge).at(1).size).toBeCloseTo(21, 6);
});
