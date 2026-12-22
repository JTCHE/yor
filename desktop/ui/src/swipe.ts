// The numbers of a swipe over the sidebar, ported from CraCore: SpaceSwipeLanding, LibrarySwipe, NewSpaceSwipe and
// WheelSpaceSwitch. CraCore's DesktopSwipeTests writes what theirs answer (test/swipe-samples.json).
export interface Sample { time: number; dx: number }

/** [LibrarySwipe.response] Arc's page spring, critically damped. */
export const omega = (2 * Math.PI) / 0.205;
/** How far from its end it is after `t` seconds, let go `x0` from it at `v` a second; and how fast it goes then. */
export const settling = (x0: number, v: number, t: number) => (x0 + (v + omega * x0) * t) * Math.exp(-omega * t);
export const settlingSpeed = (x0: number, v: number, t: number) => (v - omega * (v + omega * x0) * t) * Math.exp(-omega * t);

/** The spaces go half a point a point; a flick is 0.8 page a second [SpaceSwipeLanding]. */
export const pages = (travel: number, width: number) => (-travel * 0.5) / Math.max(1, width);
export const travelTo = (at: number, width: number) => -at * 2 * Math.max(1, width);
export const speed = (moved: number, span: number, width: number) => (span > 0.004 ? pages(moved, width) / span : 0);
export function landing(at: number, v: number, first: number, last: number): number {
  const step = Math.abs(v) > 0.8 ? Math.sign(v) : Math.abs(at) > 0.5 ? Math.sign(at) : 0;
  return step >= first && step <= last ? step : 0;
}
/** Where the strip shows for the fingers' travel, and how far past the last space it is pulled (trackSpaceSwipe). */
export function strip(travel: number, width: number, index: number, count: number, offersNew: boolean): { at: number; pull: number } {
  const band = (x: number) => 1 - 1 / (x * 0.55 + 1), first = -index || 0, last = count - 1 - index;
  let at = Math.max(-1, Math.min(1, pages(travel, width))), pull = 0;
  if (at < first) at = first - band(first - at) * 0.5;
  if (at > last) at = last + band(at - last) * 0.5;
  if (last === 0 && travel < 0 && offersNew) { pull = overscroll(-travel, width); at = pull / width; }
  return { at, pull };
}

/** [LibrarySwipe] 836 points for the whole way. */
export const travelPerReveal = 836;
const band = (x: number) => (1 - 1 / (x * 0.55 + 1)) * 0.5;
const past = (travel: number) => 185 * (1 - 1 / ((0.08 * Math.max(0, travel)) / 185 + 1));
export function revealed(start: number, travel: number, width: number, toward?: number): number | undefined {
  const r = start + travel / travelPerReveal;
  if (r < 0) return (toward ?? start) === 0 ? undefined : -band(-r);
  return r > 1 ? 1 + past((r - 1) * travelPerReveal) / Math.max(1, width) : r;
}
export const librarySpeed = (samples: Sample[]) => {
  const first = samples[0], last = samples.at(-1);
  return !first || !last || last.time - first.time <= 0.004 ? 0 : samples.reduce((s, x) => s + x.dx, 0) / (last.time - first.time) / travelPerReveal;
};
export const libraryTarget = (r: number, v: number) => (Math.abs(v) > 0.15 ? (v > 0 ? 1 : 0) : r > 0.5 ? 1 : 0);
/** The tabs under the Library as a swipe brings it. */
export const underAlpha = (r: number) => {
  const early = 1 - Math.max(0, r - 0.05) / 0.525, tail = ((1 - 0.3 / 0.525) * Math.max(0, 0.5 - r)) / 0.15;
  return Math.max(0, Math.min(early, tail));
};

/** [NewSpaceSwipe] past the last space. */
export const newSpace = { show: 15, fill: 22.5, hold: 0.1, strip: 82, disc: 30, gap: 12, past: 5, ring: 2.5, glyph: 12, stroke: 1.5, bulge: 0.22 };
export const overscroll = (travel: number, page: number) => (travel > 0 && page > 0 ? page * (1 - 1 / ((0.15 * (travel / 2)) / page + 1)) : 0);
const unit = (x: number) => Math.min(1, Math.max(0, x));
export const plus = (shown: number, pull: number) => {
  const v = unit(shown), n = newSpace, start = n.strip + n.past;
  return { x: start + v * (n.strip - n.gap - n.disc - start), alpha: unit(shown / 0.2), bulge: (n.strip - 10) * (1 - v), wash: unit(2 * shown), ring: unit(pull / n.fill), full: pull >= n.fill };
};
/** Its spring back to the edge: response 0.4, damping 0.8. */
export function plusSpring([value, velocity]: [number, number], target: number, dt: number): [number, number] {
  const w0 = (2 * Math.PI) / 0.4, z = 0.8, wd = w0 * Math.sqrt(1 - z * z), x0 = value - target, b = (velocity + z * w0 * x0) / wd;
  const e = Math.exp(-z * w0 * dt), c = Math.cos(wd * dt), s = Math.sin(wd * dt);
  return [target + e * (x0 * c + b * s), e * ((b * wd - z * w0 * x0) * c - (x0 * wd + z * w0 * b) * s)];
}

/** [WheelSpaceSwitch] a mouse's sideways wheel, or Shift with its wheel: lines, positive to the left as on the Mac. */
export class Wheel {
  private sum = 0;
  private last = -Infinity;
  private turned = -Infinity;
  step(dx: number, time: number): number {
    if (!dx || time - this.turned <= 0.25) return 0;
    if (time - this.last > 0.05) this.sum = 0;
    this.last = time;
    this.sum += dx;
    if (Math.abs(this.sum) <= 1) return 0;
    const step = this.sum < 0 ? 1 : -1;
    this.sum = 0;
    this.turned = time;
    return step;
  }
}
export function lines(dx: number, dy: number, shift: boolean): number | undefined {
  if (Math.abs(dx) > Math.abs(dy)) return dx;
  if (!shift) return undefined;
  return dx || dy || undefined;
}
/** The page `step` away: the Library is the one before the first space, and the ends stop. */
export function turn(step: number, index: number, count: number, inLibrary: boolean, allowed: boolean): number | "open" | "close" | undefined {
  if (inLibrary) return step > 0 ? "close" : undefined;
  const next = index + step;
  if (next < 0) return allowed && step < 0 ? "open" : undefined;
  return next < count && step ? next : undefined;
}
