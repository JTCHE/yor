// Where a dragged row lands: over the top or bottom part of a row it goes beside it, over a folder's middle inside it.
export interface Spot { list: string; index: number; into?: boolean }

/** Resting this long on a row's middle makes a split of the two (CraCore's SidebarSplitHold). */
export const splitHold = 200;
export const onMiddle = (share: number) => share >= 0.25 && share <= 0.75;

/** `share`: how far down the row the pointer is, 0 to 1. `index`: the row's place in `list`. */
export function spot(list: string, index: number, share: number, folder?: string): Spot {
  if (folder && share > 0.25 && share < 0.75) return { list: folder, index: 0, into: true };
  return { list, index: share < 0.5 ? index : index + 1 };
}
