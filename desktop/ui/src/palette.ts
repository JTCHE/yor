import type { Space } from "./host";

/** A space's colours as the interface's variables; `tertiary` and `mark` are Theme.textTertiary and SidebarColors.monoGlyph. */
export const colours = (space: Space) => Object.entries({ ...space.palette, secondary: space.palette.secondaryInk, tertiary: space.palette.dark ? "rgb(255 255 255 / 0.38)" : "rgb(0 0 0 / 0.38)", picked: space.palette.dark ? "rgb(255 255 255 / 0.1)" : "rgb(0 0 0 / 0.1)", boxEdge: space.palette.dark ? "#fff" : "#000", mark: space.palette.dark ? "rgb(255 255 255 / 0.92)" : "rgb(0 0 0 / 0.85)", blank: space.palette.dark ? 0.28 : 0.18, inked: space.palette.dark ? "invert(1)" : "none" })
  .filter(([k]) => !["dark", "ground", "grain", "glass", "secondaryInk"].includes(k)).map(([k, v]) => `--${k}: ${v}`).join("; ");
