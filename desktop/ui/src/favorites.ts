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

/** [FavoriteTileCells] A split's tile, cut by `cut` px between its panes: whole pixels, the last taking what rounding leaves. From the tile's `side` that is cut. */
export const cut = 2;
export function cells(side: number, count: number): [from: number, to: number][] {
  const each = (side - (count - 1) * cut) / count;
  let start = 0;
  return Array.from({ length: count }, (_, i) => { const from = start, to = i === count - 1 ? side : Math.round(start + each); start = to + cut; return [from, to]; });
}
/** The tile's mask with those cuts. */
export const cutMask = (of: ReturnType<typeof cells>, vertical: boolean) =>
  `linear-gradient(${vertical ? 180 : 90}deg, ${of.slice(0, -1).map(([, to], i) => `#000 ${i ? of[i]![0] : 0}px ${to}px, transparent ${to}px ${of[i + 1]![0]}px`).join(", ")}, #000 ${of.at(-1)![0]}px)`;
