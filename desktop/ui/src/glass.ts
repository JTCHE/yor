// The window's ground where the desktop, or the page, shows through it (CraCore's DesktopGlass, the engine's glass.cc).
import type { Command, Palette, WindowTold } from "./host";

/** What `palette`'s ground is in a window told so, and whether it is see-through. */
export function groundOf(palette: Palette, told: WindowTold): { css: string; clear: boolean } {
  const glass = palette.glass, through = told.behind === "blurred" ? glass?.blurred : told.behind === "sharp" ? glass?.sharp : undefined;
  // A window that isn't in front goes flat, as the Mac's.
  if (!told.active) return { css: glass?.resting ?? palette.resting ?? palette.ground, clear: false };
  return through ? { css: through, clear: true } : { css: palette.ground, clear: false };
}

/** Whether what is held over the page is a glass over it: under "Translucent sidebar" alone. */
export const overPage = (palette: Palette, told: WindowTold) => !!told.blurs && !!palette.glass?.sharp;

const panels = new Map<object, { at: number[]; corner: number }>();
/** While `on`, the engine blurs the page behind `node`. */
export function blursPage(on: () => boolean, corner: () => number, send: (c: Command) => void) {
  return (node: HTMLElement) => {
    if (!on()) return;
    const key = {}, round = corner();
    const tell = () => {
      const r = node.getBoundingClientRect(), at = [r.x, r.y, r.width, r.height], was = panels.get(key);
      if (was && was.corner === round && was.at.join() === at.join()) return;
      panels.set(key, { at, corner: round });
      say();
    };
    const say = () => send({ do: "glassPanels", at: [...panels.values()].map((p) => p.at), corners: [...panels.values()].map((p) => p.corner) });
    tell();
    const sized = globalThis.ResizeObserver && new ResizeObserver(tell);
    sized?.observe(node);
    addEventListener("resize", tell);
    return () => { sized?.disconnect(); removeEventListener("resize", tell); panels.delete(key); say(); };
  };
}
