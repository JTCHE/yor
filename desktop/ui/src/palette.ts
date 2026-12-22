import type { Space } from "./host";

/** A space's colours as the interface's variables. */
export const colours = (space: Space) => Object.entries({ ...space.palette, secondary: space.palette.secondaryInk, blank: space.palette.dark ? 0.28 : 0.18, inked: space.palette.dark ? "invert(1)" : "none" })
  .filter(([k]) => !["dark", "ground", "grain", "secondaryInk"].includes(k)).map(([k, v]) => `--${k}: ${v}`).join("; ");
