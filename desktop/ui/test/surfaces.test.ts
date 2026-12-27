// The windows and panels over the page, next to the Mac's.
import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import { cutMiddle } from "../src/middle";
import { panelLook, popIn, sheetLook } from "../src/sheets";
import { css } from "./mac";
import { theWindow } from "./window";

/** With motion, an animation that ends when told; each element's own. */
export function moving(run: (all: { on: Element; frames: Keyframe[]; how: KeyframeAnimationOptions; end: () => void }[]) => void) {
  const real = Element.prototype.animate, media = window.matchMedia, all: Parameters<typeof run>[0] = [];
  window.matchMedia = (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as unknown as typeof matchMedia;
  Element.prototype.animate = function (frames, how) {
    const a = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0, startTime: 0, effect: null, playState: "running" };
    // Svelte waits with one that lasts nothing.
    if (!(how as KeyframeAnimationOptions).duration) return Object.defineProperty(a, "onfinish", { set: (f?: () => void) => f?.() }) as unknown as Animation;
    all.push({ on: this, frames: frames as Keyframe[], how: how as KeyframeAnimationOptions, end: () => { a.onfinish?.(); flushSync(); } });
    return a as unknown as Animation;
  };
  try { run(all); } finally { Element.prototype.animate = real; window.matchMedia = media; }
}

describe("what comes and goes over the page", () => {
  const w = theWindow();
  const bar = (more: object = {}) => ({ placeholder: "", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 1, rows: ["One", "Two"].map((title) => ({ id: title, kind: "page", title, detail: "", url: "https://none.example/", arrow: false, deletable: false })), places: 2, ...more }) as never;
  it("fades the command bar in with its field already typed in, and out without the keys", () => {
    const tell = w.retell((s) => s);
    moving((all) => {
      tell({ ...w.now, bar: bar() });
      const panel = document.querySelector("[role=dialog][aria-label='Command Bar']")!, field = panel.querySelector("input")!;
      const come = all.find((a) => a.on === panel)!;
      expect(come.how.duration).toBe(panelLook.come);
      // Before the fade is over, and before its first frame.
      expect(document.activeElement).toBe(field);
      field.value = "a";
      field.dispatchEvent(new InputEvent("input", { bubbles: true }));
      expect(w.last("barQuery")).toMatchObject({ title: "a" });
      come.end();
      tell({ ...w.now, bar: undefined });
      expect(panel.isConnected).toBe(true);
      // The interface stays in front for the fade, and takes no click nor key.
      expect(w.last("overlay")).toEqual({ do: "overlay", on: false });
      expect(w.last("notice")).toEqual({ do: "notice", at: [[0, 0, 0, 0]] });
      expect(panel.parentElement!.style.pointerEvents).toBe("none");
      const go = all.findLast((a) => a.on === panel)!;
      expect(go.how.duration).toBe(panelLook.go);
      go.end();
      expect(panel.isConnected).toBe(false);
    });
  });
  it("shows a globe for a page without an icon, and no white tile under it", () => {
    w.retell((s) => ({ ...s, bar: bar() }));
    const tile = () => document.querySelector("#suggestion-1 .tile")!;
    tile().querySelector("img")?.dispatchEvent(new Event("error"));
    flushSync();
    expect(tile().querySelector("img")).toBeNull();
    expect(tile().querySelector("svg")).not.toBeNull();
    expect(css("CommandBar.svelte", ".selected .tile:not(.command):has(> :global(:is(img, i))), .selected .go, .selected .framed:not(.command)")).toContain("#fff");
  });
  it("brings a sheet down with its ground, and takes both away", () => {
    const tell = w.retell((s) => s);
    moving((all) => {
      tell({ ...w.now, shareCra: { message: "m", link: "https://yorbrowser.com/x" } });
      const sheet = document.querySelector(".sheet")!, veil = sheet.parentElement!;
      expect([sheet, veil].map((e) => all.find((a) => a.on === e)?.how.duration)).toEqual([sheetLook.come, sheetLook.come]);
      all.splice(0).forEach((a) => a.end());
      tell({ ...w.now, shareCra: undefined });
      expect(veil.isConnected).toBe(true);
      expect(w.last("notice")).toEqual({ do: "notice", at: [[0, 0, 0, 0]] });
      all.splice(0).forEach((a) => a.end());
      expect(veil.isConnected).toBe(false);
    });
  });
});

describe("the rest of the audit", () => {
  const w = theWindow();
  it("cuts a link's address in its middle, whichever part that is in", () => {
    const wide = (text: string) => [...text].length;
    expect(cutMiddle(["Open ", "a.example", " in Peek"], 40, wide)).toEqual(["Open ", "a.example", " in Peek"]);
    const long = cutMiddle(["", "https://a.example", "/a/very/long/way/to/the/page.html"], 21, wide);
    expect(long.join("")).toBe("https://a.…/page.html");
    expect(long).toEqual(["", "https://a.…", "/page.html"]);
    expect(cutMiddle(["abcdef"], 3, wide)).toEqual(["a…f"]);
    // Never half a letter.
    expect(cutMiddle(["🦀🦀🦀🦀"], 3, wide)).toEqual(["🦀…🦀"]);
  });
  it("starts each page of Settings at its top, and leaves one alone that only changes", () => {
    w.tell({ do: "openSettings", title: "sidebar" });
    const body = () => document.querySelector<HTMLElement>("[aria-label=Settings] .body")!;
    const tell = w.retell((s) => s);
    body().scrollTop = 300;
    tell({ ...w.now, settings: { ...w.now.settings! } });
    expect(body().scrollTop).toBe(300);
    tell({ ...w.now, settings: { ...w.now.settings!, page: "pages" } });
    expect(body().scrollTop).toBe(0);
  });
  it("rounds a crashed page's card as its page, square under a bar", () => {
    const crash = (page: string) => ({ page, before: "Maybe ", link: "reload", after: "", code: "9" });
    const here = w.now.spaces.find((s) => s.id === w.now.focusedSpace)!.selectedTab!;
    w.retell((s) => ({ ...s, page: { crashes: [crash(here)] } }));
    expect(document.querySelector<HTMLElement>(".crash")!.style.borderRadius).toContain("var(--contentCornerRadius)");
  });
  it("ticks the default browser", () => {
    w.retell((s) => ({ ...s, settings: { page: "general", tab: "general", tabs: [{ id: "general", title: "General", first: "general", pages: [] }], sections: [{ rows: [{ id: "defaultBrowser", title: "Default browser", detail: "", value: "", note: "Default" }, { id: "syncStatus", title: "Synced", detail: "", value: "", note: "Also on Studio" }] }] } }));
    const row = (id: string) => document.querySelector(`[data-row=${id}]`)!;
    expect(row("defaultBrowser").querySelector("em")!.textContent).toBe("Default");
    expect(row("defaultBrowser").querySelector("em svg")).not.toBeNull();
    expect(row("defaultBrowser").querySelector("b.dim")).toBeNull();
    expect(row("syncStatus").querySelector("em svg")).toBeNull();
    w.retell((s) => ({ ...s, settings: undefined }));
  });
  it("a language picked has Restart before its menu", () => {
    const language = { id: "language", title: "Language", detail: "Websites keep their own language.", value: "fr", options: [{ value: "", title: "Same as computer" }, { value: "fr", title: "Français" }], buttons: [{ value: "restartCra", title: "Restart Cra" }] };
    w.retell((s) => ({ ...s, settings: { page: "general", tab: "general", tabs: [{ id: "general", title: "General", first: "general", pages: [] }], sections: [{ rows: [language] }] } }));
    const row = document.querySelector("[data-row=language]")!, button = row.querySelector<HTMLButtonElement>("button.plain")!, menu = row.querySelector("select")!;
    expect([button.textContent, menu.value]).toEqual(["Restart Cra", "fr"]);
    expect(button.compareDocumentPosition(menu) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    button.click();
    expect(w.sent.at(-1)).toEqual({ do: "setSetting", title: "restartCra", url: "" });
    menu.value = ""; menu.dispatchEvent(new Event("change", { bubbles: true })); flushSync();
    expect(w.sent.at(-1)).toEqual({ do: "setSetting", title: "language", url: "" });
    w.retell((s) => ({ ...s, settings: undefined }));
  });
  it("moves Essential Keyboard Shortcuts by its ground, not out of the window", () => {
    w.retell((s) => ({ ...s, essentials: [{ title: "New Tab", detail: "Opens", keys: ["Ctrl", "T"] }] }));
    const panel = document.querySelector<HTMLElement>("[role=dialog][aria-label='Essential Keyboard Shortcuts']")!;
    panel.setPointerCapture = () => {};
    panel.getBoundingClientRect = () => ({ left: 500, right: 975, top: 42, bottom: 504 }) as DOMRect;
    const point = (kind: string, clientX: number, clientY: number, on: Element = panel) => { on.dispatchEvent(new MouseEvent(kind, { clientX, clientY, button: 0, bubbles: true })); flushSync(); };
    point("pointerdown", 600, 100);
    point("pointermove", 550, 130);
    expect(panel.style.translate).toBe("-50px 30px");
    point("pointermove", -5000, -5000);
    expect(panel.style.translate).toBe("-500px -42px");
    point("pointerup", 0, 0);
    point("pointermove", 700, 100);
    expect(panel.style.translate).toBe("-500px -42px");
    point("pointerdown", 0, 0, panel.querySelector(".close")!);
    point("pointermove", 90, 90);
    expect(panel.style.translate).toBe("-500px -42px");
  });
  it("fades Essential Keyboard Shortcuts in and out", () => {
    const tell = w.retell((s) => s);
    moving((all) => {
      tell({ ...w.now, essentials: [{ title: "New Tab", detail: "Opens", keys: ["T"] }] });
      const panel = document.querySelector("[role=dialog][aria-label='Essential Keyboard Shortcuts']")!;
      expect(all.some((a) => a.on === panel)).toBe(true);
      all.find((a) => a.on === panel)!.end();
      tell({ ...w.now, essentials: undefined });
      expect(panel.isConnected).toBe(true);
      all.findLast((a) => a.on === panel)!.end();
      expect(panel.isConnected).toBe(false);
    });
  });
  it("a badge of the import springs in, past its size and back", () => {
    moving(() => {
      const how = popIn(document.body);
      const seen = Array.from({ length: 41 }, (_, i) => how.easing!(i / 40));
      expect(Math.max(...seen)).toBeGreaterThan(1.02);
      expect(how.easing!(1)).toBe(1);
      expect(how.css!(0, 1)).toContain("scale: 0;");
    });
  });
});
