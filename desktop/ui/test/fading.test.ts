import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import type { ShellState } from "../src/host";
import { turns } from "../src/motion";
import { theWindow } from "./window";

/** What fades away stays half way: nothing ends here. */
const slow = () => {
  window.matchMedia = () => ({ matches: false, addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
  Element.prototype.animate = () => ({ onfinish: null, cancel() {}, currentTime: 0, startTime: 0, effect: null }) as unknown as Animation;
};

describe("what comes while the one before fades away", () => {
  const w = theWindow();
  const dialog = { title: "Name", text: "", rows: [], buttons: [{ n: 0, title: "OK", key: "↩", style: "primary" }, { n: 1, title: "Cancel", key: "ESC", style: "plain" }], input: "", spacing: [0, 0, 0, 0] } as unknown as ShellState["dialog"];
  const veils = () => [...document.querySelectorAll<HTMLElement>(".veil[role=presentation]")];

  it("counts a turn for each time there is something again", () => {
    const turn = turns();
    expect([undefined, {}, {}, undefined, null, {}].map(turn)).toEqual([0, 1, 1, 1, 1, 2]);
  });
  it("the same question again is a new one: nothing typed in it, and its keys act", () => {
    const tell = w.retell((s) => ({ ...s, dialog }));
    slow();
    const field = () => [...document.querySelectorAll<HTMLInputElement>("[role=alertdialog] input, [role=dialog] input, .card input")].at(-1)!;
    field().value = "first"; w.fire(field(), "input");
    w.key("Enter", 13);
    expect(w.last("dialog")).toMatchObject({ n: 0, title: "first" });
    tell({ ...w.now, dialog: undefined });
    expect(veils().at(-1)!.style.pointerEvents).toBe("none");
    w.sent = [];
    w.key("Enter", 13);
    expect(w.last("dialog")).toBeUndefined();
    tell({ ...w.now, dialog });
    expect(field().value).toBe("");
    w.key("Escape", 27);
    expect(w.last("dialog")).toMatchObject({ n: 1 });
  });
  it("a menu on its way out lets the clicks through, and one in its place takes them", () => {
    slow();
    const rows = () => [...document.querySelectorAll<HTMLElement>("nav .row .open")];
    w.menu(rows()[0]!);
    w.key("Escape", 27, {}, document.querySelector(".menu")!); flushSync();
    expect(document.querySelector(".menu")).not.toBeNull();
    expect(veils().at(-1)!.style.pointerEvents).toBe("none");
    w.menu(rows()[1]!);
    expect(veils().at(-1)!.style.pointerEvents).toBe("");
    w.sent = [];
    w.choose("Duplicate");
    expect(w.last("act")).toBeDefined();
  });
});
