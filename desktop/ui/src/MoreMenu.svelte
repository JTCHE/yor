<script lang="ts" module>
  /** [SidebarMoreMenu] */
  export const size = { width: 200, row: 40, inset: 8, arrow: [12, 6], gap: 10, icon: 27.5, title: 50.5, keys: 21 } as const;
</script>
<script lang="ts">
  // What a narrow sidebar's ••• opens (SidebarMorePanel): the buttons that have no room there, under it.
  import BarGlyph from "./BarGlyph.svelte";
  import type { Command, Palette } from "./host";
  import { t } from "./l10n";
  let { middle, bottom, developer = false, page, right = false, tones, keys = {}, width, send, close }: {
    /** The button's. */ middle: number; bottom: number; /** The page is a Developer Mode site's. */ developer?: boolean; /** There is one to reload. */ page: boolean; /** The sidebar is at the right. */ right?: boolean;
    tones?: Palette["menu"]; keys?: Record<string, string>; width: number; send: (c: Command) => void; close: () => void;
  } = $props();
  // [SidebarMoreMenu.rows]
  const rows = $derived([["reload", t("Reload"), !page], ...(developer ? [["hardReload", t("Force Reload"), !page], ["clearCookies", t("Clear Cookies"), !page]] as const : []), ["toggleSidebar", t("Toggle Sidebar"), false]] as [id: string, title: string, off: boolean][]);
  /** The first that can act is lit as it opens; then the pointer's, and none beside them. */
  // svelte-ignore state_referenced_locally
  let lit = $state<number | undefined>(rows.findIndex((r) => !r[2]));
  /** Wider than the Mac's when a name and its keys, in words here, need it. */
  let wide = $state<number>(size.width);
  function open(node: HTMLElement): void {
    wide = Math.max(size.width, ...[...node.querySelectorAll("button")].map((b) => Math.ceil(size.title + (b.querySelector(".name")?.clientWidth ?? 0) + 14 + (b.querySelector("kbd")?.clientWidth ?? 0) + size.keys)));
    node.focus({ preventScroll: true });
  }
  const left = $derived(Math.max(6, Math.min(Math.round(middle - wide / 2), width - wide - 6)));
  const run = (id: string) => { close(); send({ do: "perform", title: id }); };
</script>

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }} oncontextmenu={(e) => { e.preventDefault(); if (e.target === e.currentTarget) close(); }}>
  <div class="overflowed" role="menu" tabindex="-1" aria-label={t("More options")} {@attach open} onpointerleave={() => (lit = undefined)}
    onkeydown={(e) => {
      const by = { ArrowDown: 1, ArrowUp: -1 }[e.key], can = rows.flatMap((r, i) => (r[2] ? [] : [i]));
      if (e.key === "Escape") close(); else if (by) lit = can[(can.indexOf(lit ?? -1) + (lit === undefined && by < 0 ? 0 : by) + can.length) % can.length]; else if (e.key === "Enter" && lit !== undefined) run(rows[lit]![0]); else return;
      e.preventDefault(); e.stopPropagation();
    }}
    style:left="{left}px" style:top="{bottom + size.gap + size.arrow[1]}px" style:width="{wide}px" style:padding="{size.inset}px" style:--fill={tones?.fill} style:--over={tones?.hover} style:--keys={tones?.shortcut} style:--off={tones?.disabled} style:--ink={tones?.ink}>
    <svg class="tail" width={size.arrow[0]} height={size.arrow[1] + 0.5} style:left="{middle - left - size.arrow[0] / 2}px" style:top="{-size.arrow[1]}px" aria-hidden="true"><path d="M0 6.500 6 0l6 6.500Z" fill="var(--fill)" /></svg>
    {#each rows as [id, title, off], i (id)}
      <button role="menuitem" class={{ lit: i === lit }} style:height="{size.row}px" disabled={off} onpointermove={() => (lit = i)} onclick={() => run(id)}>
        <span class={["glyph", { mirrored: right && id === "toggleSidebar" }]} style:left="{size.icon - size.inset}px">{#if id === "toggleSidebar"}<BarGlyph name="sidebar" size={15} />{:else if id === "reload"}<BarGlyph name="reload" size={15} />{:else}<svg width="17" height="17" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            {#if id === "hardReload"}<path d="M13.600 9.100A5.450 5.450 0 1 1 8.200 3.750L10.600 3.950M7.850 1.250 10.850 4.100 7.850 7M10.850 1.250 13.850 4.100 10.850 7" />{:else}<path d="M2.700 6.900A5.450 5.450 0 0 1 12.700 5.200M13.300 9.100A5.450 5.450 0 0 1 3.300 10.800M12.900 2.400V5.400H9.900M3.100 13.600V10.600H6.100" />{/if}</svg>{/if}</span>
        <span class="name" style:left="{size.title - size.inset}px">{title}</span>{#if keys[id]}<kbd style:right="{size.keys - size.inset}px">{keys[id]}</kbd>{/if}</button>
    {/each}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .overflowed { position: absolute; box-sizing: border-box; border-radius: 12px; outline: 0; font-size: 13px; color: var(--ink); background: var(--fill); filter: drop-shadow(0 8px 13px rgb(0 0 0 / 0.45)); }
  .tail { position: absolute; }
  button { position: relative; display: block; width: 100%; border-radius: 8px; color: inherit; }
  button.lit:not(:disabled) { background: var(--over); }
  button > * { position: absolute; top: 50%; translate: 0 -50%; white-space: nowrap; }
  .glyph { display: grid; place-items: center; translate: -50% -50%; }
  .mirrored { scale: -1 1; }
  .name { font-weight: 600; }
  kbd { font: inherit; color: var(--keys); }
  button:disabled, button:disabled kbd { color: var(--off); }
</style>
