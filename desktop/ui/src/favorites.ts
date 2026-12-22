/** FavoritesLayout in CraCore, at Arc's sizes: how many favorites go side by side in `width` points. Past Arc's four they are
    smaller, as many as fit. */
export function favoriteColumns(count: number, width: number, most = 4): number {
  const dense = most > 4, gap = dense ? 6 : 8, least = dense ? 32 : 47;
  let widest = 1;
  for (let n = 1; n <= most; n++) if ((width - (n - 1) * gap) / n >= least) widest = n;
  if (count <= 0 || dense) return widest;
  const rows = Math.floor((count + widest - 1) / widest);
  return Math.floor((count + rows - 1) / rows);
}

/** The grid: `tracks` columns, of which a tile takes `span`, and each from `short` on (a short last row's, stretched) `wide`.
    `height`: a tile's, when it isn't Arc's. */
export function favoriteGrid(count: number, width: number, most = 4, stretch = false): { tracks: number; gap: number; height?: number; span: number; short: number; wide: number } {
  const columns = favoriteColumns(count, width, most), left = count % columns, dense = most > 4, gap = dense ? 6 : 8;
  const height = dense ? { height: Math.min(47, Math.floor((width - (columns - 1) * gap) / columns)) } : {};
  return stretch && left && count > 0 ? { tracks: columns * left, gap, ...height, span: left, short: count - left, wide: columns } : { tracks: columns, gap, ...height, span: 1, short: count, wide: 1 };
}
