// Where the address's bar opens over the focused pane of a split [CommandBarPlacement.topLeft], in the window.
/** Its top above the pane's middle, how near the window's edges it comes, and five rows' height: the field never moves with them. */
export const barPlace = { above: 168.5, inset: 80, height: 328.5 };
interface Box { x: number; y: number; width: number; height: number }

/** `value` between the two, or `other` in a window with no room between them. */
const kept = (value: number, low: number, high: number, other: number) => (low <= high ? Math.min(Math.max(value, low), high) : other);

export function overPane(pane: Box, window: { width: number; height: number }, width: number): { left: number; top: number } {
  const { above, inset, height } = barPlace;
  return {
    left: kept(pane.x + pane.width / 2 - width / 2, inset, window.width - inset - width, window.width / 2 - width / 2),
    top: kept(pane.y + pane.height / 2 - above, inset, window.height - inset - height, window.height / 2 - above),
  };
}
