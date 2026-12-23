import { springAt } from "./motion";

/** CopyCheck.points: the checkmark about its middle, for a link `glyph` points big. */
export function checkPoints(glyph: number): string {
  const s = glyph * 0.83, at = (x: number, y: number) => `${+(x * s).toFixed(3)} ${+(y * s).toFixed(3)}`;
  return `M${at(-0.425, 0.075)}L${at(-0.17, 0.425)}L${at(0.425, -0.425)}`;
}
/** CopyCheck's spring (724, 19.4), over 0.6 s. */
export const checkSpring = `linear(${Array.from({ length: 31 }, (_, i) => (i === 30 ? 1 : +springAt([724, 19.4, 0], (i / 30) * 0.6).toFixed(3))).join(", ")})`;
