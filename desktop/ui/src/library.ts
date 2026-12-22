// The Library's sizes and motion: LibraryWidth, LibrarySwipe, LibraryRailTile and LibraryGlyph in CraCore, whose numbers and
// drawings are in rail.json, written from there.
import { density } from "./density.svelte";
import rail from "./rail.json";

export { rail };
const { width: W, cards: C, tile: T, glyph: G } = rail;

/** [SpacesManagerMetrics.width] */
export const cardsWidth = (spaces: number) => W.rail + C.lead + spaces * C.card + Math.max(0, spaces - 1) * C.gap + C.plusGap + C.plus + C.trail;
export const cardX = (at: number) => C.lead + at * (C.card + C.gap);
/** [LibraryWidth.sidebar] */
export const libraryWidth = (page: string, spaces: number, window: number) => page === "spaces"
  ? Math.max(W.standard, Math.min(cardsWidth(spaces), window - W.pageRoom)) : Math.min(W.standard, Math.max(W.minimum, window - W.pageMinimum));
/** [LibraryWidth.page] `tabs`: the tab sidebar's width, nothing when it was hidden. */
export const pageWidth = (window: number, library: number, tabs: number | undefined, inset: number) =>
  tabs === undefined ? window - 2 * inset : Math.max(window - tabs - inset, window - library - inset);
/** [SpaceCardReorder.preview] where the card dragged to `x` goes. */
export const cardSlot = (x: number, count: number) => Math.floor(Math.min(Math.max(0, (x + C.gap / 2) / (C.card + C.gap)), count - 1));

/** [LibraryRailTile.column], 57 and 47 px kept clear, 2 px between two tiles. */
export function column(count: number, height: number) {
  const slot = Math.min(T.slot, Math.max(T.icon + 6, (height - 104) / Math.max(1, count))), tile = Math.min(slot - 2, T.height), labels = slot > T.floor;
  const stack = labels ? T.icon + T.gap + T.line : T.icon;
  return { top: Math.max(57, (height - (slot * (count - 1) + tile)) / 2 - 5), slot, tile, labels, icon: (tile - stack) / 2 - (T.box - T.icon) / 2, label: (tile - T.icon - T.gap - T.line) / 2 + T.icon + T.gap };
}

/** [LibraryGlyph.Pose]: the star's place and turn, the dot's, the triangle's place and turn. */
export type Pose = number[];
export interface GlyphFrame { pose: Pose; dot: boolean; scale: number; opacity: number; pieces: number; lift: number }
const decay = (t: number) => { const u = G.omega * Math.max(0, t); return (1 + u) * Math.exp(-u); };

/** [LibraryGlyph.Motion], in seconds. */
export class GlyphMotion {
  private start = -Infinity;
  private before = -Infinity;
  private from: Pose;
  private speed: Pose;
  private scale = 1;
  private opacity = 1;
  constructor(public target: Pose = G.rest) { this.from = target; this.speed = target.map(() => 0); }

  head(to: Pose, at: number): void {
    if (to === this.target) return;
    const now = this.frame(at), [, speed] = this.spring(at);
    [this.from, this.speed, this.scale, this.opacity, this.target, this.before, this.start] = [now.pose, speed, now.scale, now.opacity, to, this.start, at];
  }
  settled(at: number): boolean { return at - this.start >= G.settle; }
  frame(at: number): GlyphFrame {
    const e = at - this.start, lift = (p: Pose) => Math.min(1, Math.max(0, (G.rest[1]! - p[1]!) / (G.rest[1]! - G.hovered[1]!)));
    if (e >= G.settle) return { pose: this.target, dot: true, scale: 1, opacity: 1, pieces: 1, lift: lift(this.target) };
    const [pose] = this.spring(at), previous = at - this.before, gone = (t: number) => t >= G.swap && t < G.back;
    if (e >= G.back) [pose[3], pose[4]] = [this.target[3]!, this.target[4]!];
    const f = Math.max(0, e) / G.swap, old = e < G.swap;
    return {
      pose, dot: !gone(e) && !gone(previous), scale: old ? this.scale + (G.oldScale - this.scale) * f : 1 + (G.newScale - 1) * decay(e - G.swap),
      opacity: old ? this.opacity + (G.oldOpacity - this.opacity) * f * f : 1, pieces: previous < 0.8 ? 0.5 : 1, lift: lift(pose),
    };
  }
  private spring(at: number): [Pose, Pose] {
    const e = Math.max(0, at - this.start), w = G.omega, k = Math.exp(-w * e);
    if (!(e < G.settle)) return [[...this.target], this.target.map(() => 0)];
    const d = this.from.map((x, i) => x - this.target[i]!);
    return [d.map((d0, i) => this.target[i]! + (d0 + (this.speed[i]! + w * d0) * e) * k), d.map((d0, i) => (this.speed[i]! - w * (this.speed[i]! + w * d0) * e) * k)];
  }
}

/** A canvas `width` by `height` in CSS pixels, cleared; nothing where there is none to draw on. */
export function sheet(canvas: HTMLCanvasElement | OffscreenCanvas, width: number, height: number) {
  const scale = density(), w = Math.round(width * scale), h = Math.round(height * scale);
  if (canvas.width !== w || canvas.height !== h) [canvas.width, canvas.height] = [w, h];
  const ctx = canvas.getContext("2d") as CanvasRenderingContext2D | null;
  ctx?.setTransform(1, 0, 0, 1, 0, 0);
  ctx?.clearRect(0, 0, w, h);
  return ctx && { ctx, scale };
}
