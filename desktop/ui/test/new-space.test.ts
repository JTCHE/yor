// The Create a Space page in the sidebar [SpaceCreationView].
import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { whileMaking } from "../src/dock";
import type { NewSpace, ShellState } from "../src/host";
import look from "../src/newSpace.json";
import { css, mac } from "./mac";
import { theWindow } from "./window";

const w = theWindow();
const draft = (more: Partial<NewSpace> = {}): NewSpace => ({ id: "draft", name: "", emoji: "", ready: false, button: "rgb(163 22 75)", profileName: "Default", usual: "Default (Google)", engines: [{ keyword: "kagi.com", name: "Kagi" }, { keyword: "bing.com", name: "Bing" }], ...more });
const making = (more: Partial<NewSpace> = {}, rest: Partial<ShellState> = {}) => (s: ShellState): ShellState => ({ ...s, makingSpace: true, profiles: [{ name: "Default" }, { id: "work", name: "Work" }], ...rest, newSpace: draft(more) });
const page = () => document.querySelector<HTMLElement>("aside .page");
const row = (name: string) => page()!.querySelector<HTMLElement>(`[aria-label="${name}"]`)!;

describe("Create a Space", () => {
  it("is a page of the sidebar, with the name ready to type", () => {
    w.retell(making());
    expect(document.querySelector(".veil form")).toBeNull();
    expect(page()!.querySelector("h2")!.textContent).toBe("Create a Space");
    expect(document.activeElement).toBe(page()!.querySelector("input"));
    expect([...page()!.querySelectorAll(".row > span")].map((e) => e.textContent)).toEqual(["Profile", "Choose a Theme", "Search Engine"]);
    expect([...page()!.querySelectorAll(".pill span")].map((e) => e.textContent)).toEqual(["Default", "Default (Google)"]);
    expect([...page()!.querySelectorAll(".picture i")].map((e) => e.textContent)).toEqual(["🌴", "📚", "💻"]);
  });

  it("types a name, and makes the space once it has one", () => {
    const tell = w.retell(making()), field = page()!.querySelector("input")!, create = page()!.querySelector<HTMLButtonElement>(".create")!;
    expect(create.disabled).toBe(true);
    field.value = "Work";
    field.dispatchEvent(new Event("input", { bubbles: true }));
    expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "name", text: "Work" });
    tell(making({ name: "Work", ready: true })(w.now));
    w.key("Enter", 13, {}, field);
    expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "create" });
    // Nothing moves here: it is made at once.
    tell(making({ name: "Work", ready: true, making: true })(w.now));
    expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "made" });
    w.key("Escape", 27);
    expect(w.last("cancelSpace")).toEqual({ do: "cancelSpace" });
  });

  it("Esc and Cancel leave it", () => {
    w.retell(making());
    w.key("Escape", 27, {}, page()!.querySelector("input")!);
    expect(w.last("cancelSpace")).toEqual({ do: "cancelSpace" });
    w.sent.length = 0;
    w.fire(page()!.querySelector(".cancel")!, "click");
    expect(w.last("cancelSpace")).toEqual({ do: "cancelSpace" });
  });

  it("has menus for its profile and its search engine, and the picker for its icon", () => {
    w.retell(making({ profile: "work", engine: "bing.com" }));
    w.fire(row("Profile"), "click");
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Default", "Work✓", "—", "New Profile…"]);
    w.choose("Default");
    expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "profile" });
    w.fire(row("Search Engine"), "click");
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Default (Google)", "—", "Kagi", "Bing✓"]);
    w.choose("Kagi");
    expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "engine", keyword: "kagi.com" });
    expect([...page()!.querySelectorAll(".pill span")][1]!.textContent).toBe("Bing");
    w.fire(row("Choose a Theme"), "click");
    expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "theme" });
    w.fire(row("Choose Icon"), "click");
    expect(document.querySelector("[role=dialog] input, .picker input")).toBeTruthy();
  });

  it("takes the Library button's and the +'s place in the foot, and the dock a lit dot", () => {
    const tell = w.retell(making());
    expect(document.querySelector("footer .add")).toBeNull();
    expect(document.querySelector('[aria-label="Library"]')).toBeNull();
    const last = () => document.querySelector(".dock")!.lastElementChild!;
    expect(last().className).toMatch(/current.*dot/);
    expect(document.querySelectorAll(".dock .current")).toHaveLength(1);
    tell(making({ emoji: "🌊" })(w.now));
    expect(last().textContent).toBe("");
    tell(making({ emoji: "🌊", chosen: true })(w.now));
    expect(last().textContent).toBe("🌊");
    expect(whileMaking(2, 250)).toEqual([28, 28, 28]);
    expect(whileMaking(9, 200)).toEqual(Array(10).fill(20));
  });

  it("two fingers to the right take it out, as Cancel", () => {
    w.retell(making());
    const over = document.querySelector("aside")!;
    const swipe = (dx: number) => over.dispatchEvent(Object.assign(new WheelEvent("wheel", { deltaX: dx, deltaY: 0, bubbles: true, cancelable: true })));
    w.fingers({ phase: "began", touch: true });
    for (let i = 0; i < 4; i++) swipe(-15);
    flushSync();
    expect(page()!.getAttribute("style")).toMatch(/translate: 1\d(\.\d+)?%/);
    expect(over.className).toMatch(/creating/);
    for (let i = 0; i < 15; i++) swipe(-15);
    w.fingers({ phase: "ended", touch: true });
    expect(w.last("cancelSpace")).toEqual({ do: "cancelSpace" });
    expect(w.last("library")).toBeUndefined();
  });

  it("plays Create Space, then says it is made", () => {
    vi.useFakeTimers();
    vi.stubGlobal("matchMedia", () => ({ matches: false, addEventListener() {}, removeEventListener() {} }));
    try {
      const tell = w.retell(making({ name: "Work", ready: true }));
      tell(making({ name: "Work", ready: true, making: true })(w.now));
      expect(w.last("newSpace")).toBeUndefined();
      vi.advanceTimersByTime(look.done * 1000 + 1);
      expect(w.last("newSpace")).toEqual({ do: "newSpace", title: "made" });
    } finally { vi.useRealTimers(); }
  });

  it("is laid out by the sidebar's width", () => {
    const tell = w.retell(making({}, { sidebarWidth: 250 }));
    expect(page()!.querySelectorAll(".glyph")).toHaveLength(3);
    tell(making({}, { sidebarWidth: 200 })(w.now));
    expect([page()!.querySelectorAll(".glyph").length, page()!.querySelectorAll(".stacked").length]).toEqual([0, 0]);
    tell(making({}, { sidebarWidth: 180 })(w.now));
    expect(page()!.querySelectorAll(".stacked")).toHaveLength(2);
  });

  it("has the Mac's measures", () => {
    const of = (selector: string) => css("NewSpacePage.svelte", selector);
    expect(of(".picture")).toContain(`margin-top: ${look.pictureTop}px`);
    expect(look.pictureTop + look.pictureHeight + 17).toBe(look.titleTop);
    expect(look.titleTop + 22 + 9).toBe(look.subtitleTop);
    expect(of("p")).toContain(`margin: 9px 0 ${look.subtitleGap}px`);
    expect(of(".row")).toContain(`height: ${look.rowHeight}px; margin-top: ${look.rowGap}px`);
    expect(of(".create")).toContain(`height: ${look.buttonHeight}px`);
    // Cancel's 20 px, its middle where the Mac has it, under the button.
    expect(14 + 10).toBe(look.cancelCentre);
    expect(14 + 20 + 12.5).toBe(look.buttonBottom);
    expect(mac("Sidebar/SpaceCreationView")).toContain("withAlphaComponent(dark ? 0.06 : 0.6)");
    expect(of(".field")).toBeTruthy();
  });
});
