<!-- The "+" at the sidebar's edge as a swipe goes on past the last space [NewSpacePlusView, NewSpaceSwipe]: its ring fills
     with the pull, and once it is full letting go makes a space. -->
<script lang="ts">
  import type { Pager } from "./pager.svelte";
  import { newSpace as n, plus } from "./swipe";
  let { pager, dark }: { pager: Pager; dark: boolean } = $props();
  const at = $derived(plus(pager.shown, pager.pull));
  const r = n.disc / 2 - n.ring / 2, round = 2 * Math.PI * r, arm = n.glyph / 2, mid = n.disc / 2;
</script>

<div class={["plus", { dark, leaves: pager.leaves }]} style:width="{n.strip}px" aria-hidden="true">
  <i style:left="{at.bulge}px" style:width="{2 * n.strip}px" style:opacity={at.wash}></i>
  <svg class={{ full: at.full }} width={n.disc} height={n.disc} viewBox="0 0 {n.disc} {n.disc}" style:left="{at.x}px" style:opacity={at.alpha} fill="none">
    <circle class="back" cx={mid} cy={mid} r={mid} />
    <!-- It starts at the top and goes round the other way; full, its line grows in to the middle. -->
    <circle class="ring" cx={mid} cy={mid} {r} stroke-dasharray={round} stroke-dashoffset={round * (1 - at.ring)} transform="rotate(-90 {mid} {mid}) scale(1 -1) translate(0 {-n.disc})" />
    {#if at.full}<circle class="fill" cx={mid} cy={mid} r={mid} />{/if}
    <path d="M{mid - arm} {mid}H{mid + arm}M{mid} {mid - arm}V{mid + arm}" stroke-width={n.stroke} stroke-linecap="round" />
  </svg>
</div>

<style>
  .plus { --accent: color(display-p3 0.153 0.008 0.761); --back: rgb(255 255 255 / 0.22); --plus: var(--accent); --turned: #fff; position: absolute; z-index: 1; inset: 0 0 0 auto; overflow: hidden; pointer-events: none; }
  .dark { --accent: rgb(255 255 255 / 0.93); --back: rgb(0 0 0 / 0.22); --plus: rgb(255 255 255 / 0.8); --turned: rgb(0 0 0 / 0.68); }
  i { position: absolute; inset-block: 0; background: radial-gradient(closest-side, color-mix(in srgb, var(--ink) 22%, transparent), transparent); }
  svg { position: absolute; top: calc(50% - 15px); overflow: visible; filter: drop-shadow(0 1.5px 3px rgb(0 0 0 / 0.2)); }
  .back { fill: var(--back); }
  .ring { stroke: var(--accent); stroke-width: 2.5; stroke-linecap: round; }
  .fill { fill: var(--accent); transform-origin: center; animation: closes 0.2s; }
  path { stroke: var(--plus); }
  .full { animation: pop 0.2s; }
  .full path { stroke: var(--turned); animation: comes 0.2s ease-in; }
  .leaves { animation: leaves 0.1s ease-in forwards; }
  @keyframes pop { 50% { scale: 1.14; } }
  @keyframes closes { from { opacity: 0; } }
  @keyframes comes { from { opacity: 0; } }
  @keyframes leaves { to { translate: 100%; } }
  @media (prefers-reduced-motion: reduce) { .full, .full path, .fill { animation: none; } }
</style>
