/** FaviconCache.glyphIsDark: a mostly see-through icon whose visible pixels are nearly all one black or one white, which its ground could swallow. */
export type Tone = "dark" | "light" | undefined;
export function toneOf(rgba: ArrayLike<number>): Tone {
  let opaque = 0, dark = 0, light = 0;
  for (let i = 0; i < rgba.length; i += 4) {
    if (rgba[i + 3]! <= 128) continue;
    opaque++;
    const r = rgba[i]! / 255, g = rgba[i + 1]! / 255, b = rgba[i + 2]! / 255;
    if (Math.max(r, g, b) - Math.min(r, g, b) >= 0.15) continue;
    const l = 0.2126 * r + 0.7152 * g + 0.0722 * b;
    if (l < 0.3) dark++; else if (l > 0.75) light++;
  }
  if (opaque <= 20 || opaque >= (rgba.length / 4) * 0.85) return undefined;
  return dark / opaque > 0.92 ? "dark" : light / opaque > 0.92 ? "light" : undefined;
}

const known = new Map<string, Tone>();
/** Of a picture that has loaded; each address is measured once. */
export function toneIn(image: HTMLImageElement): Tone {
  const at = image.src;
  if (known.has(at)) return known.get(at);
  let tone: Tone;
  try {
    const side = 32, pen = Object.assign(document.createElement("canvas"), { width: side, height: side }).getContext("2d", { willReadFrequently: true })!;
    pen.drawImage(image, 0, 0, side, side);
    tone = toneOf(pen.getImageData(0, 0, side, side).data);
  } catch { tone = undefined; }
  if (known.size > 500) known.clear();
  known.set(at, tone);
  return tone;
}
