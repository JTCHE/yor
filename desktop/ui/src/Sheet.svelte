<!-- A sheet over a settings pane, 508 × 440: a title and its line, what it lists, and a note under it (LinkHandlersView, InstalledAppsView). -->
<script lang="ts">
  import type { Snippet } from "svelte";
  import { t } from "./l10n";
  import { dim, drop, undim } from "./sheets";

  let { title, subtitle, footer, close, children }: { title: string; subtitle: string; footer?: string; close: () => void; children: Snippet } = $props();
  const focus = (node: HTMLElement): void => { if (!node.contains(document.activeElement)) node.focus(); };
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }} />

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={title} tabindex="-1" {@attach focus}>
    <header><span><b>{title}</b><small>{subtitle}</small></span>
      <button class="close" aria-label={t("Close")} title={t("Close")} onclick={close}><svg width="15" height="15" viewBox="0 0 15 15" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" aria-hidden="true"><path d="m2 2 11 11M13 2 2 13" /></svg></button></header>
    <div class="scroll">{@render children()}</div>
    {#if footer}<footer>{footer}</footer>{/if}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; box-sizing: border-box; width: min(508px, 100% - 32px); height: min(440px, 100% - 32px); padding: 0 24px; border-radius: 10px; outline: 0; font-size: 13px; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  header { display: flex; align-items: center; height: 76px; padding-top: 8px; border-bottom: 1px solid var(--line); }
  .sheet :global(span) { flex: 1; min-width: 0; }
  .sheet :global(:is(b, i, small)) { display: block; font-style: normal; }
  .sheet :global(small) { margin-top: 2px; font-size: 11px; color: var(--dim); }
  .sheet :global(:is(.close, .remove)) { display: grid; place-items: center; width: 32px; height: 32px; padding: 0; color: var(--dim); background: none; box-shadow: none; }
  .scroll { flex: 1; min-height: 0; overflow-y: auto; padding: 20px 0 20px 8px; }
  .scroll :global(.row) { display: flex; align-items: center; gap: 10px; padding-right: 8px; }
  .scroll :global(.row + .row) { margin-top: 10px; }
  .sheet :global(.remove) { width: 20px; height: 20px; }
  .scroll :global(.none) { display: grid; place-content: center; height: 100%; max-width: 300px; margin: 0 auto; font-size: 12px; text-align: center; color: var(--dim); }
  footer { padding: 14px 0; border-top: 1px solid var(--line); font-size: 11px; color: var(--dim); }
</style>
