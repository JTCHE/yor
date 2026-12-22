// The path of a download thrown at the Library button [DownloadFlight.Trajectory], and how its glyph looks on the way.
export const flight = { gravity: 2630, apex: 90, start: 32, top: 48, end: 10, ring: 2.5, glow: 9 };
interface At { x: number; y: number }
/** Points and pixels a second; the apex is above the higher of the two ends, the sideways speed constant. */
export function thrown(from: At, to: At) {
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
        size: p < top ? flight.start + ((flight.top - flight.start) * p) / top : flight.top - ((flight.top - flight.end) * (p - top)) / (1 - top),
        opacity: Math.min(1, p / top), turn: -45 * (1 - turn * turn * (3 - 2 * turn)),
      };
    },
  };
}
