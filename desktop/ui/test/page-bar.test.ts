// The bar over a page [PaneToolbarView, PaneAddressButton].
import { describe, expect, it } from "vitest";
import { checkPoints } from "../src/copyCheck";
import type { PaneState } from "../src/host";
import { core, css, number } from "./mac";
import { theWindow } from "./window";

const w = theWindow();
const pane = (more: Partial<PaneState>): PaneState => ({ id: "p", title: "P", url: "https://p.example/a/long/way", frame: { x: 0, y: 0, width: 900, height: 600 }, focused: true, empty: false, options: [],
  bar: { left: [{ kind: "back", enabled: true, onHover: false }], right: [{ kind: "addSplit", enabled: true, onHover: false }], lead: "", host: "p.example", path: "/a", loading: false }, ...more }) as unknown as PaneState;
const shown = (more: Partial<PaneState> = {}) => w.retell((s) => ({ ...s, panes: { panes: [pane(more)], pins: [], dividers: [], pill: 0, pillHover: 0, glow: true } }) as typeof s);

describe("the page's bar", () => {
  it("turns the link that was clicked to a check, until another tab's page is there [CopyCheck]", () => {
    const tell = shown(), link = () => document.querySelector<HTMLElement>("[data-bar] button.copy")!, check = () => link().querySelectorAll("svg").length === 2;
    expect(check()).toBe(false);
    link().click();
    tell({ ...w.now, toast: { n: 1, text: "Copied" } });
    expect([w.last("paneAct"), check()]).toEqual([{ do: "paneAct", id: "p", title: "copyURL" }, true]);
    tell({ ...w.now, panes: { ...w.now.panes!, panes: [pane({ id: "q" })] } });
    expect(check()).toBe(false);
    expect(checkPoints(10)).toBe("M-3.527 0.622L-1.411 3.527L3.527 -3.527");
    const mac = core("CopyCheck");
    for (const [rule, name] of [["draw 0.15s 0.17s", "checkDrawDuration"], ["undraw 0.16s 1.1s", "checkUndrawDuration"]] as const) expect([css("CopyLink.svelte", ".played path").includes(rule), number(mac, name)]).toEqual([true, +/ ([\d.]+)s/.exec(rule)![1]!]);
    expect([number(mac, "checkInStart"), number(mac, "holdUntil"), number(mac, "linkInStart")]).toEqual([0.17, 1.1, 1.25]);
  });
  it("lights the address 24 high, and glows round the pane in use as the Mac's", () => {
    shown();
    expect(css("PaneBar.svelte", ".url::before")).toContain("inset: 2px 0; border-radius: 7px;");
    expect(css("Panes.svelte", ".glow")).toContain("0 0 13px rgb(255 255 255 / 0.46)");
    expect(core("SplitPaneLook")).toContain("darkGlow = Glow(white: 1, alpha: 0.46, sigma: 6.5)");
  });
  it("centres an empty pane's words between its buttons", () => {
    shown({ empty: true });
    const words = () => document.querySelector<HTMLElement>("[data-bar] .placeholder")!.style.left;
    expect(words()).toBe("calc(50% - 1.5px)");
  });
});
