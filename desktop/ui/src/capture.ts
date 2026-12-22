// The capture mode's places [ContentCapture, PortraitCapture] and its menu's rows [CaptureMenuLayout]; the figures are capture.json's,
// and test/capture-samples.json has CraCore's own answers.
import look from "./capture.json";
export interface Box { x: number; y: number; w: number; h: number }
interface At { x: number; y: number }
export const box = ([x = 0, y = 0, w = 0, h = 0]: number[]): Box => ({ x, y, w, h });
export const grown = (b: Box, by: number): Box => ({ x: b.x - by, y: b.y - by, w: b.w + 2 * by, h: b.h + 2 * by });
export const scaled = (b: Box, k: number): Box => ({ x: b.x * k, y: b.y * k, w: b.w * k, h: b.h * k });
export const isDrag = (a: At, b: At) => Math.hypot(b.x - a.x, b.y - a.y) >= look.dragThreshold;
export const captures = (b: Box) => b.w >= look.minimum && b.h >= look.minimum;
/** The rectangle dragged out, kept on a page of this size. */
export function selection(a: At, b: At, page: { w: number; h: number }): Box {
  const x = Math.max(0, Math.min(a.x, b.x)), y = Math.max(0, Math.min(a.y, b.y));
  return { x, y, w: Math.max(0, Math.min(page.w, Math.max(a.x, b.x)) - x), h: Math.max(0, Math.min(page.h, Math.max(a.y, b.y)) - y) };
}
/** The pixels of the picture under `r`. */
export function pixels(r: Box, page: { w: number; h: number }, picture: { w: number; h: number }): Box {
  const sx = picture.w / page.w, sy = picture.h / page.h;
  const x = Math.max(0, Math.floor(r.x * sx)), y = Math.max(0, Math.floor(r.y * sy));
  return { x, y, w: Math.max(0, Math.min(picture.w, Math.ceil((r.x + r.w) * sx)) - x), h: Math.max(0, Math.min(picture.h, Math.ceil((r.y + r.h) * sy)) - y) };
}
/** The menu beside the lens: right of it, else left, else over it. */
export function beside(menu: { w: number; h: number }, lens: Box, page: Box): Box {
  const { gap, margin } = look.menu;
  let x = lens.x + lens.w + gap;
  if (x + menu.w > page.x + page.w - margin) {
    const left = lens.x - gap - menu.w;
    x = left >= page.x + margin ? left : page.x + page.w - margin - menu.w;
  }
  const y = Math.min(Math.max(lens.y, page.y + margin), page.y + page.h - margin - menu.h);
  return { x: Math.max(page.x + margin, x), y: Math.max(page.y + margin, y), w: menu.w, h: menu.h };
}
/** Capture Image…: the image in the middle of the page, its menu beside it. */
export function lifted(image: { w: number; h: number }, menu: { w: number; h: number }, page: Box): { image: Box; menu: Box } {
  const { margin, liftedGap } = look.menu, ring = look.ring, room = grown(page, -(margin + ring));
  let { w, h } = image;
  if ((w > room.w || h > room.h) && w > 0 && h > 0) {
    const k = Math.min(room.w / w, room.h / h);
    [w, h] = [Math.floor(w * k), Math.floor(h * k)];
  }
  const fits = w + 2 * ring + liftedGap + menu.w <= page.w - 2 * margin, half = (v: number) => Math.round(v * 2) / 2;
  const x = fits ? page.x + page.w / 2 - (w + 2 * ring + liftedGap + menu.w - 10) / 2 + ring : page.x + page.w / 2 - w / 2;
  const at = { x: half(x), y: half(page.y + page.h / 2 - h / 2), w, h }, around = grown(at, ring);
  const next = { x: around.x + around.w + liftedGap, y: around.y, w: menu.w, h: menu.h };
  return { image: at, menu: fits && next.y + next.h <= page.y + page.h - margin ? next : beside(menu, around, page) };
}

export type Rows = { action: string; title: string }[][];
export const isEasel = (action: string) => action.startsWith("easel:");
/** What the "Send To…" field leaves: of the easels the latest, as many as the page has `room` for. */
export function sections(rows: Rows, typed: string, room = Infinity): Rows {
  const needle = typed.trim().toLowerCase(), kept = needle ? rows.map((s) => s.filter((r) => r.title.toLowerCase().includes(needle))) : rows;
  for (let most = look.menu.easels; ; most--) {
    let left = most;
    const shown = kept.map((s) => s.filter((r) => !isEasel(r.action) || left-- > 0)).filter((s) => s.length);
    if (most <= 0 || menuHeight(shown) <= room || !shown.flat().some((r) => isEasel(r.action))) return shown;
  }
}
export function menuHeight(rows: Rows): number {
  const m = look.menu;
  return m.fieldTop + m.fieldHeight + m.fieldGap + rows.flat().length * m.row + Math.max(0, rows.length - 1) * m.sectionGap + m.bottom;
}

/** Portrait: the page and the mark in the image, in pixels, `aspect` the mark's width over its height. */
export function framed(page: { w: number; h: number }, aspect?: number): { canvas: { w: number; h: number }; page: Box; mark?: Box } {
  const p = look.portrait, h = Math.round((p.page * Math.max(page.h, 1)) / Math.max(page.w, 1)), at = { x: p.margin, y: p.margin, w: p.page, h };
  const w = aspect === undefined ? 0 : Math.round(p.mark * aspect);
  return { canvas: { w: p.canvas, h: h + 2 * p.margin }, page: at, ...(w ? { mark: { x: Math.round((p.canvas - w) / 2), y: Math.round(at.y + h + (p.margin - p.mark) / 2), w, h: p.mark } } : {}) };
}
/** The page in the popover's preview. */
export function previewed(page: { w: number; h: number }): Box {
  const p = look.portrait, [x = 0, y = 0, pw = 0, ph = 0] = p.preview, k = Math.min(p.previewPage[0]! / Math.max(page.w, 1), p.previewPage[1]! / Math.max(page.h, 1));
  const w = Math.floor(Math.max(page.w, 1) * k), h = Math.floor(Math.max(page.h, 1) * k);
  return { x: x + pw / 2 - w / 2, y: y + ph / 2 - h / 2, w, h };
}
/** The slider's position under `x`, and its knob's middle for one. */
export function slid(x: number): number {
  const p = look.portrait, from = p.slider[0]! + p.knob / 2, to = p.slider[0]! + p.slider[2]! - p.knob / 2;
  return Math.min(1, Math.max(0, (x - from) / (to - from)));
}
export const knobAt = (position: number) => look.portrait.slider[0]! + look.portrait.knob / 2 + position * (look.portrait.slider[2]! - look.portrait.knob);

/** A picture of the page the engine keeps, decoded. */
export async function picture(shot: number): Promise<HTMLImageElement> {
  const image = new Image();
  image.src = `capture/${shot}.png`;
  await image.decode?.();
  return image;
}
export function cut(image: CanvasImageSource, from: Box): HTMLCanvasElement {
  const canvas = document.createElement("canvas");
  [canvas.width, canvas.height] = [from.w, from.h];
  canvas.getContext("2d")?.drawImage(image, from.x, from.y, from.w, from.h, 0, 0, from.w, from.h);
  return canvas;
}
/** A PNG, in base64. */
export const png = (canvas: HTMLCanvasElement) => canvas.toDataURL("image/png").split(",")[1] ?? "";

const camera = (x: number, y: number, w: number, h: number) => {
  const top = y + h * 0.22, body = h * 0.78, r = body / 4;
  return `<g stroke="#fff" stroke-width="2" fill="#fff"><rect x="${x}" y="${top}" width="${w}" height="${body}" rx="3"/><rect x="${x + w * 0.3}" y="${y}" width="${w * 0.4}" height="${h * 0.22 + 2}" rx="1.5"/></g>`
    + `<g fill="#21292f"><rect x="${x}" y="${top}" width="${w}" height="${body}" rx="3"/><rect x="${x + w * 0.3}" y="${y}" width="${w * 0.4}" height="${h * 0.22 + 2}" rx="1.5"/></g>`
    + `<g stroke="#fff" fill="none"><rect x="${x + w / 2 - r}" y="${top + body / 2 - r}" width="${2 * r}" height="${2 * r}" rx="${r}" stroke-width="1.4"/><path d="M${x + w - 3.5} ${top + 3.5}h.01" stroke-width="2" stroke-linecap="round"/></g>`;
};
const cursor = (w: number, h: number, x: number, y: number, art: string, or: string) => `url("data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}">${art}</svg>`)}") ${x} ${y}, ${or}`;
/** Arc's two pointers [CaptureCursors]: over what a click takes, and elsewhere. */
export const cursors = {
  camera: cursor(24, 19, 12, 10, camera(1, 1, 22, 17), "pointer"),
  cross: cursor(34, 32, 9, 23, `<path d="M1 23h16M9 15v16" stroke="#fff" stroke-opacity=".8" stroke-width="3.5"/><path d="M1 23h16M9 15v16" stroke="#2b2b2b" stroke-width="1.5"/>${camera(12, 2, 21, 16)}`, "crosshair"),
};
