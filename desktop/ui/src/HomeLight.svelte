<!-- The light of the home page's first time on a tab, under its mark and its bar (HomePowerUp.swift). -->
<script lang="ts">
  import { untrack } from "svelte";
  import { haloInset, light } from "./homeLight";
  let { colours, dark, bar }: { colours: string[]; dark: boolean; /** The bar at rest: x, y, width, height. */ bar: number[] } = $props();
  let page = $state<HTMLCanvasElement>(), round = $state<HTMLCanvasElement>(), over = $state(false);
  // Once, as it was when it came: whatever the shell says meanwhile, a canvas that gave its light back has no other.
  $effect(() => { if (page && round) return untrack(() => light(page!, round!, [...colours], dark, () => (over = true))); });
</script>

{#if !over}
  <canvas data-light bind:this={page}></canvas>
  <canvas bind:this={round} style:left="{bar[0]! - haloInset}px" style:top="{bar[1]! - haloInset}px" style:width="{bar[2]! + 2 * haloInset}px" style:height="{bar[3]! + 2 * haloInset}px"></canvas>
{/if}

<style>
  canvas { position: absolute; pointer-events: none; }
  [data-light] { inset: 0; width: 100%; height: 100%; border-radius: inherit; }
</style>
