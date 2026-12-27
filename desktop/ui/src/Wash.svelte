<!-- [NowPlayingFillView.updateArtworkGradient] The cover's own colours behind an open player, strongest near the cover: the cover
     drawn 2 × 2, spread from one's middle to the other's. -->
<script lang="ts">
  import { mixes, palettes } from "./picture";
  let { src, dark }: { src: string; dark: boolean } = $props();
  $effect(() => { void mixes(src); });
  const mixed = $derived(palettes.get(src));
</script>

{#if mixed}<i style:background-image='url("{mixed}")' style:opacity={dark ? 0.28 : 0.34}></i>{/if}

<style>
  i { position: absolute; inset: 0; pointer-events: none; background: center / 200% 200%; mask: radial-gradient(72% 76% at 32% 40%, #000, rgb(0 0 0 / 0.85), rgb(0 0 0 / 0.24)); }
</style>
