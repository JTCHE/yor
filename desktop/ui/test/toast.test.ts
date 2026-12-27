import { flushSync } from "svelte";
import { describe, expect, it, vi } from "vitest";
import { core, css, mac, number } from "./mac";
import { pop, shrink } from "../src/motion";
import { theWindow } from "./window";

describe("a message over the page [ShinyToast]", () => {
  const w = theWindow();
  const toast = mac("Windows/ShinyToast"), place = core("ToastPlacement");
  const out = () => document.querySelector<HTMLElement>("output")!;
  it("has the Mac's size and place", () => {
    const pill = css("Toast.svelte", ".pill");
    expect(pill).toContain(`height: ${number(toast, "height")}px`);
    expect(pill).toContain(`padding: 0 ${number(toast, "padding")}px`);
    expect(pill).toContain(`border-radius: ${number(toast, "cornerRadius")}px`);
    expect(css("Toast.svelte", ".keeps")).toContain(`height: ${number(toast, "buttonHeight")}px`);
    expect(css("Toast.svelte", "kbd")).toContain(`height: ${number(toast, "capHeight")}px`);
    expect(css("Toast.svelte", "output.little")).toBe(`right: ${number(place, "trailingInset")}px; top: ${number(place, "topInset")}px;`);
    expect(css("Toast.svelte", ".words")).toContain("text-overflow: ellipsis");
  });
  it("is in the space's colours, white under them", () => {
    const tones = { fill: "rgb(1 2 3 / 0.8)", top: "rgb(0 0 0 / 0.2)", bottom: "rgb(0 0 0 / 0.4)", ink: "rgb(255 255 255)" };
    w.retell((s) => ({ ...s, spaces: s.spaces.map((p) => ({ ...p, palette: { ...p.palette, toast: tones } })), toast: { n: 1, text: "Copied" } }));
    const pill = out().querySelector<HTMLElement>(".pill")!;
    expect(["--fill", "--sheenTop", "--sheenBottom", "--ink"].map((n) => pill.style.getPropertyValue(n))).toEqual([tones.fill, tones.top, tones.bottom, tones.ink]);
    expect(css("Toast.svelte", ".pill")).toContain("rgb(255 255 255 / 0.3)");
  });
  it("draws the shortcut in it as a key", () => {
    w.retell((s) => ({ ...s, toast: { n: 1, text: "You can use Ctrl+S to show it", keys: "Ctrl+S" } }));
    expect(out().querySelector("kbd")!.textContent).toBe("Ctrl+S");
    expect(out().textContent!.replace(/\s+/g, " ").trim()).toBe("You can useCtrl+Sto show it");
  });
  it("one that does something stays under the pointer", () => {
    w.retell((s) => ({ ...s, toast: { n: 1, text: "Paused 1 Tab", tab: "x", show: true } }));
    const pill = out().querySelector<HTMLElement>(".pill")!;
    for (const [event, on] of [["pointerenter", true], ["pointerleave", false]] as const) {
      pill.dispatchEvent(new PointerEvent(event)); flushSync();
      expect(w.last("toastHeld")).toEqual({ do: "toastHeld", on });
    }
  });
  it("Copied Current URL has Arc's Share button, whose menu hangs from it and holds the toast [ShinyToast.Action.share]", () => {
    const at = (name: string) => [...new RegExp(`${name} = CGSize\\(width: (\\d+), height: (\\d+)`).exec(toast)!].slice(1);
    expect(css("Toast.svelte", ".glyph")).toBe(`height: ${number(toast, "glyphHeight")}px; padding: 0 ${number(toast, "glyphPadding")}px;`);
    expect(css("Toast.svelte", ".share")).toContain(`width: ${at("glyphButton")[0]}px; height: ${at("glyphButton")[1]}px; margin-left: ${number(toast, "glyphGap")}px;`);
    w.retell((s) => ({ ...s, toast: { n: 1, text: "Copied Current URL", share: "menu" } }));
    out().querySelector<HTMLElement>("button[aria-label=Share]")!.click(); flushSync();
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Copy Link", "Email Link…"]);
    expect(w.last("toastHeld")).toEqual({ do: "toastHeld", on: true });
    w.choose("Email Link…");
    expect([w.last("share"), w.last("toastHeld")]).toEqual([{ do: "share", title: "toast.mail" }, { do: "toastHeld", on: false }]);
    w.retell((s) => ({ ...s, toast: { n: 2, text: "Copied Current URL", share: "panel" } }));
    out().querySelector<HTMLElement>("button[aria-label=Share]")!.click(); flushSync();
    expect([w.last("share"), document.querySelector(".menu")]).toEqual([{ do: "share", title: "toast.panel" }, null]);
  });
  it("two fingers or a drag on it are the shell's to follow, wherever it lets clicks through [ToastSwipe]", () => {
    w.retell((s) => ({ ...s, toast: { n: 1, text: "Copied" } }));
    out().querySelector<HTMLElement>(".pill")!.getBoundingClientRect = () => new DOMRect(700, 10, 200, 42);
    const wheel = (clientX: number, deltaX: number, deltaY: number) => { const e = new WheelEvent("wheel", { clientX, clientY: 20, deltaX, deltaY, bubbles: true, cancelable: true }); document.body.dispatchEvent(e); return e.defaultPrevented; };
    const told = () => w.sent.filter((c) => c.do === "toastSwiped").map(({ do: _, ...c }) => c);
    // A mouse's wheel, then fingers that came down beside it.
    expect(wheel(750, -30, 0)).toBe(false);
    w.fingers({ phase: "began", touch: true }); expect(wheel(100, -30, 0)).toBe(false); expect(wheel(750, -30, 0)).toBe(false);
    expect(told()).toEqual([]);
    w.fingers({ phase: "began", touch: true }); expect(wheel(750, -20, 5)).toBe(true); w.fingers({ phase: "ended", touch: true });
    expect(told()).toEqual([{ title: "begin" }, { title: "move", x: 20, y: 5 }, { title: "end" }]);
    w.sent.length = 0;
    w.fire(document.body, "pointerdown", { clientX: 750, clientY: 30, button: 0 }); w.fire(document.body, "pointermove", { clientX: 751, clientY: 12 }); w.fire(document.body, "pointerup");
    expect(told()).toEqual([{ title: "begin" }, { title: "move", x: 1, y: 18 }, { title: "end" }]);
  });
  it("one with nothing to press lets the pointer through, to a Peek's buttons under it [ignoresMouseEvents]", () => {
    w.retell((s) => ({ ...s, toast: { n: 1, text: "Copied" } }));
    expect(document.querySelector("output")!.classList.contains("does")).toBe(false);
    expect(css("Toast.svelte", "output:not(.does)")).toBe("pointer-events: none;");
    w.retell((s) => ({ ...s, toast: { n: 2, text: "Paused 1 Tab", tab: "x", show: true } }));
    expect(document.querySelector("output")!.classList.contains("does")).toBe(true);
  });
  it("the next one takes its place", () => {
    const tell = w.retell((s) => ({ ...s, toast: { n: 1, text: "Paused 1 Tab" } })), pill = out().querySelector(".pill");
    tell({ ...w.now, toast: { n: 2, text: "Copied" } });
    expect([out().querySelector(".pill") === pill, pill!.textContent]).toEqual([true, "Copied"]);
  });
  it("has a Show button for the tab it is about", () => {
    w.retell((s) => ({ ...s, toast: { n: 1, text: "Paused 1 Tab", tab: "x", show: true } }));
    document.querySelector<HTMLElement>("output .keeps")!.click();
    expect(w.last("library")).toEqual({ do: "library", title: "view", id: "x" });
  });
  it("springs from 0.4 of its size, a little past it, and goes back in 80 ms", () => {
    vi.stubGlobal("matchMedia", () => ({ matches: false }));
    const el = document.createElement("div"), scale = (t: number) => Number(/scale: ([\d.]+)/.exec(pop(el).css!(t, 1 - t))![1]);
    expect([scale(0), scale(1)]).toEqual([0.4, 1]);
    expect(Math.max(...Array.from({ length: 50 }, (_, i) => scale(i / 50)))).toBeGreaterThan(1.02);
    expect([shrink(el).duration, shrink(el).css!(0, 1)]).toEqual([80, "scale: 0.4; opacity: 0"]);
    vi.unstubAllGlobals();
  });
});
