// The first launch's show (CraCore's FirstLaunchIntro, which test/intro-samples.json comes from): Cra's four colours come in one
// at a time, circle the middle and curl into the mark, which settles on the cover. In the window's points, 928 × 544.
export interface Dot { x: number; y: number; size: number; opacity: number; ripple: number; rippleOpacity: number }
export interface Stroke { points: [number, number][]; width: number; outline: number; outlineOpacity: number }
export interface Frame { stage: number; show: number; dots: Dot[]; strokes: Stroke[]; cover: { mark: number; title: number; body: number; button: number }; ended: boolean }

/** The mark's yellow, green, red and blue (brand/cra-segments.svg), and its arcs, from and to in degrees. */
export const colours = ["#f6c34a", "#4fbe7e", "#f0574f", "#3f6df5"];
const arcs = [[120, 52], [184, 114], [248, 178], [308, 242]] as const;
export const length = 5.1;
const beats = [0.5, 0.9, 1.3, 1.7], pop = 0.4, spread = 1.1, curl = [2.5, 3.3] as const, stagger = 0.06, orbit = 150, dotSize = 16, ripples = 46, radius = 18;
const hero = { x: 464, y: 272, size: 168 }, home = { x: 60, y: 178, size: 56 }, skipFade = 0.4;

const clamp = (x: number) => Math.min(Math.max(x, 0), 1), ease = (x: number) => { x = clamp(x); return x * x * (3 - 2 * x); };
const progress = (t: number, from: number, to: number) => ease((t - from) / (to - from)), lerp = (a: number, b: number, p: number) => a + (b - a) * p;
const spin = (t: number) => -150 * (1 - progress(t, 0, 3.5));
function circling(k: number, t: number) {
  const a = (((arcs[k]![0] + arcs[k]![1]) / 2 + spin(t)) * Math.PI) / 180;
  return { x: hero.x + orbit * Math.cos(a), y: hero.y + orbit * Math.sin(a) };
}

/** An arc part way (`p`) from its colour's dot to its place in the mark: its middle goes straight there as it lengthens and bends. */
function stroke(k: number, p: number, t: number, at: { x: number; y: number }, scale: number): Stroke {
  const turn = (spin(t) * Math.PI) / 180, a = (((arcs[k]![0] + arcs[k]![1]) / 2) * Math.PI) / 180, from = circling(k, t);
  const place = (x: number, y: number) => [(x * Math.cos(turn) - y * Math.sin(turn)) * scale, (x * Math.sin(turn) + y * Math.cos(turn)) * scale] as const;
  const [mx, my] = place(radius * Math.cos(a), radius * Math.sin(a)), x = lerp(from.x, at.x + mx, p), y = lerp(from.y, at.y + my, p);
  const long = radius * (((arcs[k]![0] - arcs[k]![1]) * Math.PI) / 180) * p, bend = p / radius;
  const points = Array.from({ length: 17 }, (_, i): [number, number] => {
    const s = long * (i / 16 - 0.5), u = bend < 1e-9 ? s : Math.sin(bend * s) / bend, v = bend < 1e-9 ? 0 : (1 - Math.cos(bend * s)) / bend;
    const [dx, dy] = place(Math.sin(a) * u - Math.cos(a) * v, -Math.cos(a) * u - Math.sin(a) * v);
    return [x + dx, y + dy];
  });
  const width = lerp(dotSize, 12 * scale, p);
  return { points, width, outline: lerp(width - 2, 19 * scale, p), outlineOpacity: p > 0 ? 1 : 0 };
}

function playing(t: number): Frame {
  const done = t >= length, settled = progress(t, 3.75, 4.65), span = curl[1] - curl[0] - stagger * 3;
  const at = { x: lerp(hero.x, home.x, settled), y: lerp(hero.y, home.y, settled) }, scale = lerp(hero.size, home.size, settled) / 64;
  return {
    stage: 1 - progress(t, 4, 4.8), show: done ? 0 : 1, ended: done,
    dots: t >= curl[0] ? [] : beats.map((on, k) => {
      const x = clamp((t - on) / pop), r = clamp((t - on) / spread);
      return { ...circling(k, t), size: dotSize * ease(x) * (1 + 0.3 * Math.sin(Math.PI * x)), opacity: x > 0 ? 1 : 0,
        ripple: dotSize / 2 + (ripples - dotSize / 2) * (1 - (1 - r) ** 3), rippleOpacity: r > 0 && r < 1 ? 0.55 * (1 - r) : 0 };
    }),
    strokes: done || t < curl[0] ? [] : arcs.map((_, k) => stroke(k, progress(t, curl[0] + stagger * k, curl[0] + stagger * k + span), t, at, scale)),
    cover: { mark: done ? 1 : 0, title: progress(t, 4.15, 4.75), body: progress(t, 4.3, 4.9), button: progress(t, 4.45, 5.05) },
  };
}

/** `t` seconds in; after Escape at `skipped`, that moment fades out as the cover comes in whole. */
export function frame(t: number, skipped?: number): Frame {
  if (skipped === undefined || skipped >= length) return playing(t);
  const left = 1 - progress(t, skipped, skipped + skipFade), f = playing(skipped), up = (v: number) => v + (1 - v) * (1 - left);
  if (left === 0) return { stage: 0, show: 0, dots: [], strokes: [], cover: { mark: 1, title: 1, body: 1, button: 1 }, ended: true };
  return { ...f, stage: f.stage * left, show: left, cover: { mark: up(f.cover.mark), title: up(f.cover.title), body: up(f.cover.body), button: up(f.cover.button) }, ended: false };
}
