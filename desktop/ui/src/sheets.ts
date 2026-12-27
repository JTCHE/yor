// How a sheet, a window's panel and the command bar come and go. Cra's are macOS's own (.sheet, .utilityWindow), whose
// times are in no code: these are our reading of them, one for all.
import type { TransitionConfig } from "svelte/transition";
import { bezier, lingers, moves, springAt } from "./motion";

const ease = bezier(0, 0, 0.58, 1);
const timed = (ms: number, css: (t: number) => string): TransitionConfig => ({ duration: moves() ? ms : 0, easing: ease, css });
/** What is alone over the page keeps the interface in front of it until it is gone. */
const last = (ms: number) => { if (moves()) lingers.over(ms); };

export const sheetLook = { come: 200, go: 150, drop: 8 };
/** The ground behind a sheet. `alone`: over the page, not in Settings. */
export const dim = (_: Element): TransitionConfig => timed(sheetLook.come, (t) => `opacity: ${t}`);
export const undim = (_: Element, alone?: boolean): TransitionConfig => { if (alone) last(sheetLook.go); return timed(sheetLook.go, (t) => `opacity: ${t}`); };
/** The sheet itself, from a little above; it goes with its ground. */
export const drop = (_: Element): TransitionConfig => timed(sheetLook.come, (t) => `transform: translateY(${(t - 1) * sheetLook.drop}px)`);

export const panelLook = { come: 120, go: 90, from: 0.98 };
/** The command bar [CommandBarPanel, .utilityWindow]. Its field has the keyboard before the first frame: nothing typed waits for it. */
export const appear = (_: Element, kind: "bar" | "address" | "window"): TransitionConfig => kind === "window" ? { duration: 0 } : timed(panelLook.come, (t) => `opacity: ${t}${kind === "bar" ? `; scale: ${panelLook.from + (1 - panelLook.from) * t}` : ""}`);
export const vanish = (_: Element, kind: "bar" | "address" | "window"): TransitionConfig => { if (kind === "window") return { duration: 0 }; last(panelLook.go); return timed(panelLook.go, (t) => `opacity: ${t}`); };

/** A window of its own on the Mac, over this one here (Essential Keyboard Shortcuts): the bar's look and times. */
export const settle = (_: Element): TransitionConfig => timed(panelLook.come, (t) => `opacity: ${t}; scale: ${panelLook.from + (1 - panelLook.from) * t}`);
export const unsettle = (_: Element): TransitionConfig => { last(panelLook.go); return timed(panelLook.go, (t) => `opacity: ${t}`); };

/** SwiftUI's .spring(response:dampingFraction:), to where it rests. */
export function spring(response: number, damping: number, css: (t: number) => string): TransitionConfig {
  const stiffness = ((2 * Math.PI) / response) ** 2, drag = (4 * Math.PI * damping) / response, ms = Math.round((14 / drag) * 1000);
  return { duration: moves() ? ms : 0, easing: (t) => (t >= 1 ? 1 : springAt([stiffness, drag, 0], (t * ms) / 1000)), css };
}
/** .transition(.scale.combined(with: .opacity)) on one: the import's done badge and the extensions picked. */
export const popIn = (_: Element, { response = 0.35, damping = 0.7, from = 0 } = {}): TransitionConfig =>
  spring(response, damping, (t) => `scale: ${from + (1 - from) * t}; opacity: ${Math.min(1, t)}`);
/** A row making its place [ImportFlowArt.PreviewRow, 0.18 s]. */
export const unfold = (node: Element): TransitionConfig => { const high = node.scrollHeight; return timed(180, (t) => `height: ${t * high}px; opacity: ${t}; overflow: hidden`); };
/** .move(edge: .top) and .opacity: what is under it follows, in a column with a gap. */
export const slideIn = (node: Element): TransitionConfig => {
  const own = getComputedStyle(node), high = node.getBoundingClientRect().height, below = parseFloat(own.marginBottom) || 0;
  const room = high + below + (node.parentElement ? parseFloat(getComputedStyle(node.parentElement).rowGap) || 0 : 0);
  return spring(0.35, 0.85, (t) => `margin-bottom: ${below + (t - 1) * room}px; transform: translateY(${(t - 1) * high}px); opacity: ${Math.min(1, t)}`);
};
/** .animation(.easeInOut, value: theme) on a ground: the new one comes over the old, which stays until then. */
const inOut = bezier(0.42, 0, 0.58, 1);
export const cross = (_: Element, ms = 280): TransitionConfig => ({ duration: moves() ? ms : 0, easing: inOut, css: (t) => `opacity: ${t}` });
export const stay = (_: Element, ms = 280): TransitionConfig => ({ duration: moves() ? ms : 0, css: () => "" });
