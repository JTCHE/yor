// [SplitLayoutMenu] A split's layout drawn in 20 by 14: a small window, its panes cut out of it.
export interface SplitPicture { /** How many panes each line has [SplitLayoutPreset.lineCounts]. */ lines: number[]; /** Its lines are columns, side by side. */ across: boolean }

/** The panes, [x, y, width, height], the first at the top left [SplitLayoutMenu.paneRects]. */
export function paneRects({ lines, across }: SplitPicture): number[][] {
  const inset = 0.5 + 1.25, gap = 1.25, w = 20 - 2 * inset, h = 14 - 2 * inset;
  const line = ((across ? w : h) - gap * (lines.length - 1)) / lines.length;
  return lines.flatMap((count, l) => Array.from({ length: count }, (_, i) => {
    const pane = ((across ? h : w) - gap * (count - 1)) / count, along = inset + l * (line + gap), beside = inset + i * (pane + gap);
    return across ? [along, beside, line, pane] : [beside, along, pane, line];
  }));
}
const round = ([x, y, w, h]: number[], r: number) => `M${x! + r} ${y}h${w! - 2 * r}a${r} ${r} 0 0 1 ${r} ${r}v${h! - 2 * r}a${r} ${r} 0 0 1-${r} ${r}h${2 * r - w!}a${r} ${r} 0 0 1-${r}-${r}v${2 * r - h!}a${r} ${r} 0 0 1 ${r}-${r}Z`;
/** Filled by the even-odd rule. */
export const picturePath = (of: SplitPicture) => round([0.5, 0.5, 19, 13], 2.5) + paneRects(of).map((r) => round(r, 1)).join("");
