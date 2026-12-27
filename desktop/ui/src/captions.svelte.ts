// The window's own buttons as the desktop draws them: on Linux the engine reads them from its theme (system_buttons.cc), with
// their order and which there are. Without any they are Windows' drawings, three of 46 px.
import type { CaptionLook, CaptionsTold } from "./host";

export const desktops = $state<{ told?: CaptionsTold }>({});
const own = 46;

/** The desktop's, or nothing: Windows' drawings. */
export const looks = (maximized: boolean): CaptionLook[] | undefined => {
  const told = desktops.told, all = (maximized ? told?.maximized : undefined) ?? told?.restored;
  return all?.length ? all : undefined;
};
/** What they take of the window's top: the same maximized or not, so that nothing beside them moves. */
export const captionsWidth = (): number => {
  const wide = (all?: CaptionLook[]) => (all ?? []).reduce((sum, b) => sum + b.width, 0);
  return Math.max(wide(desktops.told?.restored), wide(desktops.told?.maximized)) || 3 * own;
};
/** The picture for how one is now: the engine draws those at rest first. */
export function picture(look: CaptionLook, active: boolean, hovered: boolean, pressed: boolean): string {
  const now = active ? look.active : look.away;
  return (pressed ? now.pressed ?? now.hovered : hovered ? now.hovered : undefined) ?? now.normal ?? look.active.normal ?? "";
}
/** Whether an ink is a light one: what it is on is dark. */
export function light(ink: string): boolean {
  const hex = /^#([0-9a-f]{6}|[0-9a-f]{3})/i.exec(ink)?.[1];
  const [r = 0, g = 0, b = 0] = hex ? (hex.length === 3 ? [...hex].map((c) => parseInt(c + c, 16)) : [0, 2, 4].map((i) => parseInt(hex.slice(i, i + 2), 16))) : (ink.match(/[\d.]+/g) ?? []).map(Number);
  return 0.299 * r + 0.587 * g + 0.114 * b > 128;
}
/** The theme's glyphs are made for its own title bar; over a ground of the other kind they are turned over, but for a theme that paints them. */
export const turned = (dark: boolean): boolean => { const ink = desktops.told?.ink; return ink === "dark" ? dark : ink === "light" ? !dark : false; };
