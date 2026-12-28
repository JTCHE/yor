import { readFileSync } from "node:fs";
import { expect, it } from "vitest";

const rule = (file: string, start: string) => readFileSync(`src/${file}`, "utf8").split("\n").find((line) => line.trimStart().startsWith(start));

// What is only hidden still scrolls to a focus or a drag: the title bar and the pages went up and left, and stayed there.
it("the window itself never scrolls", () => {
  expect(rule("app.css", "body { overflow")).toContain("overflow: clip");
  expect(rule("App.svelte", ".window {")).toContain("overflow: clip");
  expect(rule("App.svelte", ".titled {")).toContain("overflow: clip");
  expect(rule("PanelWindow.svelte", ".panel {")).toContain("overflow: clip");
});
