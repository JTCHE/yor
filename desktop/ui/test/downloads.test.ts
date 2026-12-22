import { flushSync } from "svelte";
import { expect, it, vi } from "vitest";
import { thrown } from "../src/flight";
import type { Command, ShellState } from "../src/host";
import { theWindow } from "./window";

const w = theWindow();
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
