// MemberCardFace (MemberCardView.swift): 240 × 360, drawn the same on screen and in the picture saved or copied.
import type { MemberCardState } from "./host";

export const size = { w: 240, h: 360, pad: 16, art: 192 };
/** [MemberCardTheme] The gradient's light corner and its deep one, which is the ink too. */
export const themes = [["#f7c2a6", "#e23d2e"], ["#b9cbff", "#2f5be8"], ["#d3efb9", "#23945a"], ["#fbe3a0", "#e8692a"]] as const;
const cream = "rgb(255 252 235)";
/** [SegmentedC] The C's four ribbons, cut 72 % through. */
const mark = { x: 0.72, y: 0.7, radius: 0.5, width: 0.27, opening: 38, overlap: 10, cut: 0.72 };

const sheet = (w: number, h: number, scale: number) => {
  const canvas = Object.assign(document.createElement("canvas"), { width: w * scale, height: h * scale }), pen = canvas.getContext("2d")!;
  pen.scale(scale, scale);
  return [canvas, pen] as const;
};

/** The art's shape, filled with `fill`. */
export function art(fill: (pen: CanvasRenderingContext2D, w: number, h: number) => string | CanvasGradient, scale = 2): HTMLCanvasElement {
  const w = size.w - 2 * size.pad, h = size.art, [canvas, pen] = sheet(w, h, scale), span = (360 - 2 * mark.opening + 3 * mark.overlap) / 4;
  pen.fillStyle = fill(pen, w, h);
  pen.beginPath();
  pen.roundRect(0, 0, w, h, 3);
  pen.fill();
  pen.globalCompositeOperation = "destination-out";
  [pen.strokeStyle, pen.lineWidth, pen.lineCap] = [`rgb(0 0 0 / ${mark.cut})`, h * mark.width, "round"];
  for (let i = 0; i < 4; i++) {
    const start = mark.opening + i * (span - mark.overlap);
    pen.beginPath();
    pen.arc(w * mark.x, h * mark.y, h * mark.radius, (start * Math.PI) / 180, ((start + span) * Math.PI) / 180);
    pen.stroke();
  }
  return canvas;
}

export function draw(card: MemberCardState, words: string, font: string, scale = 2): HTMLCanvasElement {
  const [canvas, pen] = sheet(size.w, size.h, scale), [light, deep] = themes[card.theme % themes.length]!, { pad } = size;
  const text = (s: string, x: number, y: number, face: string, align: CanvasTextAlign = "left") => { [pen.font, pen.textAlign] = [face, align]; pen.fillText(s, x, y); };
  pen.fillStyle = cream;
  pen.beginPath();
  pen.roundRect(0, 0, size.w, size.h, 6);
  pen.fill();
  pen.drawImage(art((p, w, h) => { const g = p.createLinearGradient(0, 0, w, h); g.addColorStop(0, light); g.addColorStop(1, deep); return g; }, scale), pad, pad, size.w - 2 * pad, size.art);

  [pen.fillStyle, pen.strokeStyle, pen.textBaseline] = [deep, deep, "alphabetic"];
  // One line, its letters down to half their size.
  pen.font = `800 24px ${font}`;
  const room = size.w - 2 * pad, side = Math.max(12, Math.min(24, (24 * room) / Math.max(1, pen.measureText(card.name).width)));
  let name = card.name;
  pen.font = `800 ${side}px ${font}`;
  while (name.length > 1 && pen.measureText(name).width > room + 0.5) name = `${name.replace(/…$/, "").slice(0, -1)}…`;
  text(name, pad, 249, pen.font);
  text(card.nickname, pad, 269, `500 11px ui-monospace, "Cascadia Mono", Consolas, "DejaVu Sans Mono", monospace`);

  card.stamps.forEach((stamp, i) => {
    pen.save();
    pen.translate(pad + 20 + i * 34, 299);
    pen.rotate(((i % 2 ? 6 : -8) * Math.PI) / 180);
    pen.fillStyle = cream;
    pen.beginPath();
    pen.arc(0, 0, 20, 0, 7);
    pen.fill();
    // Older stamps fade.
    [pen.globalAlpha, pen.fillStyle, pen.lineWidth] = [i === card.stamps.length - 1 ? 1 : 0.5, deep, 1.5];
    pen.stroke();
    [pen.lineWidth] = [0.8];
    pen.setLineDash([2, 1.5]);
    pen.beginPath();
    pen.arc(0, 0, 16, 0, 7);
    pen.stroke();
    if (stamp.over) { text(stamp.over, 0, -4, `800 6.5px ${font}`, "center"); text(stamp.number, 0, 9, `800 13px ui-rounded, ${font}`, "center"); }
    else { text(stamp.number, 0, 4, `800 15px ui-rounded, ${font}`, "center"); text(stamp.under ?? "", 0, 11, `800 5.5px ${font}`, "center"); }
    pen.restore();
  });

  const top = 329, face = `700 8px ${font}`;
  pen.font = face;
  const yor = pen.measureText("YOR").width + 12, day = pen.measureText(card.since).width + 12;
  pen.lineWidth = 1;
  pen.beginPath();
  pen.roundRect(pad + 0.5, top + 0.5, yor + 12 + day, 14, 2);
  pen.rect(pad + yor, top + 0.5, 12, 14);
  pen.stroke();
  text("YOR", pad + 6, top + 10.4, face);
  text(card.since, pad + yor + 18, top + 10.4, face);
  pen.save();
  pen.beginPath();
  pen.rect(pad + yor, top, 12, 15);
  pen.clip();
  [pen.globalAlpha, pen.lineWidth] = [0.7, 0.6];
  pen.beginPath();
  for (let x = pad + yor - 15; x < pad + yor + 12; x += 2.5) { pen.moveTo(x, top + 15); pen.lineTo(x + 15, top); }
  pen.stroke();
  pen.restore();
  words.split("\n").forEach((line, i, all) => text(line, size.w - pad, top + 14 - (all.length - 1 - i) * 9, "400 9px Georgia, serif", "right"));
  return canvas;
}

export interface Tilt { yaw: number; pitch: number; scale: number; x: number; y: number; on: boolean }
export const flat: Tilt = { yaw: 0, pitch: 0, scale: 1, x: 0.5, y: 0.5, on: false };
/** [MemberCardTilt.hovered] The pointer at `x`, `y` in the flat card's points: 2° at an edge, 5 % larger, the light under it. */
export function tilted(x: number, y: number, still: boolean): Tilt {
  if (still) return { ...flat, on: true };
  const at = (v: number, whole: number) => Math.min(1, Math.max(0, v / whole)), [u, v] = [at(x, size.w), at(y, size.h)];
  return { yaw: 2 * (2 * u - 1), pitch: 2 * (1 - 2 * v), scale: 1.05, x: u, y: v, on: true };
}
/** [MemberCardTilt.isOnCard] Once up, the pointer is on it as far as it has grown. */
export const onCard = (x: number, y: number, up: boolean) => {
  const reach = up ? [size.w * 0.035, size.h * 0.035] : [0, 0];
  return x >= -reach[0]! && y >= -reach[1]! && x <= size.w + reach[0]! && y <= size.h + reach[1]!;
};
