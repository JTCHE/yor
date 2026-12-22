import { mainColour, sample } from "./tints";

/** The colours of the icons asked for so far, by address [FaviconCache.mainColor, selectionColors]. */
const known = $state<Record<string, { main?: string; stops: string[] }>>({});
const asked = new Set<string>();

function pixels(image: CanvasImageSource, side: number): Uint8ClampedArray | undefined {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = side;
  const ink = canvas.getContext("2d", { willReadFrequently: true });
  if (!ink) return undefined;
  ink.drawImage(image, 0, 0, side, side);
  const { data } = ink.getImageData(0, 0, side, side);
  // CraCore reads them multiplied by their alpha.
  for (let i = 0; i < data.length; i += 4) for (let k = 0; k < 3; k++) data[i + k] = Math.round((data[i + k]! * data[i + 3]!) / 255);
  return data;
}

/** None until the icon is read. */
export function tintOf(source: string | undefined) {
  if (!source) return undefined;
  if (!asked.has(source)) {
    asked.add(source);
    const image = new Image();
    image.onload = () => {
      const whole = pixels(image, 32), small = pixels(image, 16);
      if (whole && small) known[source] = { main: mainColour(whole), stops: sample(small, 16) };
    };
    image.src = source;
  }
  return known[source];
}
