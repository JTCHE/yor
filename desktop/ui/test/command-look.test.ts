import { describe, expect, it } from "vitest";
import { leading } from "../src/CommandBar.svelte";
import { symbols } from "../src/RowGlyph.svelte";
import base from "virtual:glyphs";
import more from "virtual:glyphs-more";
import type { Bar, BarRow } from "../src/host";
import { core, css, mac, number } from "./mac";
import { readFileSync } from "node:fs";
import { existsSync } from "node:fs";
import { theWindow } from "./window";

const row = (id: string, change: Partial<BarRow> = {}): BarRow => ({ id, kind: "page", title: id, detail: "", arrow: false, deletable: false, ...change });
const bar = (change: Partial<Bar> = {}): Bar => ({ placeholder: "Search", query: "x", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 5, selection: "rgb(1 2 3)", fieldSelection: "rgb(1 2 3)", ...change });

describe("the command bar's look [CommandBarView]", () => {
  const w = theWindow();
  const rows = () => [...document.querySelectorAll<HTMLElement>("#suggestions .row")];
  it("has before its text what Return runs [CommandBarGlyph]", () => {
    const rows = [row("a", { url: "https://a.test/" }), row("b", { kind: "command", symbol: "trash" }), row("c", { kind: "search", url: "https://find.test/", symbol: "magnifyingglass" })];
    expect(leading(bar({ rows }))).toEqual({ url: "https://a.test/" });
    expect(leading(bar({ rows, preview: "b", selected: 1 }))).toEqual({ symbol: "trash" });
    expect(leading(bar({ rows, preview: "c", selected: 2 }))).toEqual({ symbol: "magnifyingglass" });
    expect(leading(bar({ rows, lead: "magnifyingglass" }))).toEqual({ symbol: "magnifyingglass" });
    expect(leading(bar({ rows, leadURL: "https://here.test/" }))).toEqual({ url: "https://here.test/" });
  });
  it("draws each command's own symbol, none a stand-in", () => {
    const path = [`../../Sources/Cra/App/KeyBindings.swift`, `/Sources/Cra/App/KeyBindings.swift`].find(existsSync)!;
    const used = [...new Set([...readFileSync(path, "utf8").matchAll(/symbol: "([^"]+)"/g)].map((m) => m[1]!))];
    expect(used.length).toBeGreaterThan(15);
    expect(used.filter((s) => !symbols[s] && !base.symbols[s] && !more.symbols[s] && (!more.near[s] || more.near[s]!.startsWith("shapes")))).toEqual([]);
  });
  it("names the space of a tab in another one, its icon before it, and a command keeps its faint tile", () => {
    w.retell((s) => ({ ...s, bar: bar({ rows: [row("t", { kind: "tab", trailing: "Nuit", space: { emoji: "🌙" }, arrow: true }), row("d", { kind: "command", symbol: "trash" })] }) }));
    expect(rows()[0]!.querySelector(".end")!.textContent!.replace(/\s/g, "")).toBe("🌙Nuit");
    expect(rows()[1]!.querySelector(".tile")!.classList.contains("command")).toBe(true);
    expect(css("CommandBar.svelte", ".selected .tile:not(.command):has(> :global(:is(img, i))), .selected .go, .selected .framed:not(.command)")).toContain("#fff");
  });
  it("offers Space beside Tab where it takes the hint, in the Mac's caps", () => {
    w.retell((s) => ({ ...s, bar: bar({ hint: "Search YouTube", hintTab: "Tab", hintSpace: "Space" }) }));
    expect([...document.querySelectorAll(".hint kbd")].map((k) => k.textContent)).toEqual(["Tab", "Space"]);
    const hint = core("CommandBarScopeHint"), cap = css("CommandBar.svelte", "kbd");
    expect(cap).toContain(`height: ${number(hint, "keycapHeight")}px; padding: 0 ${number(hint, "keycapPaddingX")}px; border-radius: ${number(hint, "keycapCornerRadius")}px`);
  });
  it("has the Mac's inks", () => {
    expect(mac("CommandBar/CommandTextField")).toContain("NSColor(white: 0.64, alpha: 1)");
    expect(css("CommandBar.svelte", ".field > :global(input::placeholder)")).toContain(`rgb(${[163, 163, 163].join(" ")})`);
    expect(css("CommandBar.svelte", ".at .rows::before")).toBe("display: none;");
  });
});
