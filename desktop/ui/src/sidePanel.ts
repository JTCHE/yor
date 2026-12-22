// An extension's side panel beside the pages: ExtensionSidePanelWidth and ExtensionSidePanelLook (CraCore).
export const limits = { minimum: 320, maximum: 640 };

/** How wide the panel is in `room` (the pages' place, the gap included), or 0 where it doesn't fit beside `pages`: it comes back
 *  once the window is wide enough. */
export function panelWidth(wanted: number, room: number, gap: number, pages: number): number {
  const most = room - gap - pages;
  return most < limits.minimum ? 0 : Math.round(Math.max(limits.minimum, Math.min(wanted, limits.maximum, most)));
}

/** The header's measures, in the card or above it. */
export const header = (above: boolean) => above
  ? { height: 40, gap: 16, weight: 400, glyph: 15, trailing: 6, alpha: 0.55 }
  : { height: 36, gap: 8, weight: 500, glyph: 11, trailing: 8, alpha: 0.7 };
