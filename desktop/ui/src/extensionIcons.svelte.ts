// ExtensionStore.toolbarIcon: an extension's button in one ink, as a symbol, or with a picture of the person's.
import type { Command, ExtensionLook } from "./host";
import { normalized } from "./picture";

export const extensionLooks = $state<{ all: Record<string, ExtensionLook>; send: (c: Command) => void }>({ all: {}, send: () => {} });

/** Choose Image…, fitted in a square as every picture Cra keeps. */
export function chooseIcon(id: string): Promise<void> {
  const field = Object.assign(document.createElement("input"), { type: "file", accept: "image/*" });
  return new Promise((done) => {
    field.oncancel = () => done();
    field.onchange = async () => {
      const file = field.files?.[0], picture = file && await normalized(file);
      if (picture) extensionLooks.send({ do: "extensionAct", title: "icon:image", url: id, path: picture.png });
      done();
    };
    field.click();
  });
}

/** ExtensionStore.monochrome: how much ink each pixel takes, 0 to 255. On a plate (one opaque colour over 40 % of the icon)
    what stands out from it; else dark is ink and white none. The strongest is solid, and a one-colour glyph keeps its shape. */
export function inkOf(rgba: ArrayLike<number>): Uint8ClampedArray {
  const n = rgba.length / 4, at = (i: number) => [rgba[i * 4]! / 255, rgba[i * 4 + 1]! / 255, rgba[i * 4 + 2]! / 255] as const;
  const buckets = new Map<number, [n: number, r: number, g: number, b: number]>();
  let visible = 0;
  for (let i = 0; i < n; i++) {
    const alpha = rgba[i * 4 + 3]!;
    if (alpha <= 12) continue;
    visible++;
    if (alpha <= 240) continue;
    const [r, g, b] = at(i), key = (Math.floor(r * 15.99) << 8) | (Math.floor(g * 15.99) << 4) | Math.floor(b * 15.99), o = buckets.get(key) ?? [0, 0, 0, 0];
    buckets.set(key, [o[0] + 1, o[1] + r, o[2] + g, o[3] + b]);
  }
  const top = [...buckets.values()].reduce<[number, number, number, number] | undefined>((a, b) => (a && a[0] >= b[0] ? a : b), undefined);
  const plate = top && top[0] >= visible * 0.4 ? [top[1] / top[0], top[2] / top[0], top[3] / top[0]] as const : undefined;
  const ink = new Float64Array(n);
  let most = 0;
  for (let i = 0; i < n; i++) {
    const a = rgba[i * 4 + 3]! / 255;
    if (!a) continue;
    const [r, g, b] = at(i);
    ink[i] = a * (plate ? Math.min(1, Math.hypot(r - plate[0], g - plate[1], b - plate[2]) / 0.5) : Math.max(0, 1 - (0.2126 * r + 0.7152 * g + 0.0722 * b)));
    most = Math.max(most, ink[i]!);
  }
  const out = new Uint8ClampedArray(n);
  for (let i = 0; i < n; i++) out[i] = Math.round((most < 0.08 ? rgba[i * 4 + 3]! / 255 : Math.min(1, Math.max(0, (ink[i]! / most - 0.1) / 0.5))) * 255);
  return out;
}

/** That ink as a mask, `png` in base64. */
export async function monochrome(png: string): Promise<string | undefined> {
  const image = new Image(), side = 112;
  try {
    image.src = `data:image/png;base64,${png}`;
    await image.decode();
    const canvas = Object.assign(document.createElement("canvas"), { width: side, height: side }), pen = canvas.getContext("2d")!;
    pen.drawImage(image, 0, 0, side, side);
    const pixels = pen.getImageData(0, 0, side, side), ink = inkOf(pixels.data);
    for (let i = 0; i < ink.length; i++) pixels.data.set([0, 0, 0, ink[i]!], i * 4);
    pen.putImageData(pixels, 0, 0);
    return canvas.toDataURL("image/png").split(",")[1];
  } catch { return; }
}
