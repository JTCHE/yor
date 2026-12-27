// CraCore's LinkRouteList: a route held in Air Traffic Control. `pitches`: each row's height with the space under it.

/// Where the row at `from`, moved by `by`, lands: it passes a neighbour once its centre passes the one that neighbour has at rest.
export function dropIndex(from: number, by: number, pitches: number[]): number {
  let top = 0;
  const centres = pitches.map((p) => { top += p; return top - p / 2; });
  const held = centres[from]! + by;
  let to = from;
  while (to + 1 < centres.length && held > centres[to + 1]!) to++;
  while (to > 0 && to <= from && held < centres[to - 1]!) to--;
  return to;
}

const sum = (some: number[]): number => some.reduce((a, b) => a + b, 0);

/// How far from its old place the row dropped at `to` rests.
export const restOffset = (from: number, to: number, pitches: number[]): number =>
  to > from ? sum(pitches.slice(from + 1, to + 1)) : -sum(pitches.slice(to, from));

/// How far the row at `index` makes room while the one at `from` is held over `to`.
export const shiftOf = (index: number, from: number, to: number, pitches: number[]): number =>
  index > from && index <= to ? -pitches[from]! : index < from && index >= to ? pitches[from]! : 0;
