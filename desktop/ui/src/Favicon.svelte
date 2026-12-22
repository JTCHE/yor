<script lang="ts">
  import type { Row } from "./host";
  import PluginMark from "./PluginMark.svelte";
  // Chrome's own favicon service; the rounded square (SidebarRowLook.BlankFavicon: 14 in 16, corner 3) without one.
  /** `row`: a tab's, which may have an icon of its own. */
  let { url, row }: { url?: string; row?: Row } = $props();
  let failed = $state(false);
  const source = $derived(url && window.craEngine ? `chrome://favicon2/?size=16&scaleFactor=2x&pageUrl=${encodeURIComponent(url)}` : undefined);
  $effect(() => { void source; failed = false; });
</script>

{#if row?.icon}
  <img class={{ inked: row.inked }} src="data:image/png;base64,{row.icon}" alt="" width="16" height="16" data-icon="sidebar {row.id}" />
{:else if row?.liveIcon}<b><PluginMark plugin={row.liveIcon} of={row.id} /></b>
{:else if source && !failed}
  <img data-icon={row && `sidebar ${row.id}`} src={source} alt="" width="16" height="16" onerror={() => (failed = true)} />
{:else}
  <span data-icon={row && `sidebar ${row.id}`}></span>
{/if}

<style>
  img, span { width: 16px; height: 16px; flex: none; }
  b { flex: none; color: var(--mark, currentColor); }
  .inked { filter: var(--inked, none); }
  span::before { content: ""; display: block; width: 14px; height: 14px; margin: 1px; border-radius: 3px; background: currentColor; opacity: var(--blank, 0.18); }
</style>
