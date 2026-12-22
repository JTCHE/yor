// Settings, the import and the first launch in windows of their own (Shell+Panel.swift).
import { describe, expect, it } from "vitest";
import type { ShellState } from "../src/host";
import { theWindow } from "./window";

describe("a window that is only Settings", () => {
  const w = theWindow();
  const only = (s: ShellState): ShellState => { w.tell({ do: "openSettings", title: "general" }); return { ...w.now, panel: "settings", caption: true }; };
  it("is Settings alone, with the system's close button", () => {
    w.retell(only);
    expect(document.querySelector("aside, main, .strip")).toBeNull();
    expect(document.querySelector(".veil.windowed [role=dialog]")).not.toBeNull();
    expect([...document.querySelectorAll("[data-caption]")].map((e) => e.getAttribute("data-caption"))).toEqual(["close"]);
    expect(document.querySelector("[aria-label='Close Settings']")).toBeNull();
    document.querySelector<HTMLElement>("[data-caption=close]")!.click();
    expect(w.last("closeWindow")).toBeDefined();
    // The engine learns where it can be dragged by, and where its button is.
    expect(w.last("drag")).toMatchObject({ at: [[0, 0, 0, 0]] });
    expect(w.last("windowButtons")).toMatchObject({ at: [[0, 0, 0, 0]] });
  });
  it("has the Mac's circles where those are the window's", () => {
    w.retell((s) => ({ ...only(s), caption: undefined }));
    expect(document.querySelectorAll(".lights button")).toHaveLength(1);
  });
  it("shows what a choice in it asks or says", () => {
    const tell = w.retell(only);
    tell({ ...w.now, toast: { n: 9, text: "Copied" } });
    expect(document.querySelector(".only output")!.textContent).toBe("Copied");
  });
});
