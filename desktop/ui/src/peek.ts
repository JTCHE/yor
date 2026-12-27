// A Peek's places and motion: CraCore's PeekLayout, on its own numbers (peek.json, written by DesktopPeeks.json). `y` goes down.
import { bezier, springAt } from "./motion";
import look from "./peek.json";

export { look };
export interface Box { x: number; y: number; w: number; h: number }
/** The card on its way: its frame, its opacity and its buttons'. */
export interface Moment extends Box { opacity: number; buttons: number; /** How far a swipe moved its buttons, which keep their size. */ aside?: { x: number; y: number } }

const curve = (c: number[]) => bezier(c[0]!, c[1]!, c[2]!, c[3]!);
const easeOut = curve(look.easeOut), closes = curve(look.close);
/** `ease` over `span` (from, for: milliseconds), `t` milliseconds in. */
const along = (t: number, span: number[], ease: (u: number) => number) => ease((t - span[0]!) / span[1]!);

/** In the area right of the sidebar, the window's full height. */
export function cardIn(area: Box): Box {
  const w = Math.round(area.w * look.widthFraction);
  return { x: Math.round(area.x + area.w / 2 - w / 2), y: area.y + look.verticalInset, w, h: Math.max(0, area.h - 2 * look.verticalInset) };
}

/** Its buttons, top first. */
export const buttonsBeside = (card: Box): Box[] =>
  [0, 1, 2].map((i) => ({ x: card.x + card.w + look.buttonGap, y: card.y + Math.round((look.buttonTop + i * look.buttonPitch) * 2) / 2, w: look.button[0]!, h: look.button[1]! }));

/** Between the two: the centre and width `p` of the way, the height `q`. */
function between(from: Box, to: Box, p: number, q: number): Box {
  const cx = from.x + from.w / 2 + (to.x + to.w / 2 - from.x - from.w / 2) * p, cy = from.y + from.h / 2 + (to.y + to.h / 2 - from.y - from.h / 2) * p;
  const w = from.w + (to.w - from.w) * p, h = from.h + (to.h - from.h) * q;
  return { x: cx - w / 2, y: cy - h / 2, w, h };
}

export const openMs = Math.max(look.openFor, look.buttons[0]! + look.buttons[1]!);
/** `t` milliseconds into the open's spring, which goes a little past its place and back. */
const sprung = (t: number) => (t <= 0 ? 0 : springAt([...look.open, 0], t / 1000));
export const opening = (from: Box, card: Box, t: number): Moment => ({
  ...(t >= look.openFor ? card : between(from, card, sprung(t), sprung(t - look.heightLag))), opacity: along(t, look.fade, easeOut), buttons: along(t, look.buttons, easeOut),
});

/** `whole`: to the whole area, its link is gone. */
export const closeMs = (whole: boolean) => Math.max(whole ? look.closeToArea : look.closeScale, look.closeFade[0]! + look.closeFade[1]!);
export function closing(card: Box, to: Box, whole: boolean, t: number): Moment {
  const p = along(t, [0, whole ? look.closeToArea : look.closeScale], closes);
  return { ...between(card, to, p, p), opacity: 1 - along(t, look.closeFade, easeOut), buttons: 1 - along(t, [0, look.closeButtons], easeOut) };
}

/** The card `tug` points to the right under two fingers, smaller with it, or bigger to the left [PeekSwipe.moment]. */
export function pulled(card: Box, tug: number): Moment {
  const s = 1 - look.swipe.scale * tug, w = card.w * s, h = card.h * s, dw = w - card.w;
  return { x: card.x + card.w / 2 + tug - w / 2, y: card.y + (card.h - h) / 2, w, h, opacity: 1, buttons: 1, aside: { x: dw * (dw < 0 ? look.swipe.shrink : look.swipe.grow), y: (card.h - h) / 2 } };
}
const settles = curve(look.swipe.curve);
/** The tug `t` milliseconds after the fingers let go of it. */
export const settling = (tug: number, t: number) => tug * (1 - along(t, [0, look.swipe.settle], settles));
/** Closed by that swipe: from where it left the card into its link. */
export function swipedAway(held: Moment, to: Box, t: number): Moment {
  const u = Math.min(1, Math.max(0, t / look.swipe.travel)), p = u * u * (3 - 2 * u);
  return { ...between(held, to, p, p), opacity: 1 - along(t, [look.swipe.travel, look.swipe.away - look.swipe.travel], easeOut), buttons: held.buttons * (1 - along(t, [0, look.closeButtons], easeOut)), aside: held.aside };
}
/** What two fingers' travel makes of the card: nothing until they clearly go to the right. */
export class Tug {
  private x = 0; private y = 0; private follows?: boolean;
  /** The tug, or nothing. */
  move(dx: number, dy: number): number | undefined {
    this.x += dx; this.y += dy;
    if (this.follows === undefined && Math.max(Math.abs(this.x), Math.abs(this.y)) > look.swipe.slop) this.follows = Math.abs(this.x) > Math.abs(this.y) * look.swipe.sideways && this.x > 0;
    return this.follows ? this.x * look.swipe.tug : undefined;
  }
}

/** With Reduce Motion on the card fades where it is, both ways [PeekLayout.stillMoment]. */
export const still = (card: Box, t: number, leaving: boolean): Moment => { const p = along(t, [0, look.still], easeOut), shown = leaving ? 1 - p : p; return { ...card, opacity: shown, buttons: shown }; };

/** The scale of a page that has just been expanded, its card swelling and settling. */
export function popAt(t: number): number {
  const [scale, ms, peak] = look.pop as [number, number, number];
  if (t <= 0 || t >= ms) return 1;
  const x = t <= peak ? t / peak : (t - peak) / (ms - peak);
  return 1 + (scale - 1) * (t <= peak ? 1 - (1 - x) ** 2 : 1 - x * x * (3 - 2 * x));
}

/** How far the page behind is on its way back (or home again) after `t` milliseconds, and when it is there. */
export const standing = (t: number, back: boolean) => springAt([...(back ? look.back : look.comeBack), 0], t / 1000);
export const standingMs = 450;
/** A page slides to its new place in a split (panes.cc). */
export const slideMs = 200;
/** A page `w` × `h` stands `pageInset` in on every side when `p` is 1. */
export const stands = (p: number, w: number, h: number) => ({ x: w ? 1 - (2 * look.pageInset * p) / w : 1, y: h ? 1 - (2 * look.pageInset * p) / h : 1 });

/** A spring as a CSS easing, for a change of its buttons. */
export function springEase(spring: number[]): string {
  const ms = Math.min(1000, Math.ceil((9 / (spring[1]! / 2)) * 1000 / 10) * 10);
  return `${ms}ms linear(${Array.from({ length: 31 }, (_, i) => (i === 30 ? 1 : Math.round(springAt([...spring, 0], (i / 30) * ms / 1000) * 1e4) / 1e4)).join(", ")})`;
}

/** Everything but `box`, for a clip path with the even-odd rule; `t` and `r` round its top and bottom corners. */
export const around = ({ x, y, w, h }: Box, t: number, r: number) =>
  `M${x + t} ${y}h${w - 2 * t}a${t} ${t} 0 0 1 ${t} ${t}v${h - t - r}a${r} ${r} 0 0 1 ${-r} ${r}h${2 * r - w}a${r} ${r} 0 0 1 ${-r} ${-r}v${t + r - h}a${t} ${t} 0 0 1 ${t} ${-t}Z`;
export const allBut = (cuts: string[]) => `path(evenodd, "M-99 -99H9999V9999H-99Z${cuts.join("")}")`;
