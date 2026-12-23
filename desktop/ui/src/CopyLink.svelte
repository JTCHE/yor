<!-- [playCopyCheck] the link of an address that a click copies: it gives way to a checkmark, which draws itself, stays a second and goes. -->
<script lang="ts">
  import BarGlyph from "./BarGlyph.svelte";
  import { checkPoints, checkSpring } from "./copyCheck";
  /** `n`: how many times it was clicked; `glyph`: the link's size, in the Mac's points; `drawn`: and as BarGlyph takes it. */
  let { n, glyph = 14, drawn }: { n: number; glyph?: number; drawn?: number } = $props();
  const side = $derived(glyph * 0.83);
</script>

{#key n}<span class={{ played: n }} style:--spring={checkSpring}><b><BarGlyph name="link" size={drawn} /></b>
  {#if n}<svg width={side * 2} height={side * 2} viewBox="{-side} {-side} {side * 2} {side * 2}" fill="none" stroke="currentColor" stroke-width={side * 0.15} stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path pathLength="1" d={checkPoints(glyph)} /></svg>{/if}</span>{/key}

<style>
  span { display: grid; place-items: center; }
  span > * { grid-area: 1 / 1; display: grid; }
  svg { pointer-events: none; }
  .played b { animation: out 0.11s ease-in, off 1.14s 0.11s, back 0.06s 1.25s linear backwards, spring 0.6s 1.25s var(--spring) backwards; }
  .played svg { opacity: 0; animation: show 0.21s 0.17s ease-out, stay 0.87s 0.38s, hide 0.06s 1.25s linear; }
  .played path { stroke-dasharray: 1 2; animation: draw 0.15s 0.17s ease-out backwards, undraw 0.16s 1.1s ease-in-out forwards; }
  @keyframes out { to { opacity: 0; scale: 0.3; } }
  @keyframes off { from, to { opacity: 0; } }
  @keyframes back { from { opacity: 0; } }
  @keyframes spring { from { scale: 0.5; } }
  @keyframes show { from { opacity: 0; } to { opacity: 1; } }
  @keyframes stay { from, to { opacity: 1; } }
  @keyframes hide { from { opacity: 1; } }
  @keyframes draw { from { stroke-dashoffset: 1; } }
  @keyframes undraw { to { stroke-dashoffset: 0.7; } }
  @media (prefers-reduced-motion: reduce) { .played b { animation: out-still 0.11s, off 1.14s 0.11s, back 0.06s 1.25s linear backwards; } .played path { animation: none; } }
  @keyframes out-still { to { opacity: 0; } }
</style>
