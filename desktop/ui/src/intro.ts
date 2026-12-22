// The first launch's show, with the beats of the Mac's (CraCore's FirstLaunchIntro, which test/intro-samples.json comes from): Yor's
// three colours come in one at a time, circle the middle and grow into the mark, its arms and then its foot, which settles on the
// cover. In the window's points, 928 × 544.
export interface Dot { x: number; y: number; size: number; opacity: number; ripple: number; rippleOpacity: number }
/** One of the mark's shapes (mark.ts), its canvas's corner at `x`, `y`; `grown`, 0 to 1, from its dot to its place. */
export interface Piece { x: number; y: number; scale: number; grown: number }
export interface Frame { stage: number; show: number; dots: Dot[]; pieces: Piece[]; cover: { mark: number; title: number; body: number; button: number }; ended: boolean }

/** The mark's violet, blue and pink, in mark.ts's order. */
export const colours = ["#4121a4", "#103ddf", "#f660c8"];
/** Where each shape's middle is on the mark's canvas; the order they come in, and where their dots circle, in degrees. */
const middles = [[32, 41], [18, 21], [46, 21]] as const, turnOf = [2, 0, 1], angles = [90, 210, 330];
export const length = 5.1;
const beats = [0.5, 0.9, 1.3], pop = 0.4, spread = 1.1, curl = [2.5, 3.3] as const, stagger = 0.09, orbit = 150, dotSize = 16, ripples = 46;
const hero = { x: 464, y: 272, size: 168 }, home = { x: 60, y: 178, size: 56 }, skipFade = 0.4;

const clamp = (x: number) => Math.min(Math.max(x, 0), 1), ease = (x: number) => { x = clamp(x); return x * x * (3 - 2 * x); };
const progress = (t: number, from: number, to: number) => ease((t - from) / (to - from)), lerp = (a: number, b: number, p: number) => a + (b - a) * p;
const spin = (t: number) => -150 * (1 - progress(t, 0, 3.5));
function circling(k: number, t: number) {
  const a = ((angles[k]! + spin(t)) * Math.PI) / 180;
  return { x: hero.x + orbit * Math.cos(a), y: hero.y + orbit * Math.sin(a) };
}

/** A shape part way from its dot to its place in the mark, upright all along: its middle goes straight there as it grows. */
function piece(k: number, p: number, t: number, at: { x: number; y: number }, scale: number): Piece {
  const from = circling(k, t), [mx, my] = middles[k]!, now = lerp(dotSize / 22, scale, p);
  const x = lerp(from.x, at.x + (mx - 32) * scale, p), y = lerp(from.y, at.y + (my - 32) * scale, p);
  return { x: x - mx * now, y: y - my * now, scale: now, grown: p };
}

function playing(t: number): Frame {
  const done = t >= length, settled = progress(t, 3.75, 4.65), span = curl[1] - curl[0] - stagger * 2;
  const at = { x: lerp(hero.x, home.x, settled), y: lerp(hero.y, home.y, settled) }, scale = lerp(hero.size, home.size, settled) / 64;
  return {
    stage: 1 - progress(t, 4, 4.8), show: done ? 0 : 1, ended: done,
    dots: t >= curl[0] ? [] : turnOf.map((turn, k) => {
      const x = clamp((t - beats[turn]!) / pop), r = clamp((t - beats[turn]!) / spread);
      return { ...circling(k, t), size: dotSize * ease(x) * (1 + 0.3 * Math.sin(Math.PI * x)), opacity: x > 0 ? 1 : 0,
        ripple: dotSize / 2 + (ripples - dotSize / 2) * (1 - (1 - r) ** 3), rippleOpacity: r > 0 && r < 1 ? 0.55 * (1 - r) : 0 };
    }),
    pieces: done || t < curl[0] ? [] : turnOf.map((turn, k) => piece(k, progress(t, curl[0] + stagger * turn, curl[0] + stagger * turn + span), t, at, scale)),
    cover: { mark: done ? 1 : 0, title: progress(t, 4.15, 4.75), body: progress(t, 4.3, 4.9), button: progress(t, 4.45, 5.05) },
  };
}

/** `t` seconds in; after Escape at `skipped`, that moment fades out as the cover comes in whole. */
export function frame(t: number, skipped?: number): Frame {
  if (skipped === undefined || skipped >= length) return playing(t);
  const left = 1 - progress(t, skipped, skipped + skipFade), f = playing(skipped), up = (v: number) => v + (1 - v) * (1 - left);
  if (left === 0) return { stage: 0, show: 0, dots: [], pieces: [], cover: { mark: 1, title: 1, body: 1, button: 1 }, ended: true };
  return { ...f, stage: f.stage * left, show: left, cover: { mark: up(f.cover.mark), title: up(f.cover.title), body: up(f.cover.body), button: up(f.cover.button) }, ended: false };
}
