// The open favorite in its site's colours: CraCore's FavoriteSelectionTint, FavoriteRim and FavoriteFill, on an icon's pixels.
type RGB = [number, number, number];

const hex = (c: number[]) => "#" + c.map((v) => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0")).join("").toUpperCase();
const parts = (h: string): RGB => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255) as RGB;

/** Clockwise stops from the top of premultiplied RGBA pixels; white and what is see-through don't count. */
export function sample(rgba: ArrayLike<number>, side: number): string[] {
  const pixels: { x: number; y: number; weight: number; colour: string }[] = [];
  for (let y = 0; y < side; y++) for (let x = 0; x < side; x++) {
    const i = (y * side + x) * 4, a = rgba[i + 3]!;
    if (a < 128) continue;
    const c = [0, 1, 2].map((k) => Math.min(1, rgba[i + k]! / a)), hi = Math.max(...c), full = hi === 0 ? 0 : (hi - Math.min(...c)) / hi;
    if (full > 0.18 && hi > 0.15) pixels.push({ x: (x + 0.5) / side, y: (y + 0.5) / side, weight: (a / 255) * full * hi, colour: hex(c) });
  }
  if (!pixels.length) return [];
  const stops = Array.from({ length: 16 }, (_, n) => {
    const angle = (n * Math.PI) / 8 - Math.PI / 2, x = 0.5 + 0.7 * Math.cos(angle), y = 0.5 + 0.7 * Math.sin(angle);
    let best = pixels[0]!, top = -1;
    for (const p of pixels) { const far = (p.x - x) ** 2 + (p.y - y) ** 2 + 0.02, score = p.weight / (far * far); if (score > top) { top = score; best = p; } }
    return best.colour;
  });
  return [...stops, stops[0]!];
}

/** The most common hue's colour, of twelve; none when colour covers under a tenth of the icon. */
export function mainColour(rgba: ArrayLike<number>): string | undefined {
  const slices = Array.from({ length: 12 }, () => [0, 0, 0, 0] as [number, number, number, number]);
  let opaque = 0;
  for (let i = 0; i < rgba.length; i += 4) {
    const a = rgba[i + 3]!;
    if (a < 128) continue;
    opaque++;
    const [r, g, b] = [0, 1, 2].map((k) => Math.min(1, rgba[i + k]! / a)) as RGB, hi = Math.max(r, g, b), lo = Math.min(r, g, b);
    if (hi <= 0.15 || (hi - lo) / hi <= 0.25) continue;
    const hue = ((hi === r ? (g - b) / (hi - lo) : hi === g ? 2 + (b - r) / (hi - lo) : 4 + (r - g) / (hi - lo)) * 60 + 360) % 360;
    const s = slices[Math.min(11, Math.floor(hue / 30))]!, w = a / 255;
    s[0] += w; s[1] += r * w; s[2] += g * w; s[3] += b * w;
  }
  const top = slices.reduce((a, b) => (b[0] > a[0] ? b : a));
  return opaque && top[0] >= opaque * 0.1 ? hex([top[1] / top[0], top[2] / top[0], top[3] / top[0]]) : undefined;
}

export function hsb(h: string): [number, number, number] {
  const [r, g, b] = parts(h), hi = Math.max(r, g, b), d = hi - Math.min(r, g, b);
  const hue = d ? (hi === r ? ((g - b) / d) % 6 : hi === g ? (b - r) / d + 2 : (r - g) / d + 4) * 60 : 0;
  return [(hue + 360) % 360, hi ? d / hi : 0, hi];
}
export function fromHSB(hue: number, s: number, v: number): string {
  const h = hue / 60, c = v * s, x = c * (1 - Math.abs((h % 2) - 1)), m = v - c;
  const rgb = [[c, x, 0], [x, c, 0], [0, c, x], [0, x, c], [x, 0, c], [c, 0, x]][Math.floor(h) % 6]!;
  return hex(rgb.map((k) => k + m));
}
/** [FavoriteSelectionTint.colors] the logo's rim, clockwise from the top. */
export function outline(stops: string[], dark: boolean): string[] {
  const tints = stops.map(hsb).filter(([, s, v]) => s >= 0.12 && v >= 0.15);
  if (!tints.length) { const ink = dark ? "#F2F2F2" : "#1C1C1C"; return [ink, ink]; }
  const colours = tints.map(([h, s, v]) => fromHSB(h, Math.max(0.45, s), dark ? Math.max(0.82, v) : Math.min(0.76, Math.max(0.58, v))));
  return colours.length > 1 && colours[0] === colours.at(-1) ? colours : [...colours, colours[0]!];
}
/** [FavoriteRim.arc] */
export const rim = (main: string | undefined, dark: boolean): { colour: string; alpha: number } => (main ? { colour: main, alpha: 0.5 } : { colour: dark ? "#FFFFFF" : "#000000", alpha: dark ? 0.14 : 0.17 });
/** [FavoriteFill.arc] */
export function fill(main: string | undefined, dark: boolean): { colour: string; alpha: number } {
  if (!dark) return { colour: "#FFFFFF", alpha: 0.38 };
  return main ? { colour: hex(parts(main).map((v) => 1 - 0.18 * (1 - v))), alpha: 0.56 } : { colour: "#FFFFFF", alpha: 0.51 };
}

const css = ({ colour, alpha }: { colour: string; alpha: number }) => `rgb(${parts(colour).map((v) => Math.round(v * 255)).join(" ")} / ${alpha})`;
/** The open tile's variables; `logo`: all of its logo's colours round it [SpaceColumnView: rim.opacity]. */
export function tileStyle(tint: { main?: string; stops: string[] } | undefined, dark: boolean, logo = false): string {
  const line = logo ? { background: `conic-gradient(${outline(tint?.stops ?? [], dark).join(", ")})`, alpha: 0.72 } : (({ colour, alpha }) => ({ background: colour, alpha }))(rim(tint?.main, dark));
  return Object.entries({ openFill: css(fill(tint?.main, dark)), rim: line.background, rimAlpha: line.alpha }).map(([k, v]) => `--${k}: ${v}`).join("; ");
}

/** [FavoriteTileView.tileIsDark] */
export const isDark = (h: string) => { const [r, g, b] = parts(h); return 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.5; };
