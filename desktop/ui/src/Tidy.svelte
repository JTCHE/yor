<!-- The line above Today and Tidy on it [DividerRowView, TidyButton, SquiggleLayer]: a broom, its word and a separator before Clear. While the
     tabs are sorted the broom sweeps and the line is a wave that travels left. Timings and sizes are SidebarTidyMetrics' and BroomGlyph's. -->
<script lang="ts" module>
  const period = 12.75, high = 3, mid = high + 2, length = 1200;
  const steps = Array.from({ length: length * 2 }, (_, i) => (i + 1) / 2);
  const wave = `M0 ${mid}` + steps.map((x) => `L${x} ${(mid + high * Math.sin((2 * Math.PI * x) / period)).toFixed(2)}`).join("");
  const bristles = "M0 8.57L2.78 8.57A.38.38 0 0 1 3.13 8.79L3.94 10.59A.68.68 0 0 1 3.33 11.55L2.03 11.55A.13.13 0 0 1 1.91 11.47L1.67 10.89A.12.12 0 0 0 1.45 10.89L1.18 11.48A.13.13 0 0 1 1.06 11.55L-.07 11.55A.13.13 0 0 1-.18 11.47L-.43 10.94A.12.12 0 0 0-.66 10.95L-.83 11.46A.13.13 0 0 1-.95 11.55L-1.85 11.55A.13.13 0 0 1-1.96 11.5L-2.45 10.84A.12.12 0 0 0-2.66 10.85L-2.97 11.48A.13.13 0 0 1-3.09 11.55L-3.33 11.55A.68.68 0 0 1-3.94 10.59L-3.13 8.79A.38.38 0 0 1-2.78 8.57Z";
</script>

<script lang="ts">
  import type { TransitionConfig } from "svelte/transition";
  import { tip } from "./hangs";
  import { t } from "./l10n";
  import { moves } from "./motion";
  let { tidy, press }: { tidy?: "offered" | "running"; press: () => void } = $props();
  const running = $derived(tidy === "running");
  // The straight line comes back once the wave has flattened.
  let waves = $state(false), broom = $state<SVGElement>();
  $effect(() => { if (running) waves = true; });
  function swell(_: Element): TransitionConfig { return { duration: moves() ? 400 : 0, css: (at) => `transform: scaleY(${at})` }; }
  /** Back upright from wherever the sweep is. */
  function settle(): void {
    if (!broom || !moves()) return;
    const now = getComputedStyle(broom).transform;
    broom.animate?.([{ transform: now }, { transform: "none" }], { duration: 250, easing: "ease-out" });
  }
  $effect.pre(() => { if (!running) settle(); });
</script>

<span class="track"><hr class={{ waves }} />{#if running}<span class="wave" transition:swell onoutroend={() => (waves = false)}><svg width={length} height={mid * 2} aria-hidden="true"><path d={wave} /></svg></span>{/if}</span>
{#if tidy}
  <button class={["tidy", { running }]} aria-label={t("Tidy")} aria-disabled={running} {@attach tip(() => ({ text: t("Organize Today Tabs") }))} onclick={() => { if (!running) press(); }}>
    <svg bind:this={broom} width="14" height="14" viewBox="0 0 14 14" fill="currentColor" aria-hidden="true"><g transform="translate(10.2 1.05) rotate(17.4)"><rect x="-.8" width="1.6" height="7.8" rx=".8" /><rect x="-2.95" y="7.02" width="5.9" height="1.2" rx=".6" /><path d={bristles} /></g></svg>{t("Tidy")}
  </button>
{/if}

<style>
  .track { position: relative; display: flex; align-items: center; flex: 1; min-width: 0; height: 10px; }
  hr { flex: 1; height: 1px; margin: 0; border: 0; background: var(--separator); }
  hr.waves { background: none; }
  :global(.line.target) hr { height: 2px; background: var(--ink); }
  .wave { position: absolute; inset: 0; overflow: hidden; }
  .wave svg { display: block; fill: none; stroke: var(--separator); stroke-linecap: round; animation: travel 0.2s linear infinite; }
  @keyframes travel { to { transform: translateX(-12.75px); } }
  .tidy { position: relative; display: flex; align-items: center; gap: 2px; max-width: 0; margin-left: 0; overflow: hidden; font-size: 10px; font-weight: 700; line-height: 14px; white-space: nowrap; color: var(--clear); opacity: 0; visibility: hidden;
          transition: opacity 0.15s ease-out, visibility 0s 0.15s, max-width 0s 0.15s, margin 0s 0.15s, padding 0s 0.15s; }
  .tidy svg { flex: none; transform-origin: 10px 1.8px; overflow: visible; }
  :global(aside:hover) .tidy, .tidy.running { max-width: 200px; margin-left: 6.5px; padding-right: 9px; overflow: visible; opacity: 1; visibility: visible; transition: opacity 0.15s ease-out; }
  .tidy::after { content: ""; position: absolute; right: 0; top: 0.75px; width: 0.5px; height: 12.5px; background: var(--separator); }
  .tidy:hover, .tidy.running { color: var(--ink); }
  .tidy:active:not(.running) { color: color-mix(in srgb, var(--ink) 82%, transparent); }
  .tidy.running svg { animation: sweep 0.9s infinite; }
  @keyframes sweep {
    0% { transform: rotate(0); animation-timing-function: ease-out; }
    22% { transform: rotate(31deg); animation-timing-function: linear; }
    39% { transform: rotate(31deg); animation-timing-function: ease-in-out; }
    72% { transform: rotate(-7deg); animation-timing-function: ease-in-out; }
    100% { transform: rotate(0); }
  }
  @media (prefers-reduced-motion: reduce) { .wave svg, .tidy.running svg { animation: none; } }
</style>
