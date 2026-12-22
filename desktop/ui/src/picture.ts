// SpaceIconImage.normalized: a picture fitted in a 96 px square, which a space keeps as a PNG; and SpaceIconTint.
import type { Glyph } from "../icons";

const SIDE = 96;

export async function normalized(file: Blob): Promise<{ png: string; rgba: Uint8ClampedArray } | undefined> {
  const image = new Image();
  try {
    // chrome://cra takes no blob: pictures.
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
export async function iconSizes(url: string, sides: number[], shown: number): Promise<string[] | undefined> {
  const image = new Image();
  try {
    image.src = url;
    await image.decode();
    const w = image.naturalWidth || 256, h = image.naturalHeight || 256;
    return sides.map((side) => {
      const canvas = Object.assign(document.createElement("canvas"), { width: side, height: side }), pen = canvas.getContext("2d")!, scale = side / (Math.max(w, h) * shown);
      pen.imageSmoothingQuality = "high";
      pen.drawImage(image, (side - w * scale) / 2, (side - h * scale) / 2, w * scale, h * scale);
      return canvas.toDataURL("image/png").split(",")[1]!;
    });
  } catch { return; }
}
