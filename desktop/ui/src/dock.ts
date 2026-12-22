// CraCore's SpaceDock: how wide each space's cell is, and what of its icon it has room for.
const cell = 34, openCell = 22, narrowCell = 10;
const even = (count: number, room: number) => Math.min(cell, Math.floor((Math.max(0, room) / count) * 2) / 2);

export const squeezed = (count: number, room: number, narrow = false) => count > 1 && even(count, room) < (narrow ? narrowCell : openCell);

/** `open`: the space in the wide cell of a squeezed dock. */
export function widths(count: number, open: number, room: number, narrow = false): number[] {
  if (count <= 0) return [];
  if (!squeezed(count, room, narrow)) return Array(count).fill(even(count, room));
  const rest = Math.max(4, Math.floor(((Math.max(0, room) - openCell) / (count - 1)) * 2) / 2);
  return Array.from({ length: count }, (_, i) => (i === open ? openCell : rest));
}

export const iconSize = (width: number) => Math.min(13, Math.max(8, Math.floor(width * 0.75)));
