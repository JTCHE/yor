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
      pill.dispatchEvent(new PointerEvent(event));
      expect(w.last("toastHeld")).toEqual({ do: "toastHeld", on });
    }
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
