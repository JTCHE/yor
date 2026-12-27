<!-- The update's card above the sidebar's foot (UpdateBanner.swift): "An update is ready!" with its heart, and "Yor updated!" with its rows. -->
<script lang="ts">
  import { untrack } from "svelte";
  import art from "virtual:art";
  import { t } from "./l10n";
  import type { Command, Palette, ShellState } from "./host";
  import { moves, springAt } from "./motion";
  let { card, palette, send }: { card: NonNullable<ShellState["updateCard"]>; palette: Palette; send: (c: Command) => void } = $props();
  const act = (title: string, url?: string) => send({ do: "update", title, ...(url ? { url } : {}) });
  const glyphs = { whatsNew: "heart", sponsor: "gift", star: "star.bold" } as const;
  const tones = $derived(palette.banner);
  /** [UpdateHeartView] It beats once as the card comes, and on while the pointer is over it: a beat always ends. */
  let beat = $state(1), over = false;
  const next = () => { beat = over ? beat + 1 : 0; };
  const enter = () => { over = true; if (!beat) beat = 2; };
  /** [SparklesView] Across, down, size, and when it starts. */
  const stars = [[100, 23.33, 8, 0], [6, 88, 2.5, 0.5], [42, 12, 2, 0.9], [62, 84, 1.8, 1.3], [24, 10, 1.6, 0.25]] as const;
  /** [UpdatedCard.appear] It pops in a little tilted, and settles: once, for the card is told anew at each change of the window. */
  const pop = (node: HTMLElement): void => {
    if (!untrack(() => card.rows) || !moves()) return;
    const ms = 900, steps = 45;
    node.animate(Array.from({ length: steps + 1 }, (_, i) => { const left = i === steps ? 0 : 1 - springAt([220, 16, 0], (i / steps) * (ms / 1000)); return { transform: `scale(${1 - 0.1 * left}) rotate(${-0.05 * left}rad)` }; }), { duration: ms });
  };
  const heart = "M123.500 229C62 184 0 136 0 72 0 30 28 0 66 0c28 0 48 16 57.500 36C133 16 153 0 181 0c38 0 66 30 66 72 0 64-62 112-123.500 157Z";
</script>

{#key !!card.rows}
<div class={["card", { dark: palette.dark, updated: card.rows }]} style:height={card.rows ? `${102 + Math.max(0, card.rows.length - 2) * 31.7}px` : undefined} data-control role="group" aria-label={card.title}
  style:--title={tones?.title} style:--second={tones?.secondary} style:--third={tones?.tertiary} style:--accent={tones?.accent} style:--icon={tones?.icon} style:--iconOver={tones?.hoverIcon} style:--heart={tones?.heart} style:--tile={tones?.tile}
  onpointerenter={enter} onpointerleave={() => (over = false)} {@attach pop}>
  {#if card.rows}
    <strong class="over">{card.title}<span class="stars" aria-hidden="true">{#each stars as [x, y, size, delay] (x)}<svg width={size} height={size} viewBox="0 0 10 10" style:left="calc({x}% - {size}px)" style:top="calc({y}% - {size / 2}px)" style:animation-delay="{delay}s"><path fill="currentColor" d="M5 0Q5.500 4.500 10 5 5.500 5.500 5 10 4.500 5.500 0 5 4.500 4.500 5 0Z" /></svg>{/each}</span></strong>
    {#each card.rows as row (row.id)}
      <button class="row" onclick={() => act("row", row.id)}><i><svg width="13" height="13" viewBox={art[glyphs[row.id]]![0]} fill="currentColor" aria-hidden="true">{@html art[glyphs[row.id]]![1]}</svg></i><b>{row.title}</b>
        <svg width="12" height="10.250" viewBox="0 0 12 10.250" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M.750 5.125h10.500M6.875.750l4.375 4.375-4.375 4.375" /></svg></button>
    {/each}
  {:else}
    <button class="does" onclick={() => act("banner")}>
      <strong>{card.title}</strong><small>{card.subtitle}</small>
      {#key beat}<svg class={{ beats: beat, first: beat === 1 }} width="40" height="37" viewBox="0 0 247 229" aria-hidden="true"><mask id="update-arrow"><path fill="#fff" d="M0 0H247V229H0Z" /><path class="arrow" onanimationend={next} d="M123.500 73V150M85 123.500 123.500 155 162 123.500" fill="none" stroke="#000" stroke-width="17" stroke-linecap="round" stroke-linejoin="round" /></mask>
        <path class="ripple" fill="currentColor" fill-rule="evenodd" d="{heart}M123.500 200.375C77.375 166.625 30.875 130.625 30.875 82.625c0-31.500 21-54 49.500-54 21 0 36 12 43.125 27 7.125-15 22.125-27 43.125-27 28.500 0 49.500 22.500 49.500 54 0 48-46.500 84-92.625 117.750Z" />
        <path mask="url(#update-arrow)" fill="currentColor" d={heart} /></svg>{/key}
    </button>
  {/if}
  <button class="close" aria-label={t("Dismiss")} title={t("Dismiss")} onclick={() => act("dismiss")}><svg width={card.rows ? 10 : 8} height={card.rows ? 10 : 8} viewBox="0 0 8 8" stroke="currentColor" stroke-width={card.rows ? 1 : 1.3} stroke-linecap="round" aria-hidden="true"><path d="M.7.7 7.300 7.300M7.300.7.7 7.300" /></svg></button>
</div>
{/key}

<style>
  /* Its fill falls .15 % a point across and .05 % a point down, from its corner [BannerCard.layout]. */
  .card { position: relative; flex: none; height: 56px; margin: 8px 8px 0; border-radius: 11px; overflow: hidden; color: var(--title); background: linear-gradient(108.430deg, rgb(255 255 255 / var(--from, 0.94)), rgb(255 255 255 / var(--to, 0.58)) 227.700px); animation: up 0.35s cubic-bezier(0.2, 0.9, 0.3, 1); }
  .card:hover { --from: 0.96; --to: 0.66; }
  .dark { --from: 0.12; --to: 0.07; }
  .dark:hover { --from: 0.16; --to: 0.11; }
  .updated { animation: fade 0.2s; }
  @keyframes up { from { opacity: 0; transform: translateY(14px); } }
  @keyframes fade { from { opacity: 0; } }
  .does { position: absolute; inset: 0; width: 100%; padding: 11.500px 56px 0 10px; text-align: left; }
  .does strong, small { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .does strong { font-size: 13px; line-height: 17px; font-weight: 600; }
  small { margin-top: 2px; font-size: 11px; line-height: 15px; color: var(--second); }
  .does svg { position: absolute; right: 10px; top: 9.500px; overflow: visible; color: var(--heart); }
  /* Arc's, 120 frames at 60 a second: the arrow at 15, 45 and 80, the ripple from 26 to 107. */
  .ripple { opacity: 0; transform-origin: 123.500px 114.500px; }
  .beats .arrow { animation: dip 2s linear; }
  .beats .ripple { animation: grow 2s linear, wane 2s linear; }
  .beats.first :is(.arrow, .ripple) { animation-delay: 0.25s; }
  @keyframes dip { 0% { transform: none; animation-timing-function: cubic-bezier(0.333, 0, 0.288, 1); } 12.500% { transform: translateY(-10px); animation-timing-function: cubic-bezier(0.522, 0, 0.29, 1); }
    37.500% { transform: translateY(17.500px); animation-timing-function: cubic-bezier(0.333, 0, 0.066, 1); } 66.667%, to { transform: none; } }
  @keyframes grow { 0% { scale: 1; } 21.667% { scale: 1; animation-timing-function: cubic-bezier(0.245, 0, 0.671, 1); } 89.167%, to { scale: 1.29; } }
  @keyframes wane { 0% { opacity: 0.8; } 21.667% { opacity: 0.8; animation-timing-function: cubic-bezier(0.167, 0, 0.357, 1); } 89.167%, to { opacity: 0; } }
  .over { position: relative; display: block; width: fit-content; max-width: calc(100% - 46px); margin: 9.500px 0 6.900px 12px; font-size: 14px; line-height: 18px; font-weight: 500; white-space: nowrap; }
  .stars { position: absolute; left: -8px; right: -10.400px; top: -7.500px; height: 36px; color: var(--accent); }
  .stars svg { position: absolute; animation: twinkle 1.6s 20 backwards; }
  @keyframes twinkle { 0%, to { scale: 0.75; opacity: 0.55; animation-timing-function: cubic-bezier(0.42, 0, 1, 1); } 50% { scale: 1; opacity: 1; animation-timing-function: cubic-bezier(0, 0, 0.58, 1); } }
  .row { display: flex; align-items: center; box-sizing: border-box; width: calc(100% - 8px); height: 30px; margin: 0 4px 1.700px; padding: 0 0 0 8.600px; text-align: left; color: var(--second); }
  .row:is(:hover, :focus-visible) { color: var(--title); }
  .row i { flex: none; display: grid; place-items: center; width: 21px; height: 21px; margin-right: 8.400px; border-radius: 5px; color: var(--icon); background: var(--tile); }
  .row:is(:hover, :focus-visible) i { color: var(--iconOver); }
  .row b { overflow: hidden; font-size: 13px; font-weight: 500; text-overflow: ellipsis; white-space: nowrap; }
  .row > svg { flex: none; margin: 0.4px 6px 0 5.500px; }
  .close { position: absolute; right: 4px; top: 4px; display: grid; place-items: center; width: 14px; height: 14px; color: var(--third); opacity: 0; }
  .card:hover .close, .close:focus-visible, .updated .close { opacity: 1; }
  .updated .close { right: 10px; top: 12px; }
  @media (prefers-reduced-motion: reduce) { .card { animation: fade 0.2s; } .arrow, .ripple, .stars svg { animation: none !important; } }
</style>
