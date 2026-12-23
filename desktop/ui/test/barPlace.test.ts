// The numbers are CommandBarPlacementTests', whose y grows upward (#2320).
import { expect, it } from "vitest";
import { overPane } from "../src/barPlace";
import { theWindow } from "./window";
import type { ShellState } from "../src/host";

const w = theWindow();

it("in a split the address's bar is over its pane", () => {
  const window = { width: 1204, height: 840 }, left = { x: 228, y: 9, width: 477, height: 741 }, right = { ...left, x: 715 };
  expect(overPane(left, window, 766)).toEqual({ left: 228 + 238.5 - 383, top: 9 + 370.5 - 168.5 });
  expect(overPane(right, window, 766).left).toBe(1204 - 80 - 766);
});

it("over a stacked pane the whole list stays in the window", () => {
  const window = { width: 1200, height: 700 }, pane = { x: 240, width: 950, height: 335 };
  expect(overPane({ ...pane, y: 10 }, window, 766).top).toBe(80);
  expect(overPane({ ...pane, y: 355 }, window, 766).top).toBe(700 - 80 - 328.5);
});

it("a small window keeps it in its middle", () => {
  expect(overPane({ x: 350, y: 10, width: 340, height: 430 }, { width: 700, height: 450 }, 620)).toEqual({ left: 40, top: 56.5 });
});

it("the window puts it there, and a new tab's in the middle", () => {
  const pane = (id: string, x: number) => ({ id, title: id, frame: { x, y: 0, width: 426, height: 758 }, focused: x === 0, empty: false, options: [] });
  const bar = { placeholder: "", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 5, selection: "red", fieldSelection: "red" };
  const split = (more: object) => w.retell((s) => ({ ...s, bar: { ...bar, ...more }, panes: { panes: [pane("P1", 0), pane("P2", 436)], pins: [], dividers: [], grab: 4, pill: 0, pillHover: 0, glow: false } }) as never as ShellState);
  const box = () => document.querySelector<HTMLElement>(".bar[role=dialog]")!;
  split({ pane: "P2" });
  expect([box().classList.contains("paned"), box().style.left !== "", box().style.top !== ""]).toEqual([true, true, true]);
  split({});
  expect([box().classList.contains("paned"), box().style.left]).toEqual([false, ""]);
});
