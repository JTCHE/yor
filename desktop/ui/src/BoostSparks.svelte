<!-- A Boost's twinkle (NSView.addBoostSparks) about the middle of what holds it; with `button`, the address field's glyph while
     a Boost is on: the squircle filled, its sliders cut out. -->
<script lang="ts">
  import { look, sparkFrames, squircle, star } from "./boosts";
  import { moves } from "./motion";
  let { button = false, spread = 1 }: { button?: boolean; spread?: number } = $props();
  const twinkle = (i: number) => (node: SVGElement) => { if (!moves()) return; const a = node.animate(sparkFrames(i), { duration: look.sparkPeriod * 1000, iterations: Infinity }); return () => a.cancel(); };
  const mask = $props.id();
</script>

<svg class="sparks" width="18" height="18" viewBox="0 0 18 18" fill="currentColor" aria-hidden="true">
  {#if button}
    <mask id={mask}><rect width="18" height="18" fill="#fff" /><g fill="none" stroke="#000" stroke-width="1.250" stroke-linecap="round">
      <path d="M5.500 6.900h3.405M11.595 6.900h.905M5.500 11.100h.905M9.095 11.100h3.405" /><circle cx="10.250" cy="6.900" r="1.220" stroke-width="1" /><circle cx="7.750" cy="11.100" r="1.220" stroke-width="1" />
    </g></mask>
    <path d={squircle} mask="url(#{mask})" />
  {/if}
  {#if moves()}{#each look.sparks as s, i (i)}<g transform="translate({9 + (s.x - 9) * spread} {9 + (s.y - 9) * spread})"><path class="star" d={star(s.radius)} {@attach twinkle(i)} /></g>{/each}{/if}
</svg>

<style>
  svg { overflow: visible; }
  .star { transform: scale(0); transform-origin: 0 0; }
</style>
