/** FavoritesLayout in CraCore, at Arc's sizes: how many favorites go side by side in `width` points. Past Arc's four they are
    smaller, as many as fit. */
export function favoriteColumns(count: number, width: number, most = 4, narrow = false): number {
  const dense = narrow || most > 4, gap = dense ? 6 : 8, least = dense ? 32 : 47;
  let widest = 1;
  for (let n = 1; n <= most; n++) if ((width - (n - 1) * gap) / n >= least) widest = n;
  if (count <= 0 || dense) return widest;
  const rows = Math.floor((count + widest - 1) / widest);
  return Math.floor((count + rows - 1) / rows);
}

/** The grid: `tracks` columns, of which a tile takes `span`, and each from `short` on (a short last row's, stretched) `wide`.
    `height`: a tile's, when it isn't the usual one (`tall`). `narrow`: "Fit more in a narrow sidebar". */
export function favoriteGrid(count: number, width: number, most = 4, stretch = false, narrow = false, tall = 47): { tracks: number; gap: number; height?: number; span: number; short: number; wide: number } {
  const columns = favoriteColumns(count, width, most, narrow), left = count % columns, dense = narrow || most > 4, gap = dense ? 6 : 8;
  const height = dense ? { height: Math.min(tall, Math.floor((width - (columns - 1) * gap) / columns)) } : {};
  return stretch && left && count > 0 ? { tracks: columns * left, gap, ...height, span: left, short: count - left, wide: columns } : { tracks: columns, gap, ...height, span: 1, short: count, wide: 1 };
}

/** FavoritesLayout.slot(at:): the place among `count` a tile dragged over the grid would land in, a gap going to the nearer side. */
export function slotAt(x: number, y: number, width: number, count: number, grid: ReturnType<typeof favoriteGrid>, tall = 47): number {
  const columns = grid.tracks / grid.span, rows = Math.ceil(count / columns), clamp = (v: number, most: number) => Math.min(Math.max(Math.floor(v), 0), most);
  const row = clamp((y + grid.gap / 2) / ((grid.height ?? tall) + grid.gap), rows - 1), across = row * columns < grid.short ? columns : grid.tracks / grid.wide;
  const column = clamp((x + grid.gap / 2) / ((width - (across - 1) * grid.gap) / across + grid.gap), columns - 1);
  return Math.min(row * columns + column, count - 1);
}
