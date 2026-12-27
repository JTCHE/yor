// Cra's motion, measured on Arc and kept in CraCore. The names in brackets are its types.
import type { TransitionConfig } from "svelte/transition";

/** A cubic Bézier through (0,0) and (1,1), as an easing function. */
export function bezier(x1: number, y1: number, x2: number, y2: number): (t: number) => number {
  const at = (s: number, a: number, b: number) => 3 * (1 - s) ** 2 * s * a + 3 * (1 - s) * s * s * b + s ** 3;
  return (x) => {
    if (x <= 0) return 0;
    if (x >= 1) return 1;
    let lo = 0, hi = 1;
    for (let i = 0; i < 30; i++) { const s = (lo + hi) / 2; if (at(s, x1, x2) < x) lo = s; else hi = s; }
    return at((lo + hi) / 2, y1, y2);
  };
}

export const sidebarMs = 260; // [SidebarMotion.duration]
export const sidebarCurve = [0.32, 0.72, 0, 1] as const, sidebarEase = bezier(...sidebarCurve); // [SidebarMotion.curve]
export const spaceMs = 275; // [LibrarySwipe.response] 0.205 s, to its end

/** SpaceListView.motion: rows, a folder opening (Arc 1.177) and one closing. */
export const rowMotion = {
  row: { ms: 220, ease: bezier(0.2, 0.9, 0.25, 1) },
  open: { ms: 200, ease: bezier(0, 0, 0.58, 1) },
  close: { ms: 250, ease: bezier(0.25, 0.1, 0.25, 1) },
};

/** [SidebarReveal.origin] The list goes as little as it takes to show the whole row, on the rows' own curve. Returns what stops it. */
export function comes(row: HTMLElement): (() => void) | undefined {
  const list = row.closest("nav");
  if (!list || !moves()) { row.scrollIntoView?.({ block: "nearest" }); return; }
  const at = row.getBoundingClientRect(), shown = list.getBoundingClientRect(), from = list.scrollTop;
  const by = at.top < shown.top ? at.top - shown.top : Math.max(0, at.bottom - shown.bottom), to = Math.min(Math.max(0, from + by), Math.max(0, list.scrollHeight - list.clientHeight));
  if (Math.abs(to - from) <= 0.5) return;
  const start = performance.now(), { ms, ease } = rowMotion.row;
  let frame = requestAnimationFrame(function step(now) {
    const t = Math.min(1, Math.max(0, now - start) / ms);
    list.scrollTop = from + (to - from) * ease(t);
    if (t < 1) frame = requestAnimationFrame(step);
  });
  return () => cancelAnimationFrame(frame);
}

/** Nothing moves when the system asks for less motion. */
export const moves = () => !matchMedia("(prefers-reduced-motion: reduce)").matches;

/** The line under a tab's name coming in or going, the name making room [PinnedIconClick.hoverSubtitleSlide]. */
export function line(node: Element): TransitionConfig {
  return { duration: moves() ? 100 : 0, easing: bezier(0, 0, 0.58, 1), css: (t) => `height: ${t * node.scrollHeight}px; opacity: ${t}` };
}

/** One glyph taking another's place (refresh and stop). */
export function swap(_: Element): TransitionConfig {
  return { duration: moves() ? 150 : 0, easing: bezier(0, 0, 0.58, 1), css: (t) => `opacity: ${t}; scale: ${0.7 + 0.3 * t}` };
}

/** How far a spring of mass 1 is on its way after `t` seconds (Core Animation's, underdamped or critical). */
export function springAt([k, c, v]: number[], t: number): number {
  const a = c! / 2, w = Math.sqrt(Math.max(1e-6, k! - a * a)), b = (a - v!) / w;
  return 1 - Math.exp(-a * t) * (Math.cos(w * t) + b * Math.sin(w * t));
}

/** [FavoritePeekBadgeMotion] a response of 0.4 s, damped at 0.6. */
export const peekSpring = { stiffness: (2 * Math.PI / 0.4) ** 2, damping: (4 * Math.PI * 0.6) / 0.4, outMs: 100 };

/** Arc's bounce when a close button keeps its row: down to 90 % at once, and back without going past [SidebarRowView.bounce]. */
export function bounce(node: HTMLElement): void {
  if (!moves()) return;
  const ms = 500, steps = 20;
  node.animate(Array.from({ length: steps + 1 }, (_, i) => ({ scale: i === steps ? 1 : 0.9 + 0.1 * springAt([119, 21.8, 0], (i / steps) * (ms / 1000)) })), { duration: ms });
}

/** [ShinyToast.springIn] from 0.4 of its size, a frame or two after it is asked for. */
export function pop(_: Element): TransitionConfig {
  if (!moves()) return { duration: 150, css: (t) => `opacity: ${t}` };
  const ms = 450;
  return { delay: 30, duration: ms, easing: (t) => t, css: (t) => `scale: ${t >= 1 ? 1 : 0.4 + 0.6 * springAt([440, 28, 0], (t * ms) / 1000)}` };
}
/** And going: back to 0.4 while it fades. */
export const shrink = (_: Element): TransitionConfig => ({ duration: moves() ? 80 : 0, easing: bezier(0.25, 0.1, 0.25, 1), css: (t) => `scale: ${0.4 + 0.6 * t}; opacity: ${t}` });
/** [ShinyToast.pulse] */
export const pulse = (node: HTMLElement) => node.animate([{ scale: 1, easing: "ease-out" }, { scale: 1.044, offset: 0.2, easing: "ease-in-out" }, { scale: 1 }], { duration: 210 });

const drawnAt = (node: Element) => { const m = getComputedStyle(node).transform; return m && m !== "none" ? new DOMMatrixReadOnly(m).m41 : undefined; };

/** As far as it goes to be out of the window, past the side it is on. */
const outside = (node: HTMLElement, right?: boolean) => (right ? node.offsetWidth + parseFloat(getComputedStyle(node).right || "0") : -(node.offsetLeft + node.offsetWidth));

/** The hidden sidebar coming out over the page [FloatingSidebarSpring], from the window's edge or where it was on its way back. */
export function reveal(node: HTMLElement, { spring, right }: { spring?: number[]; right?: boolean }): TransitionConfig {
  const from = drawnAt(node) ?? outside(node, right), ms = 350;
  return { duration: moves() && spring ? ms : 0, easing: (t) => t, css: (t) => `transform: translateX(${(1 - (t >= 1 ? 1 : springAt(spring!, (t * ms) / 1000))) * from}px)` };
}

/** And going back: [FloatingSidebarController.Metrics] 0.102 s. */
export const tuckMs = 102, tuckEase = bezier(0.14, 0, 0.53, 1);
export function tuck(node: HTMLElement, right?: boolean): TransitionConfig {
  const from = drawnAt(node) ?? 0, to = outside(node, right);
  // Svelte runs a way out from 1 to 0.
  return { duration: moves() ? tuckMs : 0, easing: (t) => 1 - tuckEase(1 - t), css: (t) => `transform: translateX(${to + (from - to) * t}px)` };
}

/** The sidebar taking or giving back its width, at its side of the window. */
export function sidebar(node: Element, right?: boolean): TransitionConfig {
  const width = node.getBoundingClientRect().width;
  return { duration: moves() ? sidebarMs : 0, easing: sidebarEase, css: (_, u) => `margin-${right ? "right" : "left"}: ${-u * width}px` };
}

/** A bar over its page's top [ToolbarAutoHide]: from above the card, and back. */
export function hang(node: Element, { ms }: { ms: number }): TransitionConfig {
  const height = (node as HTMLElement).offsetHeight;
  // Svelte runs a way out from 1 to 0: Arc's ease in then is this ease out seen from its end.
  return { duration: moves() ? ms : 0, easing: bezier(0, 0, 0.58, 1), css: (_, u) => `transform: translateY(${-u * (height + 1)}px)` };
}

/** Told how long something over the page takes to go: App keeps the interface in front of it until then (engine: a notice). */
export const lingers = { over: (_ms: number) => {} };
const going = (ms: number) => { const real = moves() ? ms : 0; if (real) lingers.over(real); return real; };

/** For `{#key}` round what fades away: another number each time there is something again. Svelte would bring the one on its way out back instead, with what was typed in it. */
export const turns = () => { let there = false, n = 0; return (what: unknown) => { if (what && !there) n++; there = !!what; return n; }; };
/** A click while it fades is what is under it's, as on the Mac. */
const letsThrough = (node: Element) => node.closest<HTMLElement>(".veil")?.style.setProperty("pointer-events", "none");

/** [ArcMenuMotion] From 95 % about the tail's tip in 100 ms, clear in 50. Svelte runs a way out from 1 to 0 along the same curve: this one eases out both ways. */
export const menuEase = bezier(0.215, 0.61, 0.355, 1);
export const grow = (_: Element): TransitionConfig => ({ duration: moves() ? 100 : 0, easing: (t) => t, css: (t) => `scale: ${0.95 + 0.05 * menuEase(t)}; opacity: ${menuEase(Math.min(1, 2 * t))}` });
/** And gone in 70. */
export const go = (node: Element): TransitionConfig => (letsThrough(node), { duration: going(70), easing: menuEase, css: (t) => `scale: ${0.95 + 0.05 * t}; opacity: ${t}` });

/** A popover grows out of its arrow's tip (its transform-origin) and fades away. Cra's are NSPopovers, whose motion isn't in its code: these are macOS's usual values. */
export const popoverLook = { from: 0.94, open: 180, close: 150 };
export const unfold = (_: Element): TransitionConfig => ({ duration: moves() ? popoverLook.open : 0, easing: menuEase, css: (t) => `scale: ${popoverLook.from + (1 - popoverLook.from) * t}; opacity: ${t}` });
/** `goes`: told at once; Svelte's own `outrostart` comes a frame later, and a key could be first. */
export const fold = (node: Element, goes?: () => void): TransitionConfig => (typeof goes === "function" && goes(), letsThrough(node), { duration: going(popoverLook.close), css: (t) => `opacity: ${t}` });

/** A dialog goes as a sheet does [endSheet]: the dimming and it fade while it (`up`) goes back up a little. macOS's usual time too. */
export const sheetAway = (node: Element, how: boolean | (() => void) = false): TransitionConfig => (typeof how === "function" && how(), letsThrough(node), { duration: going(150), css: (t, u) => (how === true ? `translate: 0 ${-8 * u}px` : `opacity: ${t}`) });

/** A menu closes as macOS's, whose usual times these are (Cra's menus are the system's, not in its code): the row chosen blinks once, then all of it fades. */
export const menuLook = { blink: 75, fade: 150 };
export function away(node: Element): TransitionConfig {
  letsThrough(node);
  const { blink, fade } = menuLook, wait = moves() && node.querySelector(".chosen") ? blink : 0;
  return { delay: wait, duration: going(wait + fade) && fade, css: (t) => `opacity: ${t}` };
}
