// FolderGlyphView: a 16 pt folder of two panels hinged at their bottom left. Open, both turn towards you, the front
// tipping forward and the back leaning away.
export const SIDE = 16, TAB = 4, CORNER = 2, SLANT = 2;
const DEPTH = 1 / 0.0029129464;
export const turned = (back: boolean, open: boolean) => `perspective(${DEPTH.toFixed(3)}px) translateX(${open ? 3 : 0}px) rotateY(${open ? 32 : 0}deg) rotateX(${open ? (back ? 28 : -30) : 0}deg)`;

/** Its lines at this screen's scale, on whole pixels. */
export function shape(scale: number): { line: number; back: string } {
  const px = (v: number) => Math.round(v * scale) / scale, r = CORNER, w = SIDE, h = SIDE;
  return { line: px(1.25), back: `M${r} 0H${px(0.41 * w)}L${px(0.58 * w)} ${SLANT}H${w - r}a${r} ${r} 0 0 1 ${r} ${r}V${h - r}a${r} ${r} 0 0 1 ${-r} ${r}H${r}a${r} ${r} 0 0 1 ${-r} ${-r}V${r}a${r} ${r} 0 0 1 ${r} ${-r}Z` };
}

/** Everything but where the front panel is on screen: the see-through White and Black folders' back shows only there. */
export function hole(open: boolean): string {
  const rad = Math.PI / 180, turnY = open ? 32 * rad : 0, turnX = open ? -30 * rad : 0, high = SIDE - TAB, points: string[] = [];
  for (const [cx, cy, from] of [[SIDE - CORNER, CORNER, -90], [SIDE - CORNER, high - CORNER, 0], [CORNER, high - CORNER, 90], [CORNER, CORNER, 180]] as const)
    for (let step = 0; step <= 4; step++) {
      const at = (from + step * 22.5) * rad, x = cx + CORNER * Math.cos(at), y = cy + CORNER * Math.sin(at) - high;
      // rotateX, rotateY, the 3 pt, then the perspective, about the bottom left.
      const y1 = y * Math.cos(turnX), z1 = y * Math.sin(turnX), x2 = x * Math.cos(turnY) + z1 * Math.sin(turnY) + (open ? 3 : 0), z2 = -x * Math.sin(turnY) + z1 * Math.cos(turnY), w = 1 - z2 / DEPTH;
      points.push(`${(x2 / w).toFixed(3)}px ${(y1 / w + SIDE).toFixed(3)}px`);
    }
  return `polygon(evenodd, -16px -16px, 32px -16px, 32px 32px, -16px 32px, -16px -16px, ${points.join(", ")}, ${points[0]})`;
}
