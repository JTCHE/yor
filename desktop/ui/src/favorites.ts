/** FavoritesLayout.columns in CraCore, at Arc's sizes: how many favorites go side by side in `width` points. */
export function favoriteColumns(count: number, width: number, tile = 47, gap = 8, most = 4): number {
  let widest = 1;
  for (let n = 1; n <= most; n++) if ((width - (n - 1) * gap) / n >= tile) widest = n;
  if (count <= 0) return widest;
  const rows = Math.floor((count + widest - 1) / widest);
  return Math.floor((count + rows - 1) / rows);
}
