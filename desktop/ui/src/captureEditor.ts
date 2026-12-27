// Edit's card [CaptureEditorLayout, CaptureEditorMotion], a text's band on a capture [Easel.CaptureText], and the drawing put into
// the capture [CaptureEditorView.flattened]. The figures are capture.json's; test/capture-samples.json has CraCore's own answers.
import type { Box } from "./capture";
import look from "./capture.json";
import { look as easel, small } from "./easels";
import type { EaselItem } from "./host";
import { springAt } from "./motion";

const e = look.editor;

/** The capture at a point per pixel, in the middle of the page: smaller when it is too big, never smaller than its tools need. */
export function card(picture: { w: number; h: number }, page: { w: number; h: number }): Box {
  if (picture.w <= 0 || picture.h <= 0) return { x: 0, y: 0, w: 0, h: 0 };
  const fit = Math.min(1, Math.max(1, page.w - 2 * e.margin) / picture.w, Math.max(1, page.h - 2 * e.margin) / picture.h);
  const w = Math.max(e.bar + 2 * e.inset, Math.round(picture.w * fit)), h = Math.max(e.barHeight + 2 * e.inset, Math.round(picture.h * fit));
  return { x: (page.w - w) / 2, y: (page.h - h) / 2, w, h };
}
export const along = (seconds: number) => springAt([e.stiffness, e.friction, 0], seconds);
/** The spring as CSS takes it, to where it has settled. */
export const glideMs = 500;
export const glide = `linear(${Array.from({ length: 31 }, (_, i) => (i === 30 ? 1 : along((i / 30) * (glideMs / 1000)))).map((v) => +v.toFixed(4)).join(", ")})`;
/** What puts the card over the capture, from its top left. */
export const over = (at: Box, capture: Box) => `translate(${capture.x - at.x}px, ${capture.y - at.y}px) scale(${capture.w / Math.max(1, at.w)}, ${capture.h / Math.max(1, at.h)})`;

export interface Line { x: number; y: number; w: number; h: number; text?: string }
type Corner = [x: number, y: number, radius: number];
/** The corners of each outline of the band behind the lines; one with no words parts the others. */
export function outlines(lines: Line[]): Corner[][] {
  const found: Corner[][] = [];
  let rows: { x: number; y: number; r: number; b: number }[] = [];
  const close = () => { if (rows.length) found.push(outline(rows)); rows = []; };
  for (const l of lines) {
    if (!(l.w > 0)) { close(); continue; }
    const row = { x: l.x - e.padding, y: l.y, r: l.x + l.w + e.padding, b: l.y + l.h }, above = rows.at(-1);
    if (above) {
      row.y = above.b;
      if (Math.abs(row.x - above.x) < 1 && Math.abs(row.r - above.r) < 1) [row.x, row.r] = [above.x, above.r];
    }
    rows.push(row);
  }
  close();
  return found;
}
function outline(rows: { x: number; y: number; r: number; b: number }[]): Corner[] {
  const first = rows[0]!, last = rows.at(-1)!, at: [number, number][] = [[first.x, first.y], [first.r, first.y]];
  rows.slice(1).forEach((next, i) => { const row = rows[i]!; if (row.r !== next.r) at.push([row.r, row.b], [next.r, row.b]); });
  at.push([last.r, last.b], [last.x, last.b]);
  for (let i = rows.length - 1; i > 0; i--) { const row = rows[i]!, above = rows[i - 1]!; if (row.x !== above.x) at.push([row.x, above.b], [above.x, above.b]); }
  const n = at.length, half = (a: [number, number], b: [number, number]) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1])) / 2;
  return at.map((c, i) => [c[0], c[1], Math.min(e.corner, half(at[(i + n - 1) % n]!, c), half(c, at[(i + 1) % n]!))]);
}
/** The band as SVG's and a canvas's path. */
export function band(lines: Line[]): string {
  return outlines(lines).map((c) => c.map(([x, y, r], i) => {
    const before = c[(i + c.length - 1) % c.length]!, after = c[(i + 1) % c.length]!, toward = (o: Corner) => [x + Math.sign(o[0] - x) * r, y + Math.sign(o[1] - y) * r].join(" ");
    return `${i ? "L" : "M"}${toward(before)}Q${x} ${y} ${toward(after)}`;
  }).join("") + "Z").join("");
}

/** The lines of a text as it is laid out in `node`, from its top left, without the spaces at their ends. */
export function linesOf(node: HTMLElement): Line[] {
  const text = node.firstChild;
  if (!(text instanceof Text)) return [];
  const from = node.getBoundingClientRect(), k = from.width / Math.max(1, node.offsetWidth) || 1, range = document.createRange(), lines: Line[] = [];
  let line: { text: string; x: number; r: number; y: number; b: number; top: number } | undefined;
  const end = () => { if (line) lines.push({ x: line.x, y: line.y, w: Math.max(0, line.r - line.x), h: line.b - line.y, text: line.text.trimEnd() }); line = undefined; };
  let at = 0;
  for (const letter of text.data) {
    range.setStart(text, at);
    range.setEnd(text, at += letter.length);
    if (letter === "\n") { if (line) end(); else lines.push({ x: 0, y: 0, w: 0, h: 0, text: "" }); continue; }
    const r = range.getClientRects()[0];
    if (!r) continue;
    const x = (r.left - from.left) / k, y = (r.top - from.top) / k, right = (r.right - from.left) / k, b = (r.bottom - from.top) / k, words = letter.trim() !== "";
    // A letter from another font is no line of its own.
    if (line && y >= line.top + (line.b - line.top) / 2) end();
    line ??= { text: "", x, r: x, y, b, top: y };
    line.text += letter;
    if (words) [line.x, line.r, line.y, line.b] = [Math.min(line.x, x), Math.max(line.r, right), Math.min(line.y, y), Math.max(line.b, b)];
  }
  end();
  return lines;
}

async function loaded(source: string): Promise<HTMLImageElement | undefined> {
  const image = new Image();
  image.src = source;
  try { await image.decode?.(); return image; } catch { return undefined; }
}
/** The largest side a picture on the capture is read at. */
const side = 4096;

/** The capture with what is on the card drawn over it, at the capture's own pixels. `folder`: the pictures'; `root`: has the texts laid out. */
export async function flattened(capture: HTMLCanvasElement, items: EaselItem[], size: { w: number; h: number }, folder: string, root: HTMLElement): Promise<HTMLCanvasElement | undefined> {
  const out = document.createElement("canvas");
  [out.width, out.height] = [capture.width, capture.height];
  const pen = out.getContext("2d");
  if (!pen) return undefined;
  pen.drawImage(capture, 0, 0);
  pen.scale(out.width / Math.max(1, size.w), out.height / Math.max(1, size.h));
  pen.lineJoin = "round";
  for (const item of items) {
    const f = item.frame, p = item.points ?? [];
    pen.lineWidth = easel.stroke;
    pen.lineCap = item.kind === "arrow" || item.kind === "freehand" ? "round" : "butt";
    pen.strokeStyle = pen.fillStyle = item.colour;
    const shape = (path: Path2D) => { if (item.outlined) return pen.stroke(path); pen.globalAlpha = easel.fillOpacity; pen.fill(path); pen.globalAlpha = 1; pen.stroke(path); };
    const picture = async (file: string, x: number, y: number, w: number, h: number, fills?: boolean) => {
      const image = await loaded(small(`${folder}/${file}`, side));
      if (!image) return;
      const iw = image.naturalWidth, ih = image.naturalHeight, k = fills ? Math.max(w / iw, h / ih) : 0;
      if (fills) pen.drawImage(image, (iw - w / k) / 2, (ih - h / k) / 2, w / k, h / k, x, y, w, h); else pen.drawImage(image, x, y, w, h);
    };
    const path = new Path2D();
    switch (item.kind) {
      case "rectangle": path.rect(f.x, f.y, f.width, f.height); shape(path); break;
      case "ellipse": path.ellipse(f.x + f.width / 2, f.y + f.height / 2, f.width / 2, f.height / 2, 0, 0, 2 * Math.PI); shape(path); break;
      case "arrow": case "freehand":
        if (item.kind === "arrow") for (const [a, b, c] of [[0, 2], [4, 2, 6]] as number[][]) { path.moveTo(p[a!]!, p[a! + 1]!); path.lineTo(p[b!]!, p[b! + 1]!); if (c) path.lineTo(p[c]!, p[c + 1]!); }
        else for (let i = 0; i < p.length; i += 2) if (i) path.lineTo(p[i]!, p[i + 1]!); else path.moveTo(p[i]!, p[i + 1]!);
        pen.stroke(path);
        break;
      case "image": if (item.file) await picture(item.file, f.x, f.y, f.width, f.height); break;
      case "text": {
        const words = root.querySelector<HTMLElement>(`[data-item="${item.id}"] p`);
        if (!item.text || !words) break;
        const lines = linesOf(words), style = getComputedStyle(words);
        pen.save();
        pen.translate(f.x, f.y);
        pen.fillStyle = "#000";
        pen.fill(new Path2D(band(lines)));
        pen.fillStyle = item.colour;
        pen.font = `${style.fontWeight} ${style.fontSize} ${style.fontFamily}`;
        for (const l of lines) if (l.text) { const m = pen.measureText(l.text), up = m.fontBoundingBoxAscent, down = m.fontBoundingBoxDescent; pen.fillText(l.text, l.x, l.y + (l.h - up - down) / 2 + up); }
        pen.restore();
        break;
      }
      // A card pasted from an easel: its picture, and a link's name under it.
      case "capture": case "link": {
        const foot = item.kind === "link" ? Math.min(easel.linkBar, f.height) : 0, frame = new Path2D();
        frame.roundRect(f.x, f.y, f.width, f.height, 10);
        pen.save();
        pen.clip(frame);
        pen.fillStyle = "#000";
        pen.fillRect(f.x, f.y, f.width, f.height);
        if (foot) { pen.fillStyle = "#686a6b"; pen.fillRect(f.x, f.y, f.width, f.height - foot); }
        if (item.file) await picture(item.file, f.x, f.y, f.width, f.height - foot, !!foot);
        if (foot) {
          const y = f.y + f.height - foot / 2;
          if (item.icon) await picture(item.icon, f.x + 17, y - 13, 26, 26);
          pen.fillStyle = "#d8d8d8";
          pen.font = `500 21px ${getComputedStyle(root).fontFamily}`;
          pen.textBaseline = "middle";
          pen.beginPath();
          pen.rect(f.x, f.y, f.width - 65, f.height);
          pen.clip();
          pen.fillText(item.title ?? "", f.x + 58, y);
        }
        pen.restore();
        pen.lineWidth = foot ? 1.5 : 1;
        pen.strokeStyle = "#686a6b";
        pen.stroke(frame);
      }
    }
  }
  return out;
}
