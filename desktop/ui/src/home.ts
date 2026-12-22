// The home page's drawing (HomeMark, HomeMotion, HomeBackgroundArt) and its menus.
import { t } from "./l10n";
import type { Command, HomeRow, HomeSite, HomeState } from "./host";
import type { MenuItem } from "./menus";
import { springEase } from "./peek";

/** SwiftUI's spring(response:dampingFraction:), as a CSS time and easing. */
const spring = (response: number, damping: number) => springEase([(2 * Math.PI / response) ** 2, 4 * Math.PI * damping / response]);
/** HomeMotion's, and the mark's swing. */
export const springs = { smooth: spring(0.4, 0.85), snappy: spring(0.2, 0.9), bouncy: spring(0.3, 0.6), press: spring(0.12, 1), release: spring(0.28, 0.55), swing: spring(0.6, 0.78) };

/** HomeMark.segments: arcs of radius 18 on the 64 px canvas, 12 wide, the foot of the C first. */
export const segments = ["M23 47.59A18 18 0 0 0 43.08 46.18", "M14.04 30.74A18 18 0 0 0 24.68 48.44", "M25.26 15.31A18 18 0 0 0 14.01 32.63", "M43.08 17.82A18 18 0 0 0 23.55 16.11"];

export const home = (title: string, more: Partial<Extract<Command, { do: "home" }>> = {}): Command => ({ do: "home", title, ...more });

/** The page's rows, told by the shell. */
export const homeMenu = (rows: HomeRow[], choosePicture: () => void): MenuItem[] => rows.map((r): MenuItem => ({
  title: r.title, on: r.on, off: r.off, indent: r.indent,
  ...(r.under ? { under: r.under.flatMap((g, i) => [...(i ? ["line" as const] : []), ...homeMenu(g, choosePicture)]) }
    : r.action === "choosePicture" ? { pick: choosePicture } : { run: home("act", { url: r.action }) }) }));

/** The search's first button (RiseHomeView.chipMenu). */
export const tabsOrFile = (page: HomeState): MenuItem[] => [
  ...page.tabs.map((t): MenuItem => ({ title: t.title, page: t.url, run: home("tab", { id: t.id }) })), ...(page.tabs.length ? ["line" as const] : []),
  { title: t("Open File…"), glyph: "doc", run: home("openFile") }];

/** The corner button's: the space's rows over the page's. */
export const cornerMenu = (page: HomeState, choosePicture: () => void): MenuItem[] =>
  [...homeMenu(page.corner, choosePicture), ...(page.corner.length ? ["line" as const] : []), ...homeMenu(page.menu, choosePicture)];

/** HomeSiteControl.siteMenu, for a card that was added. */
export function siteMenu(site: HomeSite, page: HomeState): MenuItem[] {
  const shown = page.sites.filter((s) => s.at), at = shown.indexOf(site), url = site.host, add = page.menu.find((r) => r.action === "addWebsite");
  return [
    { title: t("Open in New Tab"), run: home("site", { url, on: true }) }, { title: t("Copy Link"), run: home("copySite", { url }) }, "line",
    { title: t("Edit…"), run: home("editSite", { url }) },
    { title: t("Move Left"), off: at <= 0, run: home("moveSite", { url, n: -1 }) }, { title: t("Move Right"), off: at < 0 || at === shown.length - 1, run: home("moveSite", { url, n: 1 }) }, "line",
    { title: t("Remove “%@”", site.title), run: home("removeSite", { url }) },
    ...(add && !add.off ? ["line" as const, { title: t("Add Website…"), run: home("act", { url: "addWebsite" }) } as MenuItem] : []),
  ];
}

/** HomeSites.dropIndex and moving: the hosts with `host` where its middle, `x`, is nearest. */
export function landed(host: string, x: number, shown: HomeSite[]): string[] {
  const middles = shown.map((s) => s.at![0]! + s.at![2]! / 2);
  const to = middles.reduce((best, m, i) => (Math.abs(m - x) < Math.abs(middles[best]! - x) ? i : best), 0);
  const rest = shown.map((s) => s.host).filter((h) => h !== host);
  return [...rest.slice(0, to), host, ...rest.slice(to)];
}

type Rgb = [number, number, number];
const css = (c: Rgb, alpha = 1) => `rgb(${c.map(Math.round).join(" ")} / ${alpha})`;
const read = (hex: string): Rgb => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16)) as Rgb;
const mix = (a: Rgb, b: Rgb, t: number) => a.map((v, i) => v * (1 - t) + b[i]! * t) as Rgb;
/** The mark's ribbons, each from and to its angle on the circle, the blue last and on top. */
const ribbons: { colour: Rgb; from: number; to: number }[] = [
  { colour: read("#f6c34a"), from: 52, to: 120 }, { colour: read("#4fbe7e"), from: 114, to: 184 }, { colour: read("#f0574f"), from: 178, to: 248 }, { colour: read("#3f6df5"), from: 242, to: 308 },
];

/** HomeBackgroundArt.draw over `w` × `h`; `grain`: the sand texture, once it is loaded. */
export function draw(kind: string, colors: string[], pen: CanvasRenderingContext2D, w: number, h: number, grain?: CanvasImageSource) {
  const ground = (stops: Rgb[], x: number) => {
    const g = pen.createLinearGradient(0, 0, x, h);
    stops.forEach((c, i) => g.addColorStop(i / Math.max(1, stops.length - 1), css(c)));
    pen.fillStyle = g;
    pen.fillRect(0, 0, w, h);
  };
  const texture = (alpha: number, blend: GlobalCompositeOperation) => {
    const tile = grain && pen.createPattern(grain, "repeat");
    if (!tile) return;
    tile.setTransform(new DOMMatrix().scale(0.5)); // 192 px for 96
    pen.save();
    Object.assign(pen, { globalAlpha: alpha, globalCompositeOperation: blend, fillStyle: tile });
    pen.fillRect(0, 0, w, h);
    pen.restore();
  };
  const c = (of: Rgb[], alpha: number, glow = false) => {
    const r = Math.min(h * 0.26, w * 0.2);
    pen.save();
    Object.assign(pen, { lineCap: "round", lineWidth: r * 0.6 });
    ribbons.forEach(({ from, to }, i) => {
      pen.beginPath();
      pen.arc(w - r * 0.15, h - r * 0.3, r, (from * Math.PI) / 180, (to * Math.PI) / 180);
      // A shadow's blur doesn't follow the canvas's scale.
      if (glow) Object.assign(pen, { shadowBlur: r * 0.5 * pen.getTransform().a, shadowColor: css(of[i]!, 0.9) });
      pen.strokeStyle = css(of[i]!, alpha);
      pen.stroke();
    });
    pen.restore();
  };
  const sand = () => { ground([read("#f2e3c4"), read("#e8d3aa")], w); texture(0.11, "multiply"); };
  if (kind === "sand") sand();
  else if (kind === "ribbons") { sand(); c(ribbons.map((b) => b.colour), 0.92); }
  else if (kind === "dusk") { ground([read("#12152c"), read("#2a224a"), read("#5e365c")], 0); c(ribbons.map((b) => b.colour), 0.6, true); texture(0.12, "screen"); }
  else if (kind === "spaceColors") {
    const all: Rgb[] = colors.length ? colors.map(read) : [[127.5, 127.5, 127.5]], light = all.map((v) => mix(v, [255, 255, 255], 0.82));
    ground([light[0]!, light.at(-1)!], w);
    texture(0.08, "multiply");
    // One colour on all four: each a step deeper, so the ribbons still read as four.
    c([0, 1, 2, 3].map((i) => (all.length >= 4 ? all[i]! : mix(all[i % all.length]!, [0, 0, 0], i * 0.12))), 0.92);
  }
}

/** HomeBackgroundArt.mean: the mean colour of what `paint` draws over a page of this shape, each channel 0 to 1. */
export function mean(w: number, h: number, paint: (pen: CanvasRenderingContext2D) => void): Rgb | undefined {
  const width = 48, height = Math.max(1, Math.min(96, Math.round((48 * h) / Math.max(1, w))));
  const pen = Object.assign(document.createElement("canvas"), { width, height }).getContext("2d", { willReadFrequently: true });
  if (!pen) return undefined;
  pen.fillStyle = "#fff";
  pen.fillRect(0, 0, width, height);
  pen.scale(width / Math.max(1, w), height / Math.max(1, h));
  paint(pen);
  const px = pen.getImageData(0, 0, width, height).data, sum: Rgb = [0, 0, 0];
  for (let i = 0; i < px.length; i += 4) for (const k of [0, 1, 2] as const) sum[k] += px[i + k]!;
  return sum.map((v) => v / (width * height * 255)) as Rgb;
}

/** HomeBackgroundFiles.copy: a JPEG at most HomeBackground.longestSide on its longest side, in base64. */
export async function pictureOf(file: Blob): Promise<string | undefined> {
  const image = new Image();
  try {
    image.src = await new Promise<string>((done, fail) => { const r = new FileReader(); r.onload = () => done(r.result as string); r.onerror = fail; r.readAsDataURL(file); });
    await image.decode();
    const s = Math.min(1, 6016 / Math.max(image.naturalWidth, image.naturalHeight));
    const canvas = Object.assign(document.createElement("canvas"), { width: Math.max(1, Math.round(image.naturalWidth * s)), height: Math.max(1, Math.round(image.naturalHeight * s)) }), pen = canvas.getContext("2d")!;
    pen.imageSmoothingQuality = "high";
    pen.fillStyle = "#fff";
    pen.fillRect(0, 0, canvas.width, canvas.height);
    pen.drawImage(image, 0, 0, canvas.width, canvas.height);
    return canvas.toDataURL("image/jpeg", 0.9).split(",")[1];
  } catch { return undefined; }
}
