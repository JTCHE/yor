// The pointer over a menu with a submenu open, as macOS follows it: not in Cra's code, NSMenu does it.
export type Point = { x: number; y: number };
export type Box = { left: number; right: number; top: number; bottom: number };

/** How long the pointer may stop on its way before the row under it takes over. */
export const aimMs = 250;
/** Whether the pointer, now at `now`, is on its way from `was` to the open submenu: inside the triangle from where it was to the ends of the submenu's near side. */
export function aims(was: Point, now: Point, submenu: Box, slack = 12): boolean {
  const near = was.x <= submenu.left ? submenu.left : was.x >= submenu.right ? submenu.right : undefined;
  if (near === undefined) return false;
  const way = near - was.x, part = way ? (now.x - was.x) / way : 0;
  if (part <= 0) return false;
  return now.y >= was.y + (submenu.top - slack - was.y) * part && now.y <= was.y + (submenu.bottom + slack - was.y) * part;
}

const plain = (s: string) => s.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
/** The row typed letters choose: the next one that starts with them, and the same letter again goes on to the one after. */
export function typedRow(names: string[], typed: string, at: number): number {
  const letters = plain(typed), one = [...letters].every((c) => c === letters[0]) ? letters[0]! : letters;
  const from = one.length === 1 ? at + 1 : Math.max(0, at);
  for (let i = 0; i < names.length; i++) { const n = (from + i) % names.length; if (plain(names[n]!).startsWith(one)) return n; }
  return -1;
}
