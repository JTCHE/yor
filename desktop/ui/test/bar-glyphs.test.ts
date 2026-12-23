import { describe, expect, it } from "vitest";
import { glyphs, squircle } from "../src/BarGlyph.svelte";
import { core, css, mac, number } from "./mac";
import { theWindow } from "./window";

/** Where the ends of a path's strokes reach, half the stroke round them; arcs by their ends, so a circle is wider than it says. */
function reach([line, d]: readonly [number, string]) {
  let x = 0, y = 0;
  const xs: number[] = [], ys: number[] = [];
  for (const [, verb, rest] of d.matchAll(/([a-zA-Z])([^a-zA-Z]*)/g)) {
    const n = (rest!.match(/-?(?:\d+\.?\d*|\.\d+)/g) ?? []).map(Number), low = verb === verb!.toLowerCase(), step = { h: 1, v: 1, a: 7 }[verb!.toLowerCase()] ?? 2;
    for (let i = 0; i < n.length; i += step) {
      const by = verb!.toLowerCase() === "h" ? [n[i]!, low ? 0 : y] : verb!.toLowerCase() === "v" ? [low ? 0 : x, n[i]!] : n.slice(i + step - 2, i + step);
      [x, y] = low ? [x + by[0]!, y + by[1]!] : [by[0]!, by[1]!];
      xs.push(x); ys.push(y);
    }
  }
  return [Math.max(...xs) - Math.min(...xs) + line, Math.max(...ys) - Math.min(...ys) + line];
}

describe("a page's bar", () => {
  const w = theWindow();
  it("has its glyphs at the size they are in the Mac's own picture of it", () => {
    // Tests/Snapshots/toolbar.png, toolbar-split-pane.png and toolbar-sidebar-hidden.png, at 2x: the ink of each.
    const drawn = { back: [13, 10.5], forward: [13, 10.5], close: [11, 11], split: [14.5, 14.5], sidebar: [18, 14.5] } as const;
    for (const [name, size] of Object.entries(drawn)) reach(glyphs[name as keyof typeof drawn]).forEach((v, i) => expect(Math.abs(v - size[i]!), name).toBeLessThan(0.55));
  });
  it("draws site controls as Arc's squircle", () => {
    const glyph = core("SiteControlsGlyph");
    expect(glyphs.sites).toEqual([number(glyph, "frameStroke"), squircle(number(glyph, "frameHalf"), number(glyph, "frameExponent"))]);
    const corner = squircle().slice(1).split("L").map((p) => p.split(" ").map(Number)).find(([x, y]) => x === y)!;
    expect(corner[0]).toBeCloseTo(8 + 7.3 * 0.5 ** 0.25, 1);
  });
  it("says what its buttons do with their shortcuts, and dims what can't be pressed as the Mac's", () => {
    const item = (kind: string, enabled = true) => ({ kind, enabled, onHover: false }) as never;
    w.retell((s) => {
      const id = s.spaces[0]!.selectedTab!, bar = { left: [item("back"), item("reload")], right: [item("sites"), item("options")], lead: "", host: "a.test", path: "", loading: false, addressHover: "rgb(9 9 9)" };
      return { ...s, tipKeys: { goBack: "Alt+Left", reload: "Ctrl+R" }, panes: { panes: [{ id, title: "A", frame: { x: 0, y: 0, width: 900, height: 600 }, focused: true, empty: false, options: [], bar }], pins: [], pill: 0, pillHover: 0, glow: false, dividers: [] } as never };
    });
    const bar = document.querySelector<HTMLElement>("[data-bar]")!;
    expect([...bar.querySelectorAll<HTMLElement>(".group button")].map((b) => b.title)).toEqual(["Go Back (Alt+Left)", "Refresh (Ctrl+R)", "Extensions", "Split View Options"]);
    expect(bar.style.getPropertyValue("--urlHover")).toBe("rgb(9 9 9)");
    expect(css("PaneBar.svelte", ".nav:disabled")).toBe("opacity: 0.45;");
    expect(mac("PaneToolbarView")).toContain("model.kind == .normal ? 0.45 : 0.4");
  });
});
