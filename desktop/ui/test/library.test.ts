// The Library's archive and downloads, and the notices and the sheet that go with them (upstream's #2320).
import { expect, it, vi } from "vitest";
import { flushSync } from "svelte";
import { theWindow } from "./window";

const w = theWindow();
const shelf = () => document.querySelector<HTMLElement>("aside[aria-label=Library]")!, row = (title: string) => [...shelf().querySelectorAll<HTMLElement>(".row")].find((r) => r.querySelector(".title")!.textContent === title)!;
const over = () => document.querySelector<HTMLElement>("[role=dialog]"), name = () => over()?.querySelector("strong")!.textContent;

it("a click on a downloaded picture grows it out of its row, any other file opens", async () => {
  w.tell({ do: "library", title: "show", url: "downloads" });
  const base = w.now.library!, file = (n: string) => ({ id: n, title: n, detail: "", download: { id: n, name: n, line: "", picture: "file" as const, path: `/d/${n}`, menu: [] } });
  const picture = (n: string, stamp: number) => ({ path: `/d/${n}`, name: n, video: false, age: "1 minute ago", stamp });
  const tell = w.retell((s) => ({ ...s, library: { ...base, days: [{ day: "Today", rows: [file("Dog.png"), file("Notes.txt"), file("Cat.png")] }], pictures: [picture("Dog.png", 2), picture("Cat.png", 1)] } }));
  w.fire(row("Notes.txt").querySelector(".open")!, "click");
  expect(w.sent.at(-1)).toEqual({ do: "downloadAct", title: "open", url: "Notes.txt" });
  expect(over()).toBeNull();
  w.fire(row("Cat.png").querySelector(".open")!, "click");
  expect(name()).toBe("Cat.png");
  expect(over()!.querySelector(".picture")!.getAttribute("src")).toBe("./media/thumb.png?size=2048&t=1&path=%2Fd%2FCat.png"); // drawn by the engine, wherever it is
  w.key("ArrowLeft", 37);
  expect(name()).toBe("Dog.png");
  expect(over()!.querySelector<HTMLButtonElement>("[aria-label=Previous]")!.disabled).toBe(true);
  tell({ ...w.now, library: { ...w.now.library!, pictures: [picture("Cat.png", 1)] } }); // hidden from the list
  expect(name()).toBe("Cat.png");
  w.key("Escape", 27);
  await vi.waitFor(() => { flushSync(); expect(over()).toBeNull(); });
  expect(shelf()).toBeTruthy();
});

it("a page previewed from the archive joins no split", () => {
  const peek = { id: "P", url: "https://a.test/", title: "A", phase: "shown" as const, fill: "#fff", ink: "#000" };
  const tell = w.retell((s) => ({ ...s, peek }));
  expect(document.querySelector("[aria-label='Add To Split']")).toBeTruthy();
  tell({ ...w.now, peek: { ...peek, library: true } });
  expect([...document.querySelectorAll("[aria-label=Close], [aria-label=Expand], [aria-label='Add To Split']")].map((e) => e.getAttribute("aria-label"))).toEqual(["Close", "Expand"]);
});

it("a notice may name keys, in a cap", () => {
  w.retell((s) => ({ ...s, toast: { n: 7, text: "Space deleted! Use", key: "Ctrl+Z", after: "to undo." } }));
  expect(document.querySelector("output kbd")!.textContent).toBe("Ctrl+Z");
  expect(document.querySelector("output")!.textContent).toBe("Space deleted! UseCtrl+Zto undo.");
});

it("Clear Archive's sheet has the archive box", () => {
  w.retell((s) => ({ ...s, dialog: { title: "Are you sure you’d like to Clear Archive?", message: "This action is permanent.", lines: [], icon: "archive", requiresInput: false, held: false, spacing: [38.5, 16, 18, 38], width: 450, outset: 10.5,
    buttons: [{ n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Clear Archive", key: "↩", style: "destructive", leading: false }] } }));
  expect(document.querySelector("[role=alertdialog] svg.password")).toBeTruthy();
});
