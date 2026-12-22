// Library ▸ Media's places: MediaGridMetrics, MediaTile and MediaPreview, whose numbers CraCore writes in media.json
// (DesktopMedia). Points from the top left.
import { t } from "./l10n";
import look from "./media.json";
import type { MediaFile, MediaMenuRow, MediaState } from "./host";
import type { MenuItem } from "./menus";

export { look };
const { grid: G, preview: P } = look;
export interface Size { w: number; h: number }
export interface Box extends Size { x: number; y: number }

/** A picture, drawn small by the engine from the file itself: `size` pixels at most. */
export const thumbnail = (file: Pick<MediaFile, "path" | "stamp">, side = G.tile) => `./media/thumb.png?size=${2 * side}&t=${file.stamp}&path=${encodeURIComponent(file.path)}`;
/** The file as it is; the engine's own scheme, which reads only the folders ticked. */
export const whole = (file: MediaFile) => `cra-media:file?t=${file.stamp}&path=${encodeURIComponent(file.path)}`;
/** The system's icon for a file. The engine reads a program for its own; one in a cloud's care (`cloud`) would be brought down for that, and has its kind's: that of a name which is nowhere. */
export const icon = (file: { path?: string; cloud?: boolean }) => {
  const path = file.path ?? "", name = path.slice(path.lastIndexOf("/") + 1), dot = name.lastIndexOf(".");
  return `chrome://fileicon/?path=${encodeURIComponent(file.cloud ? "cloud" + (dot > 0 ? name.slice(dot) : "") : path)}&scale=2x&iconsize=normal`;
};

/** `size` as large as it goes in `box`, centred, on whole points. [MediaTile.layout, MediaPreview.media] */
export function fitted(size: Size, box: Box): Box {
  if (!(size.w > 0 && size.h > 0 && box.w > 0 && box.h > 0)) return box;
  const scale = Math.min(box.w / size.w, box.h / size.h), w = Math.round(size.w * scale), h = Math.round(size.h * scale);
  return { x: Math.round(box.x + box.w / 2 - w / 2), y: Math.round(box.y + box.h / 2 - h / 2), w, h };
}
/** [MediaGridMetrics.mediaTile] */
export const tileSide = (width: number) => Math.max(60, Math.floor((Math.round(width) - 2 * G.inset - G.gap) / 2));
/** [MediaTile.hoverOverhang] */
export const overhang = (side: number) => Math.ceil((side * (G.hoverScale - 1)) / 2) + 1;
/** The picture in a tile; 4:3 until it is known. */
export const inTile = (side: number, size: Size = { w: 4, h: 3 }) => fitted(size, { x: G.padding, y: G.padding, w: side - 2 * G.padding, h: side - 2 * G.padding });

/** [MediaPreview.panel] */
export function panelIn(w: number, h: number): Box {
  const x = Math.round(w * P.side), y = Math.round(h * P.top);
  return { x, y, w: w - 2 * x, h: h - 2 * y };
}
/** [MediaPreview.media] The picture in the panel, from the panel's corner. */
export const inPanel = (size: Size, panel: Size) => fitted(size, { x: P.inset, y: P.header + P.inset, w: panel.w - 2 * P.inset, h: panel.h - P.header - 2 * P.inset });
/** [MediaPreview.thumbnailTransform] The panel, scaled about its middle, with its picture on the thumbnail. */
export function onto(thumb: Box | undefined, panel: Box, media: Box): string | undefined {
  if (!thumb || !(thumb.w > 0 && thumb.h > 0 && media.w > 0 && media.h > 0)) return undefined;
  const sx = thumb.w / media.w, sy = thumb.h / media.h, mx = panel.x + panel.w / 2, my = panel.y + panel.h / 2;
  const x = thumb.x + thumb.w / 2 - (mx + (panel.x + media.x + media.w / 2 - mx) * sx), y = thumb.y + thumb.h / 2 - (my + (panel.y + media.y + media.h / 2 - my) * sy);
  return `translate(${x}px, ${y}px) scale(${sx}, ${sy})`;
}
const [a, b, c, d] = P.curve as [number, number, number, number];
export const openEase = `cubic-bezier(${a}, ${b}, ${c}, ${d})`, closeEase = `cubic-bezier(0.4, 0, ${c}, ${d})`;

/** MediaMenu: a file's, from its tile and the preview's ⋯. */
export const fileMenu = (file: MediaFile, media: MediaState): MenuItem[] => (file.video ? media.videoMenu : media.pictureMenu)
  .flatMap((group: MediaMenuRow[], i) => [...(i ? ["line" as const] : []), ...group.map((m): MenuItem => ({ title: m.title, run: { do: "library", title: m.action, url: file.path } }))]);
/** The rail's Media button (LibraryView.mediaFoldersMenu). */
export const foldersMenu = (media: MediaState): MenuItem[] => [
  { title: t("Show media"), note: true }, ...media.folders.map((f): MenuItem => ({ title: f.title, on: f.on, run: { do: "library", title: "mediaFolder", url: f.id } })),
  ...(media.enabled ? ["line" as const, { title: t("Hide Media"), run: { do: "library", title: "mediaOn", on: false } } satisfies MenuItem] : []),
];
