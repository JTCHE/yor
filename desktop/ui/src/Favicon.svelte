<script lang="ts">
  import { t } from "./l10n";
  import { segments } from "./home";
  import type { Row } from "./host";
  import { icons, iconSource } from "./icons.svelte";
  import PluginMark from "./PluginMark.svelte";
  // What the page shows or Chromium keeps; the rounded square (SidebarRowLook.BlankFavicon: 14 in 16, corner 3) without one.
  /** `row`: a tab's, which may have an icon of its own. `asks`: one that has none is asked of its site (SiteIconLoader). */
  let { url, row, asks = !!row, of = row?.id }: { url?: string; row?: Pick<Row, "id"> & Partial<Row>; asks?: boolean; /** The row it is on: a group shows its first tab's. */ of?: string } = $props();
  let failed = $state(false);
  const source = $derived(iconSource(url, row));
  function none() {
    failed = true;
    if (asks && url) icons.send({ do: "iconWanted", url, ...(row && { id: row.id }) });
  }
  $effect(() => { void source; failed = false; });
</script>

{#if row?.icon}
  <img class={{ inked: row.inked }} src="data:image/png;base64,{row.icon}" alt="" width="16" height="16" data-icon="sidebar {of}" />
{:else if row?.liveIcon}<b><PluginMark plugin={row.liveIcon} of={row.id} /></b>
{:else if row?.mark}
  <!-- HomeMark.rowImage: the Cra mark, its segments one over the other. -->
  <svg data-icon="sidebar {of}" width="16" height="16" viewBox="4.5 7.5 48 48" fill="none" stroke="currentColor" stroke-width="12" stroke-linecap="round" aria-hidden="true">
    {#each [3, 2, 1, 0] as i (i)}<path d={segments[i]} stroke-opacity={[1, 0.8, 0.64, 0.5][i]} />{/each}</svg>
{:else if row?.easel}
  <!-- SpaceListView.easelGlyph. -->
  <svg data-icon="sidebar {row.id}" width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" role="img" aria-label={t("Easel")}>
    <path d="m9.300 6.700 4.200-4.200a1.100 1.100 0 0 0-1.600-1.600L7.700 5.100l-.5 2.100ZM2 9.500c1.500-2.300 3.600-2.700 3.600-1.200S2.900 11.600 3.900 12.600s3.700-3.200 5-2.700-1.500 2.900-.5 3.500 2.300-.8 3.400-2" /></svg>
{:else if source && !failed}
  <img data-icon={of && `sidebar ${of}`} src={source} alt="" width="16" height="16" onerror={none} />
{:else}
  <span data-icon={of && `sidebar ${of}`}></span>
{/if}

<style>
  img, span, svg { width: var(--iconSide, 16px); height: var(--iconSide, 16px); flex: none; }
  b { flex: none; color: var(--mark, currentColor); }
  .inked { filter: var(--inked, none); }
  span::before { content: ""; display: block; width: 87.5%; height: 87.5%; margin: 6.25%; border-radius: 3px; background: currentColor; opacity: var(--blank, 0.18); }
</style>
