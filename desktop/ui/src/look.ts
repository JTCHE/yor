import type { Look } from "./host";

/** What the settings change of look.css, as a style. */
export const variables = (look?: Look) => Object.entries(look?.css ?? {}).map(([name, value]) => `--${name}: ${value}px`).join("; ");

/** [SelectedTabLook] the open tab lit, in a space's own light. */
export function glow(look: Look | undefined, dark: boolean): string {
  const lit = look?.glow?.[dark ? "dark" : "light"];
  return lit ? `--openTab: ${lit.fill}; --litTop: ${lit.top}; --litBottom: ${lit.bottom}; --lit: 0 ${lit.drop}px ${lit.blur}px ${lit.glow}` : "";
}
