import type { AgentsState } from "./host";

/** What marks the sidebar's tabs and spaces an agent works in (AgentMarks.swift), told by App.svelte. */
export const marks = $state<{ faces: ReadonlySet<string>; mark?: string; spaces: Readonly<Record<string, string>> }>({ faces: new Set(), spaces: {} });
let told = "";
export function mark(agents?: AgentsState): void {
  const now = JSON.stringify([agents?.faces ?? [], agents?.mark, agents?.spaces ?? []]);
  if (now === told) return;
  told = now;
  marks.faces = new Set(agents?.faces ?? []);
  marks.mark = agents?.mark;
  marks.spaces = Object.fromEntries((agents?.spaces ?? []).map((s) => [s.id, s.tip]));
}

/** MCPAgentPresence.PageGlow, HeaderOverrideBannerView.height and HeaderOverrideStripView.height. */
export const bannerHeight = 34, stripHeight = 6;
export const bannerOf = (banner?: { small: boolean }): number => (banner ? (banner.small ? stripHeight : bannerHeight) : 0);
/** BrowserHeaders.bannerLayoutTier. */
export const tier = (width: number): number => (width >= 420 ? 0 : width >= 260 ? 1 : 2);
/** MCPAgentPresence.PageGlow's colours round the page, white first; RowGlow has them without the first two, blue first. */
export const dia = ["#ffffff", "#fffade", "#f0a775", "#a869a3", "#865fef", "#4160ff"];
export const around = `conic-gradient(from 200deg, ${[...dia, dia[0]].join(", ")})`;
export const along = `linear-gradient(90deg, ${dia.slice(2).reverse().join(", ")})`;
