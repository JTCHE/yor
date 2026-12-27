// The path of a download thrown at the Library button [DownloadFlight.Trajectory], and how its glyph looks on the way.
export const flight = { gravity: 2630, apex: 90, start: 32, top: 48, end: 10, ring: 2.5, glow: 9 };
/** [DownloadLandingButton] in pixels and milliseconds; the badge's centre is that far inside the button's top corner. */
export const landing = { size: 46, corner: 11, inset: 20, fill: "rgb(11 6 80)", badge: 21, badgeX: 5, badgeY: 4, slide: 250, stays: 2000 };
interface At { x: number; y: number }
/** Points and pixels a second; the apex is above the higher of the two ends, the sideways speed constant. */
export function thrown(from: At, to: At, landed = flight.end) {
  const g = flight.gravity, apexY = Math.min(from.y, to.y) - flight.apex;
  const apexTime = Math.sqrt((2 * (from.y - apexY)) / g), duration = apexTime + Math.sqrt((2 * (to.y - apexY)) / g);
  const vx = (to.x - from.x) / duration, vy = -g * apexTime, top = apexTime / duration;
  return {
    duration, apexTime,
    /** `p`: 0 at the pointer, 1 at the button. Its middle, diameter, opacity, and how far the arrow is turned, in degrees. */
    at(p: number) {
      const t = p * duration, turn = Math.min(1, p / 0.5);
      return {
        x: from.x + vx * t, y: from.y + vy * t + (g * t * t) / 2,
        size: p < top ? flight.start + ((flight.top - flight.start) * p) / top : flight.top - ((flight.top - landed) * (p - top)) / (1 - top),
        opacity: Math.min(1, p / top), turn: -45 * (1 - turn * turn * (3 - 2 * turn)),
      };
    },
  };
}
/** [DownloadLanding, DownloadTuck] The file falling on the button and taking the glyph down with it; the file turning into the glyph, which swells. */
export const drop = { ms: 400, times: [0, 0.375, 0.5, 0.825, 1], file: [-6, 12, 12, -2, 0], glyph: [0, 6, 6, -1, 0], fade: 150 };
export const tuck = { ms: 150, turn: 45, scale: 0.5, bounceMs: 250, peak: 1.23 };
/** [LibraryButtonView.binOffset] its middle from the button's, its side, and its badge's. */
export const bin = { x: 9, y: -12, side: 32, badge: 20 };
const curves = ["ease-in-out", "linear", "ease-in-out", "ease-in-out", "linear"];
export const falls = (offsets: number[]): Keyframe[] => offsets.map((y, i) => ({ translate: `0 ${y}px`, offset: drop.times[i], easing: curves[i] }));

/** [DownloadsTrayMotion] The list over the button: out of a stack, the highest row from furthest; back down as it fades, the bottom row first. */
export const tray = { omega: 45, ms: 300, from: 24, each: 42, close: 56, closeMs: 110, apart: 15, openWait: 125, closeWait: 70, dockWait: 500 };
/** Its spring, critically damped, as an easing. */
export const trayEase = `linear(${Array.from({ length: 25 }, (_, i) => { const t = (tray.omega * tray.ms * i) / 24 / 1000; return i === 24 ? 1 : +(1 - Math.exp(-t) * (1 + t)).toFixed(4); }).join(", ")})`;
