// The pictures beside Settings' rows (UI/Settings/Pictures/*.swift): 88 × 56 points on a pastel, put together from a few parts of a
// browser's window. They keep their colours in the dark, as the Mac's do. Each is a function from what the settings are to an SVG.
import art from "virtual:art";
import { t } from "./l10n";

interface Tint { bg: string; theme: string; ink: string }
const tint = (bg: string, theme: string, ink: string): Tint => ({ bg, theme, ink });
/** [ArtTint] */
const lavender = tint("#dbd6f7", "#ada3eb", "#6654d1"), mint = tint("#cfedde", "#7ac4a1", "#1f855c"), peach = tint("#fce0cc", "#f2a880", "#d66129"), sky = tint("#cfe3fa", "#80adf0", "#2666d6"),
  rose = tint("#fad9e3", "#eb91ab", "#cc3866"), lemon = tint("#fcf0c2", "#f0cc5c", "#b3800a"), slate = tint("#e0e3eb", "#9ea6b5", "#474f63"), mauve = tint("#e3d4e6", "#a887ad", "#734585");
const line = "#d6d6d6", faint = "#ebebeb", white = "#fff", black = "#000";
const blue = "#4285f4", red = "#ea4335", yellow = "#fbbc05", green = "#34a853", purple = "#9b51e0";

// MARK: Parts

let id = "", made = 0;
const n = (v: number) => +v.toFixed(2);
const o = (opacity: number) => ` fill-opacity="${opacity}"`;
const box = (x: number, y: number, w: number, h: number, r: number, fill: string, more = "") => `<rect x="${n(x)}" y="${n(y)}" width="${n(w)}" height="${n(h)}" rx="${n(r)}" fill="${fill}"${more}/>`;
const bar = (x: number, y: number, w: number, h: number, fill: string, more = "") => box(x, y, w, h, h / 2, fill, more);
const dot = (cx: number, cy: number, d: number, fill: string, more = "") => `<circle cx="${n(cx)}" cy="${n(cy)}" r="${n(d / 2)}" fill="${fill}"${more}/>`;
/** The soft shadow under windows, cards and keys. */
const lift = (inner: string, r = 1.5, dark = 0.18, y = 0.6) => `<g style="filter:drop-shadow(0 ${y}px ${r}px rgb(0 0 0/${dark}))">${inner}</g>`;
const faded = (opacity: number, inner: string) => `<g opacity="${opacity}">${inner}</g>`;
const list = <T>(items: readonly T[], draw: (item: T, i: number) => string) => items.map(draw).join("");
const times = (count: number, draw: (i: number) => string) => Array.from({ length: count }, (_, i) => draw(i)).join("");
function clip(x: number, y: number, w: number, h: number, r: number, inner: string): string {
  const name = `${id}${made++}`;
  return `<clipPath id="${name}">${box(x, y, w, h, r, black)}</clipPath><g clip-path="url(#${name})">${inner}</g>`;
}
/** A glyph `size` points high, its middle there. */
function glyph(name: string, cx: number, cy: number, size: number, fill: string, more = ""): string {
  const [view, body] = art[name]!, side = size * 1.2;
  return `<svg x="${n(cx - side / 2)}" y="${n(cy - side / 2)}" width="${n(side)}" height="${n(side)}" viewBox="${view}" fill="${fill}"${more}>${body}</svg>`;
}
/** From its top left, as the Mac places one. */
const symbol = (name: string, x: number, y: number, size: number, fill: string, more = "") => glyph(name, x + size * 0.6, y + size * 0.6, size, fill, more);
const cursor = (x: number, y: number, size = 8) => lift(symbol("cursorarrow", x, y, size, black, ` stroke="#fff" stroke-width="22" paint-order="stroke" overflow="visible"`), 0.8, 0.25, 0.4);
const lights = (x: number, y: number, of = 1) => list(["#ff5f57", "#febc2e", "#28c840"], (c, i) => dot(x + (1.1 + i * 3.4) * of, y + 1.1, 2.2 * of, c));
const lines = (x: number, y: number, count = 4, w = 30, h = 2, gap = 2.5, fill = line, more = "") => times(count, (i) => bar(x, y + i * (h + gap), w * [1, 0.75, 0.9, 0.55, 0.85, 0.65][i % 6]!, h, fill, more));
/** A colour wheel: SVG has no such gradient. */
const wheel = (x: number, y: number, w: number, h: number, css: string, soft = 0) => `<foreignObject x="${x}" y="${y}" width="${w}" height="${h}"${soft ? ` style="filter:blur(${soft}px)"` : ""}><div style="box-sizing:border-box;width:100%;height:100%;${css}"></div></foreignObject>`;
const ring = "mask:linear-gradient(#000 0 0) content-box exclude,linear-gradient(#000 0 0);";

/** Keys on a small white cap, from its left or up to its right. */
function keys(names: string[], x: number, y: number, right = false): string {
  const text = names.map((k) => t(k)).join(" "), w = Math.max(10, text.length * 3.35 + 6), left = right ? x - w : x;
  return lift(box(left, y, w, 9, 2, white), 1) + `<text x="${n(left + w / 2)}" y="${y + 6.6}" text-anchor="middle" font-size="6" font-weight="700" fill="#000" fill-opacity="0.75">${text}</text>`;
}

type Page = (x: number, y: number, w: number, h: number) => string;
interface Window { w?: number; h?: number; sidebar?: boolean; rows?: number; open?: number; toolbar?: boolean; edge?: boolean; rounded?: boolean; margin?: number; glass?: boolean; right?: boolean; dim?: boolean }
const text = (count = 5, w = 36, left = 4, top = 4): Page => (x, y) => lines(x + left, y + top, count, w);
/** [ArtWindow] The sidebar in the space's colour, and the page a card 2 in from the window, or filling it. */
function win(c: Tint, x: number, y: number, look: Window = {}, page?: Page): string {
  const { w = 70, h = 46, sidebar = true, rows = 4, open = 1, right = false } = look, inset = look.edge ? 0 : look.margin ?? 2;
  const column = right ? w - 18 : 0, left = !right && sidebar ? 18 : inset, wide = w - inset - (sidebar ? 18 : inset), high = h - 2 * inset, at = x + left, top = y + inset;
  return lift(clip(x, y, w, h, 4,
    (look.glass ? box(x, y, w, h, 0, black, o(0.5)) + box(x, y, w, h, 0, c.theme, o(0.3)) : box(x, y, w, h, 0, c.theme)) + lights(x + column + 3, y + 3.5)
    + (sidebar ? times(rows, (i) => box(x + column + 2.5, y + 10 + i * 5.2, 13, 3.2, 1, white, o(i === open ? 0.95 : 0.45))) : "")
    + clip(at, top, wide, high, look.edge ? (look.rounded ? 4 : 0) : 2.5, box(at, top, wide, high, 0, white)
      + (look.toolbar ? bar(at + 3, top + 1.5, 20, 3, faint) + box(at, top + 6, wide, 0.6, 0, faint) : "") + (page ?? text(4, (w - 30) * 0.8, 4, 5))(at, top + (look.toolbar ? 6.6 : 0), wide, high))
    + (look.dim ? box(x, y, w, h, 0, black, o(0.22)) : "")));
}

/** What stands in a piece of sidebar, one under the other. */
interface Item { h: number; draw: (x: number, y: number) => string }
interface Row { w?: number; h?: number; title?: number; open?: boolean; symbol?: string; emoji?: string; ink?: string; text?: number; corner?: number; fill?: string; indent?: number; after?: (right: number, middle: number) => string; before?: (x: number, middle: number) => string }
/** [ArtTabRow] A row drawn large: its icon and its title, white when it is the open tab. */
function row(icon: string, title: number, look: Row = {}): Item {
  const { h = 9, indent = 0, w = 46 - indent, text = 1, corner = 2.5 } = look;
  return { h, draw(x0, y) {
    const x = x0 + indent, middle = y + h / 2;
    return (look.open ? lift(box(x, y, w, h, corner, white), 1) : look.fill ? box(x, y, w, h, corner, look.fill, o(0.3)) : "") + (look.before?.(x, middle) ?? "")
      + (look.emoji ? `<text x="${n(x + 5.5)}" y="${n(middle + 1.6)}" text-anchor="middle" font-size="4.4">${look.emoji}</text>` : look.symbol ? glyph(look.symbol, x + 5.5, middle, 5, look.ink ?? black) : box(x + 3, middle - 2.5, 5, 5, 1.2, icon))
      + bar(x + 11, middle - 1.1 * text, (w - 14) * title * text, 2.2 * text, black, o(look.open ? 0.35 : 0.22)) + (look.after?.(x + w, middle) ?? "");
  } };
}
const item = (h: number, draw: Item["draw"]): Item => ({ h, draw });
const stack = (items: Item[], x: number, y: number, gap = 1) => { let at = y; return list(items, (it) => { const drawn = it.draw(x, at); at += it.h + gap; return drawn; }); };
/** An open folder on its card. */
const folder = (items: Item[], edged = true) => { const h = items.reduce((sum, it) => sum + it.h + 1, 3); return item(h, (x, y) => box(x, y, 46, h, 3.5, black, o(0.07) + (edged ? ` stroke="#000" stroke-opacity="0.1" stroke-width="0.5"` : "")) + stack(items, x + 2, y + 2)); };
/** [ArtSidebar] The space's colour behind its rows. */
const side = (c: Tint, x: number, items: Item[], w = 52, y = 3, h = 50) => lift(box(x, y, w, h, 4, c.theme)) + clip(x, y, w, h, 4, stack(items, x + 3, y + 3));
const favorite = (x: number, y: number, logo: string, w = 16, h = 12, open = false) => box(x, y, w, h, Math.min(2.5, w / 3), white, o(open ? 1 : 0.55)) + box(x + w / 2 - Math.min(5, w * 0.55) / 2, y + h / 2 - Math.min(5, w * 0.55) / 2, Math.min(5, w * 0.55), Math.min(5, w * 0.55), 1.2, logo);
/** [ArtCard] A white card over the picture. */
const card = (x: number, y: number, w: number, h: number, inner: string, r = 3, fill = white) => lift(clip(x, y, w, h, r, box(x, y, w, h, 0, fill) + inner), 2.5, 0.25, 1);
const arrowIn = (c: Tint) => (right: number, middle: number) => glyph("arrow.left", right - 6, middle, 5, c.ink);
const badge = (name: string, x: number, y: number, c: Tint) => lift(dot(x + 8.5, y + 8.5, 17, white), 1) + glyph(name, x + 8.5, y + 8.5, 9, c.ink);

/** [ArtLittleWindow, ArtPeek, ArtLinkPage] */
const little = (c: Tint, x: number, y: number, w = 34, h = 26, toolbar = true) => lift(clip(x, y, w, h, 3, box(x, y, w, h, 0, white)
  + (toolbar ? lights(x + 3.4, y + 2.1, 0.8) + bar(x + 13.5, y + 1.7, w * 0.4, 2.6, c.theme, o(0.8)) + box(x, y + 6, w, 0.5, 0, black, o(0.1)) : "") + lines(x + 3, y + (toolbar ? 9.5 : 3), 3, w - 10, 1.6, 2)), 2.5, 0.28, 1);
const peek = (c: Tint, x = 35, y = 13, w = 34, h = 30, toolbar = true) => { const top = y + (toolbar ? 6 : 0); return lift(clip(x, y, w, h, 3, box(x, y, w, h, 0, white)
  + (toolbar ? dot(x + 3.7, y + 3, 2.4, black, o(0.25)) + bar(x + 6.9, y + 1.8, w * 0.35, 2.4, c.theme, o(0.8)) + glyph("arrow.up.left.and.arrow.down.right", x + w - 4.7, y + 3, 3.6, black, o(0.55)) : "")
  + box(x + 3, top, w - 6, 7, 0, c.ink, o(0.55)) + lines(x + 3, top + 10, 3, w - 10, 1.6, 2)), 2.5, 0.3, 1); };
const linked = (c: Tint, w = 36): Page => (x, y) => lines(x + 4, y + 5, 2, w) + bar(x + 4, y + 14, w * 0.5, 2, c.ink) + box(x + 4, y + 16.6, w * 0.5, 0.5, 0, c.ink) + lines(x + 4, y + 19.6, 2, w);
/** Another application's window. */
const other = (x: number, y: number, w: number, h: number, inner = "", lit = true) => lift(box(x, y, w, h, 4, "#f5f5f5") + (lit ? lights(x + 3.5, y + 3.5) : "") + inner);
/** A bar sliding in over a window's top. */
const sliding = (c: Tint, x: number, y: number, w: number, field: number) => lift(box(x, y, w, 6, 0, white) + bar(x + 3, y + 1.7, field, 2.6, c.ink, o(0.7)), 1);
const pane = (x: number, y: number, w: number, h: number, text = 12) => box(x, y, w, h, 1, faint) + lines(x + 1.5, y + 1.5, 2, text, 1.2, 1.5);
/** `columns` by 2 panes, 1.5 apart. */
const panes = (columns: number, text: number): Page => (x, y, w, h) => { const pw = (w - 3 - (columns - 1) * 1.5) / columns, ph = (h - 4.5) / 2; return times(columns * 2, (i) => pane(x + 1.5 + (i % columns) * (pw + 1.5), y + 1.5 + Math.floor(i / columns) * (ph + 1.5), pw, ph, text)); };
/** Yor's window with its own three buttons: above the page at the right, in a strip that slides over it, or over the sidebar's rows. */
function buttoned(c: Tint, place: number): string {
  const [above, slides, beside] = [place === 0, place === 1, place === 2], top = above ? 13 : 7;
  const three = (x: number, y: number) => `<path d="M${x} ${y}h3M${x + 5} ${y - 1.5}h3v3h-3ZM${x + 10} ${y - 1.5}l3 3m0-3-3 3" fill="none" stroke="${c.ink}" stroke-width=".8"/>`;
  return lift(clip(9, 5, 70, 46, 4, box(9, 5, 70, 46, 0, c.theme) + times(4, (i) => box(11.5, (beside ? 15 : 10) + i * 5.2, 13, 3.2, 1, white, o(i === 1 ? 0.95 : 0.45)))
    + box(27, top, 50, 49 - top, 2.5, white) + lines(31, top + (slides ? 9 : 4), 5, 36) + (slides ? lift(box(9, 5, 70, 8, 0, white), 1) : "") + three(beside ? 11.5 : 62, 9))) + (slides ? cursor(44, 1) : "");
}
const field = (c: Tint, x: number, y: number, w: number) => box(x, y, w, 4.4, 1.2, c.ink, o(0.85)) + bar(x + 1.8, y + 1.5, w * 0.55, 1.4, white, o(0.9));

/** [ArtAgentFace] A drop with a sharp corner at its top left, and two eyes. */
export function face(x: number, y: number, size: number, fill = "#1c1c1f", eyes = white, rim: string | undefined = white): string {
  const r = size / 2, tip = size * 0.14, w = Math.max(1, size * 0.15), h = Math.max(1.4, size * 0.23), gap = size * 0.13, thick = Math.max(0.6, size / 12), i = rim ? thick / 2 : 0;
  const shape = `M${n(x + tip)} ${n(y + i)}H${n(x + r)}A${n(r - i)} ${n(r - i)} 0 1 1 ${n(x + i)} ${n(y + r)}V${n(y + tip)}A${n(tip - i)} ${n(tip - i)} 0 0 1 ${n(x + tip)} ${n(y + i)}Z`;
  const eye = (at: number) => bar2(at, y + size * 0.53 - h / 2, w, h, eyes), first = x + size * 0.54 - w - gap / 2;
  return lift(`<path d="${shape}" fill="${fill}"${rim ? ` stroke="${rim}" stroke-width="${n(thick)}"` : ""}/>${eye(first)}${eye(first + w + gap)}`, n(size / 14), 0.25, n(size / 28));
}
const bar2 = (x: number, y: number, w: number, h: number, fill: string) => box(x, y, w, h, Math.min(w, h) / 2, fill);
/** [ArtAgentPill] */
const pill = (x: number, y: number, w = 38, h = 7) => lift(bar(x, y, w, h, "#1f1f20"), n(h / 6), 0.3, n(h / 14)) + face(x + h * 0.2, y + h * 0.225, h * 0.55, "#1c1c1f", white, undefined)
  + bar(x + h, y + h * 0.42, w * 0.38, Math.max(1, h * 0.16), white, o(0.7)) + bar(x + w - h * 0.2 - w * 0.26, y + h * 0.19, w * 0.26, h * 0.62, white, o(0.16));
/** [MCPAgentPresence.PageGlow.colours] */
const dia = ["#fff", "#fffade", "#f0a775", "#a869a3", "#865fef", "#4160ff"];
const agentText: Page = (x, y) => lines(x + 4, y + 5, 4, 34, 1.8, 2.3);

/** [toolbarWindow] A toolbar across the page, with its address. */
const barred = (c: Tint, address: (x: number, y: number) => string, trailing = (_x: number, _y: number) => "", over = (_x: number, _y: number) => "") => win(c, 9, 5, {}, (x, y) =>
  box(x + 2.5, y + 1.5, 34, 5, 1.4, faint) + address(x + 4.5, y + 4) + trailing(x + 47.5, y + 4) + box(x, y + 8, 50, 0.6, 0, black, o(0.1)) + lines(x + 4, y + 12.6, 4, 34) + over(x, y));
/** [commandBar] Its field over its rows, the first one picked. */
const command = (c: Tint, typed: boolean, count: number, space = false) => card(9, 5, 70, 46, glyph("magnifyingglass", 15.5, 9.5, 4, black, o(0.5))
  + (typed ? bar(20, 8.4, 14, 2.2, black, o(0.55)) + box(36, 7.5, 0.6, 4, 0, c.ink) : box(20, 7.5, 0.6, 4, 0, c.ink) + bar(22.6, 8.4, 20, 2.2, black, o(0.15))) + box(9, 14, 70, 0.6, 0, black, o(0.08))
  + times(count, (i) => { const y = 16.6 + i * 6; return (i ? "" : box(11, y, 66, 5, 1.2, c.ink)) + (typed && i ? glyph("magnifyingglass", 15.1, y + 2.5, 3, black, o(0.4)) : box(13.5, y + 0.9, 3.2, 3.2, 0.7, [blue, red, yellow, green, purple, blue, red][i]!))
    + bar(18.7, y + 1.6, [26, 20, 30, 18, 24, 28, 22][i]!, 1.8, i ? black : white, o(i ? 0.22 : 0.9)) + (space ? dot(73.2, y + 2.5, 2.6, c.theme) : ""); }));
/** [commandBarSiteColor, siteSearchHistory] A site's search, in its colour. */
const site = (ground: string, inner: string) => card(9, 7, 70, 42, inner, 4, ground);
/** [spaceHeader] A space's name over its tabs, and the spaces' icons at the foot. */
const headed = (c: Tint) => side(c, 18, [item(9, (x, y) => glyph("briefcase.fill", x + 6, y + 4.5, 5.5, c.ink) + bar(x + 12.500, y + 3.2, 18, 2.6, black, o(0.4))), row(blue, 0.7, { open: true }), row(red, 0.5)])
  + glyph("briefcase.fill", 37.8, 47, 5.5, c.ink) + dot(46.3, 47, 2.5, white, o(0.6)) + dot(52.8, 47, 2.5, white, o(0.6));
/** [tabSize] Arc's 40-point row is 9 points here and its 14-point title 2.2, so lower rows fit more of them. */
function sizes(value: Values): string {
  const h = value("tabHeight", 40) * 9 / 40, text = value("tabTextSize", 14) / 14, corner = Math.min(2.5 * value("cornerRoundness", 100) / 100, h / 2), look = { h, text };
  return side(mint, 18, [row(green, 0.6, { ...look, open: true, corner }), ...([[blue, 0.7], [red, 0.5], [yellow, 0.8], [green, 0.45], [purple, 0.65], [blue, 0.55], [red, 0.6]] as const).map(([c, w]) => row(c, w, look))]);
}
const logos = [blue, red, yellow, green, purple, blue, red, green, yellow, purple];
/** Tiles `per` to a row in 34 points. */
const tiles = (count: number, per: number, gap: number, h?: number): Item => { const w = (34 - (per - 1) * gap) / per, high = h ?? w; return item(Math.ceil(count / per) * (high + gap) - gap + 1, (x, y) => times(count, (i) => favorite(x + (i % per) * (w + gap), y + Math.floor(i / per) * (high + gap), logos[i % 8]!, w, high, !i))); };
const small = (icon: string, title: number, open = false) => row(icon, title, { w: 34, h: 6, open });
const low = { h: 7 }, inside = { w: 42, h: 7 };
/** The hidden sidebar, out over the page. */
const floating = (fill: string, on: number, off: number, rim = "") => lift(box(11, 7, 20, 42, 3, fill) + lights(14, 10.5) + times(4, (i) => box(13.5, 17 + i * 5.2, 15, 3.2, 1, white, o(i === 1 ? on : off))) + rim, 2, 0.3, 1);
/** The now-playing card at the sidebar's foot. */
const player = (c: Tint, inner: string) => win(c, 9, 5, { rows: 3 }, text()) + inner;
const cover = `linear-gradient(135deg,${[peach, rose, lavender, sky].map((c) => c.theme).join()})`;
const buttons = (fill: string, opacity: number) => times(3, (i) => dot(14.35 + i * 3.65, 45, i === 1 ? 2.2 : 1.5, fill, o(opacity)));
/** The folder whose tabs follow a link: its rows, then what comes after. */
const grouped = (x: number, c: Tint, first: Item[], inner: Item[], last: Item[], names: string[]) => side(c, x, [...first, folder(inner, false), ...last]) + keys(names, 85, 6, true);

// MARK: The pictures

type Values = (id: string, none: number) => number;
/** By the setting each is of (AppSettings' names, as the rows have them), or by the choice (GeneralPage.swift). */
const all: Record<string, [Tint, (value: Values) => string]> = {
  // Where the address is, and what a new tab opens.
  sidebar: [lavender, () => win(lavender, 9, 5) + field(lavender, 11.5, 14.2, 13)],
  toolbar: [peach, () => win(peach, 9, 5, { rows: 3, open: 0 }, (x, y) => field(peach, x + 2.5, y + 1.55, 30) + box(x, y + 7.5, 50, 0.6, 0, black, o(0.1)) + lines(x + 4, y + 12.1, 4, 32))],
  commandBar: [sky, () => win(sky, 9, 5, {}, (x, y, w, h) => lines(x + 4, y + 5, 5, 40) + box(x, y, w, h, 0, black, o(0.12)) + lift(box(x + 10, y + 9, 32, 23.8, 1.8, white), 1.2)
    + glyph("magnifyingglass", x + 13.9, y + 13.2, 3.2, sky.ink) + bar(x + 17.3, y + 12.45, 14, 1.6, line) + box(x + 12, y + 17.1, 28, 0.5, 0, faint) + times(3, (i) => box(x + 12, y + 19.2 + i * 4.2, 28, 2.6, 0.8, i ? faint : sky.ink, o(i ? 1 : 0.85))))],
  homePage: [mint, () => win(mint, 9, 5, { open: 0 }, (x, y, w, h) => box(x, y, w, h, 0, mint.theme, o(0.12)) + dot(x + 25, y + 12.9, 5, mint.ink, o(0.85)) + lift(box(x + 9, y + 18, 32, 5.5, 1.5, white), 1) + glyph("magnifyingglass", x + 12.9, y + 20.75, 3.2, mint.ink) + bar(x + 16.3, y + 19.95, 13, 1.6, line)
    + list(["#f4b400", "#4285f4", "#db4437", "#0f9d58"], (c, i) => box(x + 11 + i * 7.5, y + 26.1, 5.5, 5.5, 1.2, black, o(0.05)) + dot(x + 13.75 + i * 7.5, y + 28.85, 2.6, c)))],
  webPage: [sky, () => win(sky, 9, 5, { open: 0 }, (x, y, w, h) => box(x, y, w, h, 0, "#1f2a44", o(0.9)) + list(["#f4b400", "#4285f4", "#db4437", "#0f9d58", "#ab47bc", "#ff7043"], (c, i) => box(x + 8.5 + (i % 3) * 12, y + 12.5 + Math.floor(i / 3) * 10, 9, 7, 1.6, c, o(0.85)))) + symbol("puzzlepiece.extension.fill", 72, 40, 7, sky.ink)],

  // Design ▸ Address bar.
  editAddressInPlace: [sky, () => side(sky, 18, [item(11, (x, y) => box(x + 0.35, y + 0.35, 45.3, 8.3, 2.5, white, ` stroke="${sky.ink}" stroke-width="0.7"`) + box(x + 3, y + 2.8, 26, 3.4, 0.6, sky.ink, o(0.28)) + bar(x + 5, y + 3.5, 22, 2, black, o(0.55)) + box(x + 29.6, y + 2, 0.7, 5, 0, sky.ink)),
    row(blue, 0.7, { open: true }), row(red, 0.5), row(yellow, 0.8)]) + symbol("character.cursor.ibeam", 52, 6, 8, black)],
  suggestionsUnderToolbarAddress: [lavender, () => barred(lavender, (x, y) => bar(x, y - 0.9, 12, 1.8, black, o(0.5)) + box(x + 13.4, y - 1.7, 0.6, 3.4, 0, lavender.ink), undefined, (x, y) => lift(box(x + 2.5, y + 7.5, 37, 18.4, 2, white), 2, 0.25, 0.8)
    + times(3, (i) => { const at = y + 9 + i * 5.6; return (i ? "" : box(x + 4, at, 34, 4.2, 1, lavender.ink)) + box(x + 5.5, at + 0.8, 2.6, 2.6, 0.6, [blue, red, green][i]!) + bar(x + 9.6, at + 1.3, [18, 14, 20][i]!, 1.6, i ? black : white, o(i ? 0.25 : 0.9)); }))],
  showReaderButton: [lemon, () => barred(lemon, (x, y) => bar(x, y - 0.9, 16, 1.8, black, o(0.35)), (right, y) => box(right - 6.5, y - 3, 6.5, 6, 1.4, lemon.theme, o(0.35)) + glyph("doc.plaintext", right - 3.25, y, 4.4, lemon.ink)) + cursor(56, 9)],
  toolbarShowsFullURL: [mint, () => barred(mint, (x, y) => bar(x, y - 0.9, 9, 1.8, black, o(0.55)) + bar(x + 10.4, y - 0.9, 19, 1.8, black, o(0.25)))],

  // Design ▸ Sidebar.
  spaceHeader: [sky, () => headed(sky)],
  translucentSidebar: [rose, () => `<g style="filter:blur(1px)">${dot(17, 35, 26, lemon.theme)}${dot(9, 13, 22, sky.theme)}</g>` + win(rose, 9, 5, { glass: true }, text())],
  sidebarFollowsPage: [{ ...mint, theme: "#216b54" }, () => win({ ...mint, theme: "#216b54" }, 9, 5, {}, (x, y, w) => box(x, y, w, 10, 0, "#216b54") + lines(x + 4, y + 14, 4, 36))],
  sidebarSide: [peach, () => win(peach, 9, 5, { right: true }, text())],
  floatingSidebarOutline: [slate, () => win(slate, 9, 5, { sidebar: false }, text(5, 36, 24)) + floating("#292929", 0.32, 0.14, `<rect x="11.4" y="7.4" width="19.2" height="41.2" rx="2.6" fill="none" stroke="#fff" stroke-opacity="0.9" stroke-width="0.8"/>`)],
  pictureInPictureTucksAway: [sky, () => win(sky, 8, 9, { w: 60, h: 40 }, text(5, 28)) + lift(box(77, 17, 40, 24, 3, black) + glyph("chevron.left", 82.5, 29, 6, white))],
  libraryClickBesideCloses: [lavender, () => win(lavender, 9, 5, {}, text(5, 36, 26)) + card(11, 13, 30, 40, glyph("chevron.left", 16, 18, 3.6, lavender.ink) + bar(19, 17, 12, 2, black, o(0.4))
    + times(9, (i) => box(14 + (i % 3) * 8, 23 + Math.floor(i / 3) * 8, 6.4, 6.4, 1, [lavender.theme, mint.theme, peach.theme][(Math.floor(i / 3) + i % 3) % 3]!, o(0.8)))) + `<circle cx="61" cy="32" r="4.1" fill="none" stroke="${lavender.ink}" stroke-width="0.8"/>` + cursor(58, 29)],
  tabSize: [mint, sizes], selectedTabGlow: [mint, sizes],
  tabColors: [mint, (value) => { const tinted = (c: string) => value("tabColors", 0) ? { fill: c } : {}; return side(mint, 18, [row(green, 0.6, { open: true }), row(red, 0.5, tinted(red)), row(yellow, 0.8), row(green, 0.45, tinted(purple)), row(purple, 0.65), row(blue, 0.55, tinted(yellow))]); }],
  tabHoverCard: [peach, () => side(peach, 6, ([[blue, 0.6], [red, 0.5], [green, 0.8], [yellow, 0.45], [purple, 0.65]] as const).map(([c, w], i) => row(c, w, { w: 34, h: 7, open: !i })), 40)
    + card(48, 14.5, 36, 22, lines(51.5, 18.5, 2, 28, 2, 2, "#999") + list(["pin", "star", "rectangle.split.2x1", "bubble.left"], (name, i) => glyph(name, 52.5 + i * 9, 30.700, 4.5, "#737373"))) + cursor(28, 23)],
  favoriteLogoOutline: [lemon, () => lift(box(9, 14, 78, 26, 4, lemon.theme)) + favorite(14, 19, blue, 20, 16) + box(38, 19, 20, 16, 3, white) + wheel(36, 17, 24, 20, `padding:1.6px;border-radius:4px;background:conic-gradient(from 90deg,${red},${yellow},${green},${blue},${red});${ring}`)
    + wheel(44.5, 23.5, 7, 7, `border-radius:50%;background:conic-gradient(from 90deg,${red},${yellow},${green},${blue},${red})`) + favorite(62, 19, purple, 20, 16)],
  favoritesPerRow: [sky, (value) => { const per = value("favoritesPerRow", 4); return side(sky, 24, [tiles(per * 2, per, per > 4 ? 1.2 : 1.6, per > 4 ? undefined : 7.5), small(green, 0.6, true), small(blue, 0.45), small(purple, 0.7)], 40); }],
  stretchLastFavoritesRow: [mint, () => side(mint, 24, [item(26.7, (x, y) => tiles(8, 4, 1.6, 7.5).draw(x, y) + favorite(x, y + 18.2, yellow, 16.2, 7.5) + favorite(x + 17.8, y + 18.2, purple, 16.2, 7.5)), small(green, 0.6, true), small(blue, 0.45)], 40)],
  narrowSidebar: [peach, () => side(peach, 24, [item(5, (x, y) => times(7, (i) => box(x + i * 4.86, y, 3.86, 4, 0.8, white, o(0.55)) + dot(x + i * 4.86 + 1.93, y + 2, 2, logos[i]!))), tiles(8, 4, 1.3, 7.5), small(green, 0.6, true), small(blue, 0.45)], 40)
    + list(["house.fill", "briefcase.fill", "star.fill", "book.fill", "music.note", "leaf.fill"], (name, i) => glyph(name, 30 + i * 5.6, 48, 3.6, i ? black : peach.ink, o(i ? 0.35 : 1)))],
  folderCards: [sky, () => side(sky, 18, [row(red, 0.55, low), folder([row("", 0.5, { ...inside, symbol: "folder" }), row(green, 0.6, { ...inside, open: true }), row(yellow, 0.45, inside)]), row(purple, 0.65, low)])],
  siteIconsOnFolders: [mint, (value) => { const look = value("siteIconsOnFolders", 0) ? {} : { symbol: "folder" }; return side(mint, 18, [row(blue, 0.5, { ...low, ...look }), folder([row(green, 0.55, { ...inside, ...look }), row(green, 0.6, { ...inside, open: true }), row(yellow, 0.45, inside)]), row(purple, 0.65, low)]); }],
  showLoadedTabsInClosedFolders: [lavender, () => side(lavender, 18, [row(red, 0.55, low), row("", 0.5, { ...low, symbol: "folder" }), row(green, 0.6, { ...low, indent: 5, open: true }), row(yellow, 0.45, { ...low, indent: 5 }), row(blue, 0.65, low)])],
  // Without the Mac's sparkles: the symbols they suggest are Apple's own AI's.
  moreFolderIcons: [rose, () => side(rose, 18, [row(blue, 0.55, low), row("", 0.45, { ...low, emoji: "🍕" }), row(yellow, 0.6, { ...low, indent: 5 }), row("", 0.5, { ...low, symbol: "music.note" }), row(green, 0.5, { ...low, indent: 5, open: true })])],
  sidebarPlayer: [slate, () => player(slate, lift(box(11.5, 42, 13, 6, 1.2, white), 0.8, 0.18, 0.4) + buttons(black, 0.6))],
  // NowPlayingTint.selectedWhite: 0.74 of a selected tab's white over the colour.
  nowPlayingTint: [mauve, () => player(mauve, box(11.5, 42, 13, 6, 1.2, mauve.theme) + box(11.5, 42, 13, 6, 1.2, white, o(0.74)) + buttons(mauve.ink, 0.7))],
  // The cover and the open card share its colours.
  nowPlayingArtworkGradient: [mauve, () => win(mauve, 9, 5, { rows: 2 }, text()) + lift(wheel(10, 26, 31, 23, `border-radius:3px;background:linear-gradient(#ffffff47,#ffffff47),${cover}`), 1.5, 0.18, 1)
    + wheel(13, 29, 8, 8, `border-radius:1.4px;background:${cover}`) + bar(23, 30, 14, 1.6, mauve.ink) + bar(23, 34, 9, 1.2, mauve.ink, o(0.5)) + bar(13, 39, 25, 1, mauve.ink, o(0.4)) + `<path d="M23.6 42.7l3.8 2.3-3.8 2.3z" fill="${mauve.ink}" stroke="${mauve.ink}" stroke-width="0.6" stroke-linejoin="round"/>`],
  nowPlayingStyle: [mauve, () => player(mauve, box(11.5, 42, 13, 5.4, 1.2, mauve.theme) + box(11.5, 42, 13, 5.4, 1.2, white, o(0.9)) + box(12.4, 43, 3.4, 3.4, 0.7, peach.theme) + bar(16.8, 44.2, 3.6, 1, mauve.ink, o(0.6)) + list([1.8, 2.8, 1.3, 2.3], (h, i) => bar2(19.85 + i * 1.05, 46.1 - h, 0.6, h, mauve.ink)))],

  // Design ▸ Pages.
  pageEdges: [lemon, (value) => { const edge = value("pageEdges", 10); return edge ? win(lemon, 9, 5, { margin: edge * 0.6 }, text())
    : box(0, 0, 88, 56, 0, sky.bg) + win(sky, 9, 5, { edge: true }, (x, y, w) => box(x, y, w, 16, 0, sky.ink, o(0.7)) + glyph("arrow.up.left.and.arrow.down.right", x + w / 2, y + 8, 8, white) + lines(x + 4, y + 20, 4, 36)); }],
  edgeToEdgeRoundedCorners: [lavender, () => win(lavender, 9, 5, { edge: true, rounded: true }, text())],
  autoHideToolbar: [mint, () => hidden(mint)], revealToolbarAtOnce: [mint, () => hidden(mint)],
  // Not on the Mac: where the window's own buttons are, in the order of WindowButtonsPlace.
  windowButtons: [sky, (value) => buttoned(sky, value("windowButtons", 0))], titleBarWait: [sky, () => buttoned(sky, 1)],
  darkenWebsites: [mauve, () => win(mauve, 9, 5, {}, (x, y, w, h) => box(x, y, w, h, 0, "#242424") + lines(x + 4, y + 5, 5, 36, 2, 2.5, "#6b6b6b") + symbol("moon.fill", x + 38, y + 26, 9, "#e0e0e0"))],
  lightWebsites: [mauve, () => win(mauve, 5, 4, { w: 52, h: 36 }, (x, y, w, h) => box(x, y, w, h, 0, "#242424") + lines(x + 3, y + 4, 4, 24, 2, 2.5, "#6b6b6b") + symbol("moon.fill", x + 24, y + 22, 6, "#e0e0e0"))
    + win(mauve, 31, 16, { w: 52, h: 36 }, (x, y) => lines(x + 3, y + 4, 4, 24) + symbol("sun.max.fill", x + 23, y + 21, 7, lemon.ink))],

  // Design ▸ Command bar.
  commandBarSiteColor: [rose, () => site("#4b2323", bar(14, 12, 15, 6, "#f00") + bar(32, 13.8, 22, 2.4, white, o(0.45)) + box(14, 22, 60, 0.6, 0, white, o(0.12)) + box(14, 26, 60, 7, 2, "#f00") + bar(18, 28.4, 30, 2.2, white, o(0.9)) + lines(18, 37, 2, 40, 2, 2.5, white, o(0.35)))],
  siteSearchHistory: [rose, () => site("#2a282a", bar(14, 11, 15, 6, "#f00") + bar(32, 12.8, 9, 2.4, white, o(0.75)) + box(41.5, 11.5, 19, 5, 1, white, o(0.3)) + box(14, 20, 60, 7, 2, "#f00") + glyph("magnifyingglass", 20, 23.5, 5, white) + bar(26, 22.4, 28, 2.2, white, o(0.9))
    + list([22, 9], (w, i) => glyph("magnifyingglass", 20, 33 + i * 8.5, 5, white, o(0.7)) + bar(26, 31.9 + i * 8.5, w, 2.2, white, o(0.5))))],
  commandBarRecentRows: [sky, () => command(sky, false, 6)], commandBarRows: [peach, () => command(peach, true, 6)], commandBarCurrentSpaceOnly: [mint, () => command(mint, false, 5, true)],

  // Tabs & Links ▸ New tabs.
  newTabsAtTop: [lavender, () => side(lavender, 12, [row("", 0.6, { open: true, symbol: "sparkle", ink: lavender.ink }), row(yellow, 0.7), row(green, 0.45), row(blue, 0.8), row(red, 0.55)]) + symbol("arrow.up", 69, 4, 11, lavender.ink)],
  newFoldersAtTop: [lavender, () => side(lavender, 12, [row("", 0.5, { open: true, symbol: "folder", ink: lavender.ink }), row(blue, 0.7), row(red, 0.45), row(green, 0.8), row(yellow, 0.55)]) + symbol("arrow.up", 69, 4, 11, lavender.ink)],
  newTabButtonAtTop: [sky, () => side(sky, 18, [row("", 0.45, { open: true, symbol: "plus", ink: sky.ink }), item(3.6, (x, y) => box(x, y + 1.5, 46, 0.6, 0, white, o(0.6))), row(blue, 0.7), row(red, 0.5), row(green, 0.8)])],
  openLinksInForeground: [peach, () => side(peach, 18, [row(blue, 0.6, low), row(green, 0.5, { ...low, open: true, after: arrowIn(peach) }), row(red, 0.7, low), row(yellow, 0.45, low)])],
  backgroundTabsBelowCurrent: [peach, () => { const under = { ...low, w: 46, indent: 3, before: (x: number, middle: number) => dot(x - 2, middle, 2, peach.ink) }; return side(peach, 18, [row(blue, 0.6, { ...low, open: true }), row(green, 0.5, under), row(green, 0.4, under), row(red, 0.7, low)]) + keys(["Ctrl"], 85, 6, true); }],
  groupCommandClickedLinks: [peach, () => grouped(18, peach, [row(red, 0.55, low)], [row("", 0.35, { ...inside, symbol: "folder" }), row(blue, 0.6, { ...inside, open: true }), row(green, 0.5, inside), row(green, 0.4, inside)], [], ["Ctrl"])],
  optionShiftClickOpensTabInGroup: [mint, () => grouped(6, mint, [row(red, 0.55, low)], [row("", 0.35, { ...inside, symbol: "folder" }), row(blue, 0.6, { ...inside, open: true }), row(yellow, 0.45, inside), row(green, 0.5, { ...inside, after: arrowIn(mint) })], [], ["Alt", "Shift"])],
  linksStayInPinnedFolders: [sky, () => grouped(12, sky, [], [row("", 0.35, { ...inside, symbol: "folder", after: (right, middle) => glyph("pin.fill", right - 5.7, middle, 4.5, sky.ink) }), row(blue, 0.6, { ...inside, open: true }), row(green, 0.5, { ...inside, after: arrowIn(sky) })], [row(red, 0.55, low)], ["Ctrl"])],

  // Tabs & Links ▸ Views.
  littleWindowShortcutEverywhere: [sky, () => other(6, 6, 58, 40) + little(sky, 46, 20) + keys(["Ctrl", "Alt", "N"], 9, 40)],
  littleWindowOnOptionCommandClick: [sky, () => win(sky, 5, 6, { w: 60, h: 44 }, linked(sky, 30)) + little(sky, 53, 24, 30, 24) + cursor(30, 22, 7) + keys(["Ctrl", "Alt"], 8, 41)],
  openExternalLinksInLittleWindow: [mint, () => other(5, 8, 40, 40, glyph("envelope.fill", 25, 28, 13, mint.ink, o(0.75))) + symbol("arrow.right", 48, 24, 7, mint.ink) + little(mint, 54, 13, 30, 30)],
  autoHideLittleWindowToolbar: [mint, () => little(mint, 18, 10, 52, 38, false) + sliding(mint, 18, 10, 52, 18) + cursor(48, 5, 7)],
  littleWindowArchiveAfter: [mint, () => faded(0.55, little(mint, 6, 13, 30, 30)) + symbol("clock.fill", 30, 8, 9, mint.ink) + symbol("arrow.right", 43, 24, 7, mint.ink) + other(53, 13, 30, 30, glyph("archivebox.fill", 68, 28, 13, mint.ink, o(0.75)), false)],
  peekOnShiftClick: [lavender, () => win(lavender, 9, 5, { dim: true }, linked(lavender)) + peek(lavender) + keys(["Shift"], 6, 42)],
  peekLinksToOtherSites: [lavender, () => win(lavender, 9, 5, { rows: 3, open: 0, dim: true }, linked(lavender)) + symbol("pin.fill", 14.5, 9.5, 4, lavender.ink) + peek(lavender) + symbol("globe", 60, 19, 6, lavender.ink)],
  peekInEveryTab: [rose, () => win(rose, 9, 5, { rows: 5, open: 3, dim: true }, linked(rose)) + peek(rose)],
  peekExpandInSourceTab: [rose, () => win(rose, 9, 5) + peek(rose, 44, 8, 30, 26) + symbol("arrow.turn.down.left", 36, 32, 7, rose.ink) + cursor(68, 9, 7) + keys(["Ctrl"], 12, 40)],
  autoHidePeekToolbar: [rose, () => win(rose, 9, 5, { dim: true }) + peek(rose, 30, 13, 40, 34, false) + sliding(rose, 30, 13, 40, 14) + cursor(56, 8, 7)],
  peekClosesOnBack: [lavender, () => win(lavender, 9, 5, { dim: true }) + faded(0.55, peek(lavender, 34, 13, 40, 34)) + symbol("arrow.right", 22, 27, 7, lavender.ink) + symbol("xmark", 78, 10, 6, lavender.ink)],
  splitMiddleClickAddsPane: [lemon, () => win(lemon, 9, 5, {}, (x, y, w, h) => linked(lemon, 12)(x, y, w, h) + box(x + 24.700, y, 0.6, h, 0, black, o(0.12)) + box(x + 26.8, y, w - 26.8, h, 0, lemon.theme, o(0.15)) + lines(x + 29.8, y + 5, 4, 12)) + symbol("computermouse.fill", 12, 40, 8, lemon.ink)],
  splitMorePanes: [lemon, () => win(lemon, 9, 5, {}, panes(4, 6))], splitGrid: [lemon, () => win(lemon, 9, 5, {}, panes(2, 12))],
  splitStacks: [lemon, () => win(lemon, 9, 5, {}, (x, y, w, h) => { const pw = (w - 4.5) / 2, ph = (h - 4.5) / 2; return pane(x + 1.5, y + 1.5, pw, ph) + pane(x + 1.5, y + 3 + ph, pw, ph) + pane(x + 3 + pw, y + 1.5, pw, h - 3); })],

  // Extensions.
  extensionPopupsAttachedToIcon: [sky, () => win(sky, 9, 5, { rows: 3, toolbar: true }, (x, y) => lines(x + 4, y + 5, 4, 26) + box(x + 41, y - 4.8, 3.6, 3.6, 0.8, sky.ink)
    + lift(`<path transform="translate(${x + 24} ${n(y + 0.6)})" d="M2.500 2.600H15.940L18.800 0 21.660 2.600A2.340 2.500 0 0 1 24 5.100V23.500A2.500 2.500 0 0 1 21.500 26H2.500A2.500 2.500 0 0 1 0 23.500V5.100A2.500 2.500 0 0 1 2.500 2.600Z" fill="#fff" stroke="${sky.ink}" stroke-opacity="0.35" stroke-width="0.5"/>`, 2) + lines(x + 28, y + 7, 4, 16, 1.6, 2.4, sky.theme, o(0.7)))],
  sidePanelHeaderAbove: [peach, () => win(peach, 9, 5, { rows: 3 }, (x, y, w, h) => box(x, y, w, h, 0, peach.theme) + box(x, y, 30, h, 2.5, white) + lines(x + 4, y + 4, 5, 22) + box(x + 33.5, y + 1.7, 2.6, 2.6, 0.6, peach.ink) + bar(x + 37.6, y + 2.2, 7, 1.6, black, o(0.35))
    + glyph("xmark", x + 46.9, y + 3, 2.6, black, o(0.45)) + box(x + 32, y + 6, 18, 36, 2.5, white) + lines(x + 34.5, y + 9, 3, 12, 1.4, 2))],

  // AI ▸ Agents.
  agentScripts: [lemon, () => win(lemon, 7, 4, { w: 74, h: 48, open: 2 }) + card(40, 16, 30, 20, glyph("curlybraces", 55, 26, 10, lemon.ink), 3.5) + face(64, 31, 9)],
  agentHistory: [mint, () => card(19, 8, 50, 40, glyph("clock.arrow.circlepath", 27.6, 16.6, 6, mint.ink) + bar(33.7, 15.5, 18, 2.2, mint.ink, o(0.6)) + times(4, (i) => box(24, 23.4 + i * 7.2 * 0.8, 4, 4, 1, mint.theme) + bar(30.5, 24.4 + i * 7.2 * 0.8, [30, 22, 27, 18][i]!, 2, line)), 4) + face(58, 30, 10)],
  agentApproval: [lavender, () => card(18, 9, 52, 38, lines(43, 24.25, 2, 20, 2, 3.5), 4.5) + face(24, 21, 14, undefined, undefined, undefined) + lift(dot(69, 40, 17, white), 1) + glyph("checkmark.circle.fill", 69, 40, 13, lavender.ink)],
  agentLinger: [sky, () => win(sky, 7, 4, { w: 74, h: 48, open: 0 }, (x, y, w, h) => agentText(x, y, w, h) + pill(x + 9, y + 34)) + badge("timer", 64, 30, sky)],
  agentGlow: [lavender, () => win(lavender, 7, 4, { w: 74, h: 48 }, (x, y, w, h) => agentText(x, y, w, h) + pill(x + 9, y + 34) + wheel(x, y, w, h, `padding:4px;opacity:.75;background:conic-gradient(from 200deg,${dia.join()},${dia[0]});${ring}`, 2))],
  agentShowsWork: [mint, () => win(mint, 7, 4, { w: 74, h: 48, open: 2 }, (x, y, w, h) => agentText(x, y, w, h) + face(x + 22, y + 22, 9)) + badge("eye.fill", 64, 30, mint)],
  agentPillPerPage: [sky, () => win(sky, 4, 5, { w: 40, sidebar: false }, (x, y) => lines(x + 3, y + 5, 3, 20, 1.8, 2.3) + pill(x + 3, y + 34, 22, 6)) + win(sky, 46, 5, { w: 40, sidebar: false }, (x, y) => lines(x + 3, y + 5, 5, 20, 1.8, 2.3))],
  agentCard: [lavender, () => win(lavender, 7, 4, { w: 74, h: 48, open: 3 }) + lift(box(9, 38, 30, 11, 3, "#1c1c1f"), 1) + face(12.25, 40.5, 6, white, "#1c1c1f", undefined) + bar(20.75, 42.5, 15, 2, white, o(0.75))],
  agentMark: [mint, () => { const across = `<linearGradient id="${id}g">${list(dia, (c, i) => `<stop offset="${i * 20}%" stop-color="${c}"/>`)}</linearGradient>`, rim = (r: number, w: number, more = "") => `<rect x="11" y="22" width="66" height="16" rx="${r}" fill="none" stroke="url(#${id}g)" stroke-width="${w}"${more}/>`;
    return across + rim(4.5, 1.5, ` style="filter:blur(1.6px)"`) + card(11, 22, 66, 16, box(16.5, 26.5, 7, 7, 1.5, mint.ink, o(0.8)) + bar(27.5, 28.9, 33, 2.2, mint.ink, o(0.5)), 4) + face(64.5, 26.5, 7) + rim(4, 0.6); }],
};
/** The page fills the card, and its toolbar comes in over its top. */
const hidden = (c: Tint) => win(c, 9, 5, {}, (x, y, w) => lines(x + 4, y + 4, 5, 36) + lift(box(x, y, w, 7, 0, white) + bar(x + 3, y + 2, 22, 3, c.ink, o(0.7)) + box(x, y + 7, w, 0.6, 0, black, o(0.14)), 1)) + cursor(48, 2);

export const names = Object.keys(all);
export const pictured = (name: string) => Object.hasOwn(all, name);
/** `as`: what its parts are called on the page. `value`: a setting's number; on is 1. */
export function draw(name: string, as: string, value: Values = (_, none) => none): string {
  const [ground, inner] = all[name]!;
  id = as; made = 0;
  return `<svg viewBox="0 0 88 56" aria-hidden="true">${box(0, 0, 88, 56, 0, ground.bg)}${inner(value)}</svg>`;
}
