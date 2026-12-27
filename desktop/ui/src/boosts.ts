// Boosts' shapes and menus (BoostEditor, ZapShelf, BoostSparks, SiteControlsGlyph), whose numbers CraCore writes in
// boosts.json (DesktopBoosts).
import { lookup, t } from "./l10n";
import look from "./boosts.json";
import type { BoostEditorState, BoostPick, BoostRow, Command } from "./host";
import type { MenuItem } from "./menus";

export { look };
export const ease = `cubic-bezier(${look.ease.join(", ")})`;
export const boost = (title: string, more: { id?: string; url?: string; n?: number; x?: number; y?: number; on?: boolean } = {}): Command => ({ do: "boost", title, ...more });

/** The clockwise arc between the wheel's handles, from the big one, about (0, 0). */
export function arc(big: number[], sweep: number): string {
  const [x, y] = big as [number, number], r = Math.hypot(x, y), end = Math.atan2(y, x) + sweep;
  return `M${x} ${y}A${r} ${r} 0 ${sweep > Math.PI ? 1 : 0} 1 ${Math.cos(end) * r} ${Math.sin(end) * r}`;
}

/** BoostSparks.star */
export function star(radius: number): string {
  const p = 0.18 * radius, at = [[0, -radius], [radius, 0], [0, radius], [-radius, 0]] as const;
  return `M0 ${-radius}` + at.map((_, i) => { const a = at[i]!, b = at[(i + 1) % 4]!; return `Q${(Math.sign(a[0] + b[0]) * p).toFixed(3)} ${(Math.sign(a[1] + b[1]) * p).toFixed(3)} ${b[0]} ${b[1]}`; }).join("") + "Z";
}
/** BoostSparks.scales and rotation, `t` seconds in: how the spark `i` stands. */
export function sparkAt(i: number, t: number): { scale: number; turn: number } {
  const s = look.sparks[i]!, p = (t - s.start) / s.life;
  return { scale: p > 0 && p < 1 ? Math.sqrt(Math.sin(Math.PI * p)) : 0, turn: Math.min(t / 1.4, 1) * 90 };
}
export const sparkFrames = (i: number): Keyframe[] => Array.from({ length: 121 }, (_, k) => { const { scale, turn } = sparkAt(i, (k / 120) * look.sparkPeriod); return { transform: `rotate(${turn}deg) scale(${scale})` }; });

/** SiteControlsGlyph.filledOutline's squircle in its 18 pt box, to the outside of its stroke. */
export const squircle = "M" + Array.from({ length: 72 }, (_, i) => {
  const t = (i / 72) * 2 * Math.PI, at = (v: number) => (9 + 7.95 * Math.sign(v) * Math.sqrt(Math.abs(v))).toFixed(2);
  return `${at(Math.cos(t))} ${at(Math.sin(t))}`;
}).join("L") + "Z";

/** The editor's name (BoostEditorView.boostHeader). */
export const boostMenu = (b: BoostEditorState): MenuItem[] => [
  { title: t("Rename this Boost…"), run: boost("askRename") }, { title: t("Shuffle"), run: boost("shuffle") }, { title: t("Reset all Edits"), run: boost("reset") }, { title: t("Delete this Boost"), run: boost("askDelete") }, "line",
  { title: t("Share Boost…"), off: !b.canShare, run: boost("share") }, { title: t("All Boosts…"), run: boost("all") },
];
export const sizeMenu: MenuItem[] = look.sizes.map((s, n) => ({ title: lookup(s.title), run: boost("size", { n }) }));
export const caseMenu: MenuItem[] = look.cases.map((title, n) => ({ title: lookup(title), run: boost("case", { n }) }));
/** A Library row's; `rename`: in its place. */
export const boostRowMenu = (b: BoostRow, rename: () => void): MenuItem[] => b.builtIn ? [{ title: b.on ? t("Turn Off") : t("Turn On"), run: boost("toggle", { id: b.id }) }] : [
  // Edit is what a click on the row does (Discussion #2358).
  { title: t("Edit Boost…"), run: boost("visit", { id: b.id }) }, { title: t("Rename"), pick: rename }, { title: t("Share Boost…"), off: !b.canShare, run: boost("share", { id: b.id }) }, { title: t("Delete"), run: boost("delete", { id: b.id }) },
];
export const pickMenu = (pick: BoostPick): MenuItem[] => pick.rows.map((r) => ({ title: r.title, off: r.off, run: boost("picked", { url: r.action }) }));
