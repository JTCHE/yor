<!-- A split kept as a favorite: its tile is cut into a cell for each pane, with its page's icon [FavoriteTileView]. -->
<script lang="ts">
  import Favicon from "./Favicon.svelte";
  import { cells, cutMask } from "./favorites";
  import type { Row } from "./host";
  let { row }: { row: Row } = $props();
  let node = $state<HTMLElement>(), width = $state(0), height = $state(0);
  const vertical = $derived(!!row.split?.vertical), of = $derived(cells(vertical ? height : width, row.children.length));
  $effect(() => {
    const tile = node?.parentElement;
    if (!tile || !(width && height)) return;
    // What hangs over its corner is not cut off.
    [tile.style.maskImage, tile.style.maskClip] = [cutMask(of, vertical), "no-clip"];
    return () => { tile.style.maskImage = tile.style.maskClip = ""; };
  });
</script>

<span class="cells" bind:this={node} bind:clientWidth={width} bind:clientHeight={height}>
  {#each row.children as pane, i (pane.id)}<span data-pane={pane.id} style={vertical ? `inset: ${of[i]![0]}px 0 auto; height: ${of[i]![1] - of[i]![0]}px` : `inset: 0 auto 0 ${of[i]![0]}px; width: ${of[i]![1] - of[i]![0]}px`}><Favicon url={pane.url} row={pane} /></span>{/each}
</span>

<style>
  .cells { position: absolute; inset: 0; }
  .cells > span { position: absolute; display: grid; place-items: center; }
</style>
