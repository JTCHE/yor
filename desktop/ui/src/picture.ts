// SpaceIconImage.normalized: a picture fitted in a 96 px square, which a space keeps as a PNG; and SpaceIconTint.
import { SvelteMap } from "svelte/reactivity";
import type { Glyph } from "../icons";

const SIDE = 96;

export async function normalized(file: Blob): Promise<{ png: string; rgba: Uint8ClampedArray } | undefined> {
  const image = new Image();
  try {
    // chrome://yor takes no blob: pictures.
    image.src = await new Promise<string>((done, fail) => { const r = new FileReader(); r.onload = () => done(r.result as string); r.onerror = fail; r.readAsDataURL(file); });
    await image.decode();
    // An SVG with no size of its own is a square.
    const w = image.naturalWidth || SIDE, h = image.naturalHeight || SIDE, scale = Math.min(SIDE / w, SIDE / h);
    const [width, height] = [Math.round(w * scale), Math.round(h * scale)];
    if (width < 1 || height < 1) return;
    const canvas = Object.assign(document.createElement("canvas"), { width: SIDE, height: SIDE }), pen = canvas.getContext("2d")!;
    pen.imageSmoothingQuality = "high";
    pen.drawImage(image, (SIDE - width) / 2, (SIDE - height) / 2, width, height);
    return { png: canvas.toDataURL("image/png").split(",")[1]!, rgba: pen.getImageData(0, 0, SIDE, SIDE).data };
  } catch { return; }
}

/** Whether a picture has one colour alone, its soft edges aside, and so starts in the theme's ink. A canvas gives plain channels. */
export function colours(rgba: ArrayLike<number>): boolean {
  let first: number[] | undefined;
  for (let i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3]! < 26) continue;
    const c = [rgba[i]!, rgba[i + 1]!, rgba[i + 2]!];
    if (first?.some((v, k) => Math.abs(v - c[k]!) > 24)) return false;
    first ??= c;
  }
  return !!first;
}

/** [SpaceIconTint.twoShades] How strong the ink is at each pixel, of 255: whole where the picture stands out most from the theme, faint at
 *  the other end of its own range. A canvas gives plain channels. */
export function strengths(rgba: ArrayLike<number>, dark: boolean): Uint8ClampedArray {
  const out = new Uint8ClampedArray(rgba.length >> 2), light = (i: number) => (0.2126 * rgba[i]! + 0.7152 * rgba[i + 1]! + 0.0722 * rgba[i + 2]!) / 255;
  let low = Infinity, high = -Infinity;
  for (let i = 0; i + 3 < rgba.length; i += 4) if (rgba[i + 3]! >= 26) { const l = light(i); low = Math.min(low, l); high = Math.max(high, l); }
  if (low > high) return out;
  for (let i = 0; i + 3 < rgba.length; i += 4) {
    const tone = high > low ? Math.min(1, Math.max(0, (light(i) - low) / (high - low))) : 1;
    out[i >> 2] = Math.round(rgba[i + 3]! * (0.34 + 0.66 * (dark ? tone : 1 - tone)));
  }
  return out;
}

/** What each stored picture is, once read: of one colour, or its two shades as masks for a light and a dark theme. */
export const tints = new SvelteMap<string, { one: boolean; light: string; dark: string }>();
const reading = new Set<string>();
export async function reads(png: string): Promise<void> {
  if (tints.has(png) || reading.has(png)) return;
  reading.add(png);
  try {
    const image = new Image();
    image.src = `data:image/png;base64,${png}`;
    await image.decode();
    const canvas = Object.assign(document.createElement("canvas"), { width: SIDE, height: SIDE }), pen = canvas.getContext("2d")!;
    pen.drawImage(image, 0, 0, SIDE, SIDE);
    const { data } = pen.getImageData(0, 0, SIDE, SIDE), one = colours(data);
    const mask = (dark: boolean) => {
      const drawn = pen.createImageData(SIDE, SIDE);
      strengths(data, dark).forEach((a, i) => { drawn.data[4 * i + 3] = a; });
      pen.putImageData(drawn, 0, 0);
      return `url("${canvas.toDataURL("image/png")}")`;
    };
    tints.set(png, one ? { one, light: "", dark: "" } : { one, light: mask(false), dark: mask(true) });
  } catch { /* Not a picture: it is drawn as it comes. */ } finally { reading.delete(png); }
}

/** Covers drawn 2 × 2, by their address: the colours the open player takes [NowPlayingArtwork]. As many as the shell keeps covers. */
export const palettes = new SvelteMap<string, string>();
export async function mixes(src: string): Promise<void> {
  if (palettes.has(src)) return;
  try {
    const image = new Image();
    image.src = src;
    await image.decode();
    const canvas = Object.assign(document.createElement("canvas"), { width: 2, height: 2 }), pen = canvas.getContext("2d")!;
    pen.imageSmoothingQuality = "high";
    pen.drawImage(image, 0, 0, 2, 2);
    palettes.set(src, canvas.toDataURL("image/png"));
    if (palettes.size > 24) palettes.delete(palettes.keys().next().value!);
  } catch { /* No picture: no colours. */ }
}

/** FaviconCache.importCustomIcon: an emoji at 100 of 128, or a symbol in black, as a tab's picture. */
export async function drawn(what: { emoji?: string; glyph?: Glyph }): Promise<string> {
  const canvas = Object.assign(document.createElement("canvas"), { width: SIDE, height: SIDE }), pen = canvas.getContext("2d")!;
  if (what.emoji) {
    Object.assign(pen, { font: `${SIDE * 100 / 128}px ${getComputedStyle(document.body).fontFamily}`, textAlign: "center", textBaseline: "alphabetic" });
    const box = pen.measureText(what.emoji);
    pen.fillText(what.emoji, SIDE / 2, (SIDE + box.actualBoundingBoxAscent - box.actualBoundingBoxDescent) / 2);
  } else if (what.glyph) {
    const image = new Image(), [box, body] = what.glyph;
    image.src = `data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${SIDE}" height="${SIDE}" viewBox="${box}" color="#000">${body}</svg>`)}`;
    await image.decode();
    pen.drawImage(image, 0, 0, SIDE, SIDE);
  }
  return canvas.toDataURL("image/png").split(",")[1]!;
}

/** A picture as Cra's icon, at each of `sides`: whole and in the middle of a square, or its middle alone (`shown` of its side). */
export async function iconSizes(url: string, sides: number[]): Promise<string[] | undefined> {
  const image = new Image();
  try {
    image.src = url;
    await image.decode();
    const w = image.naturalWidth || 256, h = image.naturalHeight || 256;
    return sides.map((side) => {
      const canvas = Object.assign(document.createElement("canvas"), { width: side, height: side }), pen = canvas.getContext("2d")!, scale = side / Math.max(w, h);
      pen.imageSmoothingQuality = "high";
      pen.drawImage(image, (side - w * scale) / 2, (side - h * scale) / 2, w * scale, h * scale);
      return canvas.toDataURL("image/png").split(",")[1]!;
    });
  } catch { return; }
}
