import { describe, expect, it } from "vitest";
import { extensionMenu, paneMenu } from "../src/menus";
import type { PaneMenuRow, Tile } from "../src/host";
import { paneRects } from "../src/splitPicture";
import { mac } from "./mac";

describe("a menu's pictures", () => {
  it("Split View Options draws each layout after a heading [SplitLayoutMenu]", () => {
    const cra = mac("SplitView/SplitLayoutMenu");
    expect(cra).toContain("NSSize(width: 20, height: 14)");
    expect(cra).toContain("frame.insetBy(dx: 1.25, dy: 1.25), gap: 1.25");
    // Two columns, the second in two: the frame's edge, then a gap between each.
    const [one, two, three] = paneRects({ lines: [1, 2], across: true }) as [number[], number[], number[]];
    expect(one).toEqual([1.75, 1.75, 7.625, 10.5]);
    expect(two).toEqual([10.625, 1.75, 7.625, 4.625]);
    expect(three).toEqual([10.625, 7.625, 7.625, 4.625]);
    expect(paneRects({ lines: [1, 1], across: false })).toEqual([[1.75, 1.75, 16.5, 4.625], [1.75, 7.625, 16.5, 4.625]]);
    const rows: PaneMenuRow[][] = [[{ action: "", title: "Layout" }, { action: "layout:columns", title: "Columns", on: true, layout: { lines: [1, 1], across: true } }], [{ action: "", title: "Swap With", under: [{ action: "swap:b", title: "B" }] }]];
    expect(paneMenu({ id: "a", options: rows })).toEqual([{ title: "Layout", note: true }, { title: "Columns", on: true, layout: { lines: [1, 1], across: true }, run: { do: "paneAct", id: "a", title: "layout:columns" } }, "line",
      { title: "Swap With", under: [{ title: "B", run: { do: "paneAct", id: "a", title: "swap:b" } }] }]);
  });
  it("an extension's own menu has its icon beside its name [ExtensionsMenu]", () => {
    const tile = { id: "x", name: "Ex", icon: "AAAA", menu: [[{ action: "store", title: "Ex" }], [{ action: "pin", title: "Pin" }]] } as unknown as Tile;
    expect(extensionMenu(tile)).toMatchObject([{ title: "Ex", space: { image: "AAAA" } }, "line", { title: "Pin" }]);
    expect((extensionMenu(tile)[2] as object)).not.toHaveProperty("space");
    expect(extensionMenu({ ...tile, icon: undefined } as unknown as Tile)[0]).not.toHaveProperty("space");
  });
});
