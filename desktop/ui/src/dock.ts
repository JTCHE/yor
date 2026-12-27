// CraCore's SpaceDock: how wide each space's cell is, and what of its icon it has room for.
const cell = 34, openCell = 22, narrowCell = 10, minCell = 8;
const even = (count: number, room: number) => Math.min(cell, Math.floor((Math.max(0, room) / count) * 2) / 2);

export const squeezed = (count: number, room: number, narrow = false) => count > 1 && even(count, room) < (narrow ? narrowCell : openCell);

/** `open`: the space in the wide cell of a squeezed dock. */
export function widths(count: number, open: number, room: number, narrow = false): number[] {
  if (count <= 0) return [];
  if (!squeezed(count, room, narrow)) return Array(count).fill(even(count, room));
  const rest = Math.max(minCell, Math.floor(((Math.max(0, room) - openCell) / (count - 1)) * 2) / 2);
  return Array.from({ length: count }, (_, i) => (i === open ? openCell : rest));
}

/** [SpaceDock.widthsWhileCreating] a cell more, for the space being made, and closer. */
export const whileMaking = (count: number, room: number): number[] => Array(count + 1).fill(Math.max(minCell, Math.min(28, Math.floor((Math.max(0, room) / (count + 1)) * 2) / 2)));

export const iconSize = (width: number) => Math.min(13, Math.max(8, Math.floor(width * 0.75)));

/** Whether the cells take more than `room`: the row is then cut off where that ends. */
export const overflows = (cells: number[], room: number) => cells.reduce((a, w) => a + w, 0) > Math.max(0, room);

/** How far such a row is scrolled to have the cell at `index` in the middle, as far as its ends let it; 0 for one that fits. */
export function centring(index: number, cells: number[], room: number): number {
  if (index < 0 || index >= cells.length || !overflows(cells, room)) return 0;
  const sum = (some: number[]) => some.reduce((a, w) => a + w, 0), x = sum(cells.slice(0, index)) + (cells[index]! - Math.max(0, room)) / 2;
  return Math.min(Math.max(0, x), sum(cells) - Math.max(0, room));
}
