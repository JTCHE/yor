<script lang="ts">
  import type { Snippet } from "svelte";
  import { t } from "./l10n";
  import { order, pieces } from "./mark";
  import type { Row } from "./host";
  import { icons, iconSource } from "./icons.svelte";
  import { toneIn, type Tone } from "./tone";
  import PluginMark from "./PluginMark.svelte";
  // What the page shows or Chromium keeps; the rounded square (SidebarRowLook.BlankFavicon: 14 in 16, corner 3) without one.
  /** `row`: a tab's, which may have an icon of its own. `asks`: one that has none is asked of its site (SiteIconLoader). */
  let { url, row, asks = !!row, of = row?.id, ink, blank }: { url?: string; row?: Pick<Row, "id"> & Partial<Row>; asks?: boolean; /** The row it is on: a group shows its first tab's. */ of?: string; /** In place of the rounded square, without an icon. */ blank?: Snippet; /** A white glyph is drawn by its shape in this, on a ground that would swallow it. */ ink?: string } = $props();
  let failed = $state(false), tone = $state<Tone>();
  const source = $derived(iconSource(url, row));
  function none() {
    failed = true;
    if (asks && url) icons.send({ do: "iconWanted", url, ...(row && { id: row.id }) });
  }
  $effect(() => { void source; failed = false; tone = undefined; });
</script>

{#if row?.icon}
  <img class={{ inked: row.inked }} src="data:image/png;base64,{row.icon}" alt="" width="16" height="16" data-icon="sidebar {of}" />
{:else if row?.liveIcon}<b><PluginMark plugin={row.liveIcon} of={row.id} /></b>
{:else if row?.mark}
  <!-- HomeMark.rowImage: the mark in the row's ink, its foot whole and its arms lighter. -->
  <svg data-icon="sidebar {of}" width="16" height="16" viewBox="4 1 56 61" fill="currentColor" aria-hidden="true">
    {#each order as i (i)}<path d={pieces[i]} fill-opacity={[1, 0.76, 0.58][i]} />{/each}</svg>
{:else if row?.easel}
  <!-- SpaceListView.easelGlyph. -->
  <svg data-icon="sidebar {row.id}" width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" role="img" aria-label={t("Easel")}>
    <path d="m9.300 6.700 4.200-4.200a1.100 1.100 0 0 0-1.600-1.600L7.700 5.100l-.5 2.100ZM2 9.500c1.500-2.300 3.600-2.700 3.600-1.200S2.900 11.600 3.900 12.600s3.700-3.200 5-2.700-1.500 2.900-.5 3.500 2.300-.8 3.400-2" /></svg>
{:else if source && !failed && ink && tone === "light"}<i data-icon={of && `sidebar ${of}`} style:background={ink} style:--picture={`url("${source}")`}></i>
{:else if source && !failed}
  <img data-icon={of && `sidebar ${of}`} src={source} alt="" width="16" height="16" class={tone} onload={(e) => (tone = toneIn(e.currentTarget as HTMLImageElement))} onerror={none} />
{:else if blank}{@render blank()}
{:else}
  <span data-icon={of && `sidebar ${of}`}></span>
{/if}

<style>
  img, span, svg, i { width: var(--iconSide, 16px); height: var(--iconSide, 16px); flex: none; }
  /* [SidebarFavicon] */
  img { border-radius: 22%; }
  b { flex: none; color: var(--mark, currentColor); }
  /* SidebarRowLook: a black glyph in a dark space and a white one in a light space take the row's ink. */
  .inked, .dark { filter: var(--darkGlyph, none); }
  .light { filter: var(--lightGlyph, none); }
  i { mask: var(--picture) center / contain no-repeat; }
  span::before { content: ""; display: block; width: 87.5%; height: 87.5%; margin: 6.25%; border-radius: 3px; background: currentColor; opacity: var(--blank, 0.18); }
</style>
