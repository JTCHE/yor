import type { Space } from "./host";

/** One-colour icons in the ink of a dark or a light ground: white at 92 %, black at 85 %. */
export const glyphs = (dark: boolean) => ({ darkGlyph: dark ? "brightness(0) invert(1) opacity(0.92)" : "none", lightGlyph: dark ? "none" : "brightness(0) opacity(0.85)" });

/** A space's colours as the interface's variables; `tertiary` and `mark` are Theme.textTertiary and SidebarColors.monoGlyph. */
export const colours = (space: Space) => Object.entries({ ...space.palette, secondary: space.palette.secondaryInk, tertiary: space.palette.dark ? "rgb(255 255 255 / 0.38)" : "rgb(0 0 0 / 0.38)", picked: space.palette.dark ? "rgb(255 255 255 / 0.1)" : "rgb(0 0 0 / 0.1)", boxEdge: space.palette.dark ? "#fff" : "#000", mark: space.palette.dark ? "rgb(255 255 255 / 0.92)" : "rgb(0 0 0 / 0.85)", blank: space.palette.dark ? 0.28 : 0.18, ...glyphs(space.palette.dark) })
  .filter(([k]) => !["dark", "ground", "grain", "glass", "secondaryInk"].includes(k)).map(([k, v]) => `--${k}: ${v}`).join("; ");
