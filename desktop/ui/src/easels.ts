// An easel's canvas [Easel, EaselCanvasView, EaselCards]: what the interface works out by itself as it scrolls, zooms and
// lays out text. The numbers are CraCore's (easels.json, DesktopEasels); the test compares these with its answers.
import look from "./easels.json";
import type { EaselItem, EaselMenuRow, Place } from "./host";
import type { MenuItem } from "./menus";

export { look };

export const home = (width: number): Place => ({ x: 0, y: 0, width: Math.max(width, 300), height: look.canvasHeight });
export const magnification = (level: number) => Math.min(look.zoomMost, Math.max(look.zoomLeast, 1.2 ** level));
export const zoomLevel = (m: number) => Math.log(Math.max(m, 0.0001)) / Math.log(1.2);
const union = (a: Place, b: Place): Place => {
  const x = Math.min(a.x, b.x), y = Math.min(a.y, b.y);
  return { x, y, width: Math.max(a.x + a.width, b.x + b.width) - x, height: Math.max(a.y + a.height, b.y + b.height) - y };
};
/** [Easel.extent] The part of the canvas there is now. */
export function extent(sheet: Place, items: Place[], visible: Place, keeping?: Place): Place {
  const near = items.filter((f) => [f.x, f.y, f.width, f.height].every(Number.isFinite) && Math.abs(f.x) + f.width <= look.reach && Math.abs(f.y) + f.height <= look.reach);
  const box = near.reduce(union, sheet), beside = Math.max(0, visible.width - sheet.width) / 2;
  const left = Math.min(box.x, sheet.x - beside);
  let right = Math.max(box.x + box.width + sheet.width / 2, sheet.x + sheet.width + beside);
  if (visible.width <= sheet.width) right = Math.max(right, visible.x + 2 * visible.width);
  const bottom = Math.max(box.y + box.height, visible.y + visible.height) + visible.height;
  let out: Place = { x: left, y: box.y, width: right - left, height: bottom - box.y };
  if (keeping) out = union(out, keeping);
  const x = Math.floor(out.x), y = Math.floor(out.y);
  return { x, y, width: Math.ceil(out.x + out.width) - x, height: Math.ceil(out.y + out.height) - y };
}
/** [Easel.pinched] Where the view's left edge goes on a step of a pinch. */
export function pinched(to: Place, from: Place, sheet: Place, pointer: number): number {
  if (to.width < from.width && !(pointer >= sheet.x && pointer <= sheet.x + sheet.width)) return to.x;
  const off = (v: Place) => v.x + v.width / 2 - (sheet.x + sheet.width / 2), slack = (v: Place) => Math.max(0, (sheet.width - v.width) / 2);
  const left = Math.max(0, -off(from) - slack(from)), right = Math.max(0, off(from) - slack(from));
  return to.x + Math.min(Math.max(off(to), -slack(to) - left), slack(to) + right) - off(to);
}

/** [Easel.ColorPicker.placement] The colours of what is picked: over it, else under it, else in the canvas with no arrow, off the capture's own tools. */
export function pickerPlace(target: Place, bounds?: Place, fills = false, blocked?: Place): { frame: Place; side: string; arrow: number } {
  const width = look.pickerWidth + (fills ? look.fillWidth : 0), height = look.pickerHeight + look.pickerArrow, middle = target.x + target.width / 2, edge = look.pickerEdge;
  const over: Place = { x: middle - width / 2, y: target.y - look.pickerGap - height, width, height };
  if (!bounds?.width || !bounds.height) return { frame: over, side: "above", arrow: width / 2 };
  const within = (v: number, low: number, high: number) => Math.min(Math.max(v, low), high), right = bounds.x + bounds.width, foot = bounds.y + bounds.height;
  const meets = (f: Place) => !!blocked?.width && !!blocked.height && f.x < blocked.x + blocked.width && f.x + f.width > blocked.x && f.y < blocked.y + blocked.height && f.y + f.height > blocked.y;
  const inX = Math.min(edge, Math.max(0, (bounds.width - width) / 2)), inY = Math.min(edge, Math.max(0, (bounds.height - height) / 2));
  const x = right - inX - width >= bounds.x + inX ? within(over.x, bounds.x + inX, right - inX - width) : bounds.x + (bounds.width - width) / 2;
  const arrow = within(middle - x, look.pickerMargin, width - look.pickerMargin);
  for (const [side, y] of [["above", over.y], ["below", target.y + target.height + look.pickerGap]] as const) {
    const frame = { x, y, width, height };
    if (y >= bounds.y + inY && y + height <= foot - inY && !meets(frame)) return { frame, side, arrow };
  }
  const tall = look.pickerHeight, inset = Math.min(edge, Math.max(0, (bounds.height - tall) / 2)), top = bounds.y + inset, last = foot - inset - tall;
  const frame = { x, y: last >= top ? within(target.y - look.pickerGap - tall, top, last) : bounds.y + (bounds.height - tall) / 2, width, height: tall };
  if (blocked && meets(frame)) {
    const above = Math.min(blocked.y - edge - tall, last), beside = blocked.x + blocked.width + edge;
    if (above >= top) frame.y = above;
    else if (top + tall <= blocked.y) frame.y = top;
    else if (beside + width <= right - inX) frame.x = beside;
  }
  return { frame, side: "inside", arrow: width / 2 };
}

export type Point = { x: number; y: number };
export const inside = (r: Place, p: Point) => p.x >= r.x && p.y >= r.y && p.x < r.x + r.width && p.y < r.y + r.height;
export const hit = (items: EaselItem[], p: Point) => items.findLast((i) => inside(i.frame, p));
/** [Easel.textWidth, Easel.textBoxWidth] */
export const textWidth = (item: EaselItem, longest: number) => (item.fixed ? item.frame.width : Math.min(look.textMax, Math.max(look.textMin, Math.ceil(longest + look.textPadding))));
/** [Easel.visibleText] Without the empty lines at its end. */
export const visibleText = (text: string) => text.replace(/(\n[ \t]*)+$/, "");
/** What is measured for a text: a last empty line counts, as the caret is there. */
export const laidOut = (text: string) => (!text || text.endsWith("\n") ? text + " " : text);

/** The pointer over the canvas [EaselSheetView.cursorAreas]: the last that has it wins. */
export function cursor(p: Point, items: EaselItem[], tool: string, picked: string[], resizes: boolean): string {
  if (tool !== "pointer") return tool === "text" ? "text" : "crosshair";
  const item = resizes ? items.find((i) => i.id === picked[0]) : undefined, g = look.grab;
  if (item) {
    const f = item.frame, near = (v: number, at: number) => v >= at - g && v < at + g;
    const l = near(p.x, f.x), r = near(p.x, f.x + f.width), t = near(p.y, f.y), b = near(p.y, f.y + f.height);
    if ((r && b) || (l && t && !(r && t))) return "nwse-resize";
    if ((l && b) || (r && t)) return "nesw-resize";
    if (item.kind === "rectangle" || item.kind === "ellipse" || item.kind === "text") {
      if ((t || b) && p.x >= f.x && p.x < f.x + f.width) return "ns-resize";
      if ((l || r) && p.y >= f.y && p.y < f.y + f.height) return "ew-resize";
    }
  }
  return hit(items, p) ? "grab" : "default";
}

/** An address a drop or a paste may make a card of; the shell has the last word [Easel.webAddress]. */
export const webAddress = (text: string) => { const t = text.trim(); return /^https?:\/\/[^\s]+$/i.test(t) ? t : undefined; };

/** The type of what is copied from an easel: the shell has the items, by the token. */
export const clipType = "application/x-cra-easel";

export function menuOf(groups: EaselMenuRow[][], choose: (action: string) => void): MenuItem[] {
  const row = (r: EaselMenuRow): MenuItem => (r.under ? { title: r.title, under: r.under.map(row) } : { title: r.title, on: r.on, off: r.off, pick: () => choose(r.action) });
  return groups.flatMap((g, i) => [...(i ? ["line" as const] : []), ...g.map(row)]);
}

const base64 = (bytes: Uint8Array) => { let s = ""; for (let i = 0; i < bytes.length; i += 32768) s += String.fromCharCode(...bytes.subarray(i, i + 32768)); return btoa(s); };
/** A picture's bytes in base64, as PNG when its type isn't one an easel keeps. */
export async function pictureText(file: Blob): Promise<string | undefined> {
  if (/^image\/(png|jpeg|gif|webp|bmp)$/.test(file.type)) return base64(new Uint8Array(await file.arrayBuffer()));
  try {
    const bitmap = await createImageBitmap(file), canvas = document.createElement("canvas");
    [canvas.width, canvas.height] = [bitmap.width, bitmap.height];
    canvas.getContext("2d")!.drawImage(bitmap, 0, 0);
    return canvas.toDataURL("image/png").split(",")[1];
  } catch { return undefined; }
}

/** A picture drawn with its longest side `side` at most [EaselShare.picture]: a JPEG, or a PNG where it lets see through. */
export function shrunk(image: HTMLImageElement, side: number, icon: boolean): string | undefined {
  const { naturalWidth: w, naturalHeight: h } = image, k = Math.min(1, side / Math.max(w, h, 1)), canvas = document.createElement("canvas");
  [canvas.width, canvas.height] = [Math.max(1, Math.round(w * k)), Math.max(1, Math.round(h * k))];
  const pen = canvas.getContext("2d");
  if (!pen || !w || !h) return undefined;
  pen.drawImage(image, 0, 0, canvas.width, canvas.height);
  const data = pen.getImageData(0, 0, canvas.width, canvas.height).data;
  let clear = icon;
  for (let i = 3; i < data.length && !clear; i += 4) clear = data[i]! < 255;
  return (clear ? canvas.toDataURL("image/png") : canvas.toDataURL("image/jpeg", 0.72)).split(",")[1];
}

/** A file beside the easel's own, as the engine serves the folders of Media and the easels'. */
export const picture = (folder: string, file: string) => `cra-media:file?t=0&path=${encodeURIComponent(`${folder}/${file}`)}`;
/** The same drawn small, of the interface's own origin: a canvas can read it back. */
export const small = (path: string, side: number) => `./media/thumb.png?size=${side}&t=0&path=${encodeURIComponent(path)}`;
