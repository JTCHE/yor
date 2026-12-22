<!-- An extension's side panel (ExtensionSidePanelCard): its icon, name and close button at the top of a card, or above it as in Dia
     (Settings ▸ Extensions ▸ Side panels). The engine lays the panel's page over `body`. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, SidePanelState } from "./host";
  import { header, limits } from "./sidePanel";

  let { panel, above, width, gap, most, right, send, body = $bindable() }: { panel: SidePanelState; above: boolean; width: number; gap: number; most: number; right: boolean; send: (c: Command) => void; body?: HTMLElement } = $props();
  const look = $derived(header(above));
  const keep = (to: number) => send({ do: "sidePanel", title: "width", x: Math.max(limits.minimum, Math.min(limits.maximum, most, to)) });

  function resize(event: PointerEvent) {
    const handle = event.currentTarget as HTMLElement, from = event.clientX, was = width;
    handle.setPointerCapture(event.pointerId);
    let last = was;
    handle.onpointermove = (e) => { const to = Math.round(was + from - e.clientX); if (to !== last) keep(last = to); };
    handle.onpointerup = handle.onpointercancel = () => { handle.onpointermove = handle.onpointerup = handle.onpointercancel = null; };
  }
</script>

<aside class={["panel", { above }]} aria-label={panel.name} style:width="{width}px" style:margin-left="calc({gap}px - {right ? "0px" : "var(--contentInset)"})" data-control>
  <div class="edge" role="separator" aria-orientation="vertical" aria-label={t("Resize Side Panel")} aria-valuenow={width} tabindex="-1" style:left="{-gap}px" style:width="{gap}px" onpointerdown={resize}></div>
  <header style:height="{look.height}px">
    {#if panel.icon}<img src="data:image/png;base64,{panel.icon}" alt="" width="16" height="16" />
    {:else}<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" aria-hidden="true"><path d="M2.500 5.500h3a1.700 1.700 0 1 1 3.200 0h3v3a1.700 1.700 0 1 1 0 3.200v2h-9.200z" /></svg>{/if}
    <b style:margin-left="{look.gap}px" style:font-weight={look.weight}>{panel.name}</b>
    <button style:margin-right="{look.trailing}px" style:opacity={look.alpha} aria-label={t("Close Side Panel")} title={t("Close Side Panel")} onclick={() => send({ do: "sidePanel", title: "shut", url: panel.key })}>
      <svg width={look.glyph} height={look.glyph} viewBox="0 0 11 11" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" aria-hidden="true"><path d="M1.500 1.500l8 8M9.500 1.500l-8 8" /></svg></button>
  </header>
  <div class="page" bind:this={body}></div>
</aside>

<style>
  .panel { --card: light-dark(#fff, #1e1e1e); position: relative; display: flex; flex: none; flex-direction: column; box-sizing: border-box; min-width: 0; margin: var(--pageTop) var(--contentInset) var(--contentInset) 0; border-radius: var(--contentCornerRadius);
    background: var(--card); box-shadow: 0 2px 6px rgb(0 0 0 / 0.25); color: light-dark(rgb(0 0 0 / 0.8), rgb(255 255 255 / 0.85)); }
  .panel.above { background: none; box-shadow: none; color: var(--ink); }
  header { display: flex; flex: none; align-items: center; padding-left: 12px; border-bottom: 1px solid light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); user-select: none; }
  .above header { border: 0; }
  header > * { flex: none; }
  b { flex: 1; min-width: 0; overflow: hidden; font-size: 13px; text-overflow: ellipsis; white-space: nowrap; }
  button { display: grid; place-items: center; width: 26px; height: 26px; margin-left: 8px; border-radius: 6px; }
  button:hover { background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  .page { flex: 1; min-height: 0; border-radius: 0 0 var(--contentCornerRadius) var(--contentCornerRadius); }
  .above .page { border-radius: var(--contentCornerRadius); background: var(--card); box-shadow: 0 2px 6px rgb(0 0 0 / 0.25); }
  .edge { position: absolute; top: 0; bottom: 0; cursor: col-resize; touch-action: none; }
</style>
