<!-- Library ▸ Easels (LibraryEaselGrid.swift; its measures): Media's tiles, each with a light card and the easel drawn small on it. -->
<script lang="ts">
  import ScrollEdge from "./ScrollEdge.svelte";
  import EaselItem from "./EaselItem.svelte";
  import { look, picture, small } from "./easels";
  import type { Command, EaselTiles } from "./host";
  import { t } from "./l10n";
  import { look as media, overhang, tileSide } from "./media";
  import type { MenuItem } from "./menus";

  let { easels, dark, send, open }: { easels: EaselTiles; dark: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  type Tile = EaselTiles["tiles"][number];
  const G = media.grid;
  let width = $state(304);
  const side = $derived(tileSide(width)), room = $derived(overhang(side));
  /** [EaselThumbnail] The whole easel in 220 points, never larger than it is; then that in the tile's place. */
  function drawing(box: NonNullable<Tile["box"]>) {
    const k = Math.min(1, 220 / Math.max(box.width, box.height, 1)), w = side - 38, h = side - 80;
    const fits = Math.min(w / Math.max(box.width * k, 1), h / Math.max(box.height * k, 1)), scale = k * fits;
    return { scale, stroke: 3 / k, x: (w - box.width * scale) / 2 - box.x * scale, y: (h - box.height * scale) / 2 - box.y * scale };
  }
  const act = (title: "easelOpen" | "easelShare" | "easelDelete", id: string): Command => ({ do: "library", title, id });
  function menu(event: MouseEvent, tile: Tile) {
    event.preventDefault();
    open([{ title: t("Share Easel…"), run: act("easelShare", tile.id) }, "line", { title: t("Delete"), run: act("easelDelete", tile.id) }], event.clientX, event.clientY);
  }
  let list = $state<HTMLElement>();
</script>

<div class="scroll" bind:this={list} bind:clientWidth={width} style:margin-top="{15 - room}px" style:margin-left="-{G.viewportOffset}px">
  <div class="grid" style:padding="{room}px {G.inset}px {G.bottomPadding}px" style:grid-template-columns="{side}px {side}px" style:column-gap="{G.gap}px" style:row-gap="{G.rowGap}px"
    style:--grow={look.tileScale} style:--time="{look.tileSeconds}s" style:--rest={look.tileRest} style:--lit={look.tileHover}>
    {#each easels.tiles as tile (tile.id)}
      {const folder = $derived(`${easels.folder}/${tile.id}`)}
      {const d = $derived(tile.box && drawing(tile.box))}
      <button class="tile" aria-label={tile.title} title={tile.title} style:height="{side}px" onclick={() => send(act("easelOpen", tile.id))} oncontextmenu={(e) => menu(e, tile)}>
        <span class="card"><span class="drawn">
          {#if tile.picture}<img src={small(`${folder}/${tile.picture}`, 440)} alt="" draggable="false" loading="lazy" />
          {:else if d}<span class="sheet" style:transform="translate({d.x}px, {d.y}px) scale({d.scale})">{#each tile.items as item (item.id)}<EaselItem {item} stroke={item.kind === "text" ? 0 : d.stroke} source={(file) => picture(folder, file)} />{/each}</span>{/if}
        </span></span>
        <svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="rgb(224 102 115)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 7.500C4.300 3.500 7.500 2 7.500 4.800c0 3.200-4.600 6.500-2.800 7.900s5.600-7 7.900-6-3.200 5.600-1.400 6.500 3.300-.9 4.700-2.800" /></svg>
        <b>{tile.title}</b>
      </button>
    {/each}
  </div>
</div>
<ScrollEdge {list} {dark} told={easels} />

<style>
  .scroll { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; }
  .grid { display: grid; }
  .tile { position: relative; border-radius: 10px; background: rgb(var(--i) / var(--rest)); transition: background var(--time) ease-out, scale var(--time) ease-out; }
  .tile:hover { z-index: 1; scale: var(--grow); background: rgb(var(--i) / var(--lit)); }
  .card { position: absolute; inset: 9px; box-sizing: border-box; border-radius: 8px; background: rgb(244 244 244); overflow: hidden; }
  .card::after { content: ""; position: absolute; inset: 0; border: 3px solid #fff; border-radius: 8px; }
  .drawn { position: absolute; inset: 10px 10px 52px; overflow: hidden; }
  .drawn img { display: block; width: 100%; height: 100%; object-fit: contain; }
  .sheet { position: absolute; left: 0; top: 0; width: 0; height: 0; transform-origin: 0 0; }
  .tile svg { position: absolute; left: 18px; bottom: 40px; }
  .tile b { position: absolute; left: 18.500px; right: 18.500px; bottom: 21px; height: 17px; font-size: 13px; line-height: 17px; font-weight: 700; text-align: left; color: rgb(31 31 31); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  @media (prefers-reduced-motion: reduce) { .tile { transition: none; } }
</style>
