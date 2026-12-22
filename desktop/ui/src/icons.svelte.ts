import type { Command, Row } from "./host";

/** DesktopIconTurns: what came since the start, by tab, host and profile; and how a row says it has no icon to show. */
export const icons = $state<{ turns: Record<string, number>; send: (c: Command) => void }>({ turns: {}, send: () => {} });

/** The site's icon, `size` pixels wide: the tab's own page's, else what Chromium keeps (engine/chromium/cra_desktop/page_icons.h). Its
 * address changes as one comes for it, and only then. */
export function iconSource(url: string | undefined, row?: Pick<Row, "id"> & Partial<Row>, size = 32): string | undefined {
  if (!url || !window.craEngine) return undefined;
  let host = "";
  try { host = new URL(url).hostname.replace(/^\[|\]$/g, ""); } catch { return undefined; }
  const of = { ...(row && { tab: row.id }), ...(row?.profile && { profile: row.profile }) };
  const turn = [row?.id, host, row?.profile].map((key) => (key && icons.turns[key]) || 0).join(".");
  return `icon.png?${new URLSearchParams({ ...of, page: url, size: `${size}`, n: turn })}`;
}
