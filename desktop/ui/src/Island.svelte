<!-- "Player with artwork" (NowPlayingIsland.swift, its measures): a slim bar with the artwork and one line, which opens under the pointer to
     the artwork, the time and 15-second skips. Everything else is Player.svelte's. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import Favicon from "./Favicon.svelte";
  import type { Command, PlayerCard, PlayerState } from "./host";
  import { t } from "./l10n";
  import { callCentres, islandPlaces, openLayout, progress, restCall, speaker } from "./player";
  import Glyph from "./PlayerGlyph.svelte";
  import Wash from "./Wash.svelte";

  let { player, room, covered, send }: { player: PlayerState; room: number; covered: boolean; send: (c: Command) => void } = $props();
  let over = $state(false), volume = $state<string>(), held = $state<{ id: string; at: number }>(), seeking = $state<{ id: string; at: number }>(), wide = $state(0), now = $state(Date.now() / 1000);
  const width = $derived(Math.max(0, wide - 16)), open = $derived(over && !covered);
  $effect(() => { if (!open) volume = undefined; });
  // The time moves on by itself, and only where it shows.
  $effect(() => {
    if (!open) return;
    now = Date.now() / 1000;
    const ticks = setInterval(() => (now = Date.now() / 1000), 250);
    return () => clearInterval(ticks);
  });
  const at = $derived(islandPlaces(player.cards, open, volume, room || Infinity, width));
  const height = $derived(Math.max(0, ...at.filter((p) => p.alpha).map((p) => p.y + p.height)));
  const look = $derived(player.look);
  const act = (card: PlayerCard, title: string, x?: number) => send({ do: "player", id: card.id, title, ...(x === undefined ? {} : { x }) });
  const back = (card: PlayerCard) => send({ do: "selectTab", id: card.id });
  const loud = (card: PlayerCard) => (held?.id === card.id ? held.at : card.volume);
  const clamp = (x: number) => Math.min(1, Math.max(0, x));
  function slide(card: PlayerCard, x: number) {
    const to = clamp(x);
    if (to !== loud(card)) act(card, "volume", to);
    if (held) held = { id: card.id, at: to };
  }
  type On = PointerEvent & { currentTarget: HTMLElement };
  const along = (e: On, knob: number) => { const r = e.currentTarget.getBoundingClientRect(); return clamp((e.clientX - r.x - knob) / Math.max(1, r.width - 2 * knob)); };
  const step = (e: KeyboardEvent) => (e.key === "ArrowRight" || e.key === "ArrowUp" ? 1 : e.key === "ArrowLeft" || e.key === "ArrowDown" ? -1 : 0);
  function seek(card: PlayerCard) {
    const length = card.island?.clock?.duration;
    if (seeking && length) act(card, "seek", seeking.at * length);
    seeking = undefined;
  }
  const name = (card: PlayerCard) => card.island?.name ?? card.title;
  // Each bar's own heights and time.
  const bars = [[0.35, 1, 0.55, 0.85, 0.4], [0.8, 0.45, 1, 0.3, 0.7], [0.5, 0.9, 0.35, 0.65, 1], [0.95, 0.4, 0.75, 0.5, 0.6]];
</script>

{#snippet button(card: PlayerCard, action: string, symbol: string, help: string | undefined, cls: string, size: number, x: number, box: number, press?: () => void)}
  <button class={["glyph", cls]} style:left="{Math.round(x - box / 2)}px" style:width="{box}px" style:height="{box}px" aria-label={help ?? action} title={help} disabled={!help} onclick={press ?? (() => act(card, action))}><Glyph name={symbol} {size} /></button>
{/snippet}
{#snippet cover(card: PlayerCard, x: number, side: number)}
  <button class={["cover", { bare: !card.island?.artwork }]} style:left="{x}px" style:top="{x}px" style:width="{side}px" style:height="{side}px" aria-label={t("Back to Tab")} title={t("Back to Tab")} onclick={() => back(card)}>
    {#if card.island?.artwork}<img class="art" src={card.island.artwork} alt="" draggable="false" />{:else}<span class="site" style:zoom={Math.min(16, side * 0.6) / 16}>{@render icon(card)}</span>{/if}</button>
{/snippet}
{#snippet icon(card: PlayerCard)}<Favicon url={card.url} row={{ id: `player ${card.id}`, title: card.title, icon: card.icon, inked: card.inked }} asks={false} />{/snippet}

<div class={["player", "island", { open }]} role="group" aria-label={t("Sidebar player")} bind:clientWidth={wide} style:height="{height}px" onpointerenter={() => (over = true)} onpointerleave={() => (over = false)}
  style:--fill={look.fill} style:--glyph={look.ink} style:--title={look.title} style:--over={look.hover} style:--blankIcon={look.placeholder} style:--filled={look.filled} style:--empty={look.empty} style:--knob={look.knob}>
  {#each player.cards as card, i (card.id)}
    {const p = $derived(at[i]!)}
    {const row = $derived(card.call ? undefined : progress(card.island?.clock, now))}
    {const fit = $derived(openLayout(width, !!card.call || !!card.island?.clock))}
    {const centre = $derived(fit.height - 26)}
    {const drawn = $derived(volume === card.id && !card.call)}
    {const pip = $derived(card.video && !card.call)}
    <article class={{ light: !look.dark, paused: !card.playing }} aria-label={name(card)} inert={!p.alpha} out:fade={{ duration: 150 }}
      style:left="{p.x}px" style:right="{p.x}px" style:bottom="{p.y}px" style:height="{p.height}px" style:opacity={p.alpha}>
      {#if open && player.gradient && card.island?.artwork && !card.call}<Wash src={card.island.artwork} dark={look.dark} />{/if}
      <div class="rest" inert={open} style:width="{width}px">
        {@render cover(card, 4, 22)}
        <button class="line" tabindex="-1" style:right="{card.call ? 56 : 32}px" onclick={() => back(card)}><span>{name(card)}{#if card.island?.artist}<i>{"  " + card.island.artist}</i>{/if}</span></button>
        {#if card.call}
          {#each card.call as c, n (c.action)}{@render button(card, c.action, c.symbol, c.help, "call", 12, restCall(width)[n]!, 22)}{/each}
        {:else}
          <button class="glyph end" aria-label={card.playing ? t("Pause") : t("Play")} title={card.playing ? t("Pause") : t("Play")} onclick={() => act(card, "toggle")}>
            {#if card.playing}<span class="bars">{#each bars as heights, n (n)}<b style:animation-duration="{1.1 + 0.17 * n}s" style:--a={heights[0]} style:--b={heights[1]} style:--c={heights[2]} style:--d={heights[3]} style:--e={heights[4]}></b>{/each}</span>{/if}
            <Glyph name={card.playing ? "pause.fill" : "play.fill"} size={11} /></button>
        {/if}
      </div>
      <div class="full" inert={!open} style:width="{width}px" style:height="{fit.height}px" style:bottom="{drawn ? 33 : 0}px">
        {@render cover(card, 12, fit.cover)}
        <div class="words" style:left="{fit.text}px" style:top="{fit.stacked ? 19 + fit.cover : 15}px" style:right="{fit.stacked ? 12 : pip && !fit.under ? 62 : 36}px">
          <button class="name" tabindex="-1" onclick={() => back(card)}>{name(card)}</button>
          <button class="artist" tabindex="-1" onclick={() => back(card)}>{card.island?.artist ?? ""}</button>
        </div>
        {#if pip}<div class="corner" style:top="{fit.under ? 35 : 9}px" style:right="{fit.under ? 8 : 34}px">{@render button(card, "pictureInPicture", "pip", t("Open Picture in Picture"), "pip", 12, 12, 24)}</div>{/if}
        <div class="corner" style:top="9px" style:right="8px">{@render button(card, "dismiss", "xmark", t("Close Mini Player"), "shut", 12, 12, 24)}</div>
        {#if row}
          {const shown = $derived(seeking?.id === card.id ? seeking.at : row.fraction)}
          {const top = $derived(fit.stacked ? fit.cover + 55 : fit.scrubber)}
          {#if !row.live}<div class="scrubber" style:top="{top}px" role="slider" tabindex="0" aria-label={t("Progress")} aria-valuemin="0" aria-valuemax="1" aria-valuenow={shown} aria-valuetext={row.elapsed} style:--at={shown}
            onkeydown={(e) => { const by = step(e); if (by) { e.preventDefault(); act(card, by < 0 ? "skipBack" : "skipAhead"); } }}
            onpointerdown={(e) => { if (e.button) return; e.currentTarget.setPointerCapture?.(e.pointerId); seeking = { id: card.id, at: along(e, 0) }; }}
            onpointermove={(e) => { if (seeking) seeking = { id: card.id, at: along(e, 0) }; }} onpointerup={() => seek(card)} onpointercancel={() => (seeking = undefined)}><i></i></div>{/if}
          <div class="times" style:top="{top + 20}px"><span>{row.live ? t("Live") : row.elapsed}</span><span>{row.remaining}</span></div>
        {/if}
        <div class="row" style:top="{centre}px">
          {#if fit.back}<button class="glyph back" style:left="10px" style:width="28px" style:height="28px" aria-label={t("Back to Tab")} title={t("Back to Tab")} onclick={() => back(card)}>{@render icon(card)}</button>{/if}
          {#if card.call}
            {#each card.call as c, n (c.action)}{@render button(card, c.action, c.symbol, c.help, n ? "camera" : "microphone", 18, callCentres(fit)[n]!, fit.button)}{/each}
          {:else}
            {#each [card.island?.leading, undefined, card.island?.trailing] as side, n (n)}
              {const x = $derived(fit.centre + (n - 1) * fit.pitch)}
              {#if n === 1}{@render button(card, "toggle", card.playing ? "pause.fill" : "play.fill", card.playing ? t("Pause") : t("Play"), "play", 20, x, fit.button)}
              {:else if side}{@render button(card, side.action, side.symbol, side.help, n ? "next" : "previous", side.symbol.includes("15") ? 18 : 16, x, fit.button)}{/if}
            {/each}
            {#if fit.volume}{@render button(card, "volume", speaker(loud(card)), t("Adjust Tab Volume"), "loud", 13, width - 24, 28, () => (volume = volume === card.id ? undefined : card.id))}{/if}
          {/if}
        </div>
      </div>
      {#if drawn}
        <div class="slider" role="slider" tabindex="0" aria-label={t("Volume")} aria-valuemin="0" aria-valuemax="1" aria-valuenow={loud(card)} aria-valuetext="{Math.round(loud(card) * 100)}%" style:--at={loud(card)}
          onkeydown={(e) => { const by = step(e); if (by) { e.preventDefault(); slide(card, card.volume + by * 0.05); } }} onpointerdown={(e) => { e.currentTarget.setPointerCapture?.(e.pointerId); held = { id: card.id, at: card.volume }; slide(card, along(e, 10)); }}
          onpointermove={(e) => { if (held) slide(card, along(e, 10)); }} onpointerup={() => (held = undefined)} onpointercancel={() => (held = undefined)}><i></i><b></b></div>
      {/if}
    </article>
  {/each}
</div>

<style>
  .player { position: absolute; left: 0; right: 0; bottom: 0; }
  article { position: absolute; overflow: hidden; border-radius: 10px; background: var(--fill); transition: left var(--ride), right var(--ride), bottom var(--ride), height var(--ride), opacity var(--ride); --ride: 0.2s cubic-bezier(0.15, 0.85, 0.3, 1); }
  .rest, .full { position: absolute; left: 0; bottom: 0; transition: opacity 0.15s cubic-bezier(0.15, 0.85, 0.3, 1), bottom var(--ride); }
  .rest { height: 30px; }
  .open .rest, .player:not(.open) .full { opacity: 0; }
  .cover { position: absolute; display: grid; place-items: center; padding: 0; border-radius: 6px; overflow: hidden; }
  .cover.bare { background: var(--blankIcon); }
  .art { width: 100%; height: 100%; object-fit: cover; }
  .site { display: grid; width: 16px; height: 16px; border-radius: 3px; overflow: hidden; --blank: 0; }
  .paused .rest .cover { opacity: 0.55; }
  .line { position: absolute; left: 34px; top: 0; height: 30px; padding: 0; overflow: hidden; white-space: pre; text-align: left; font-size: 13px; font-weight: 500; line-height: 30px; color: var(--title); mask: linear-gradient(to left, transparent, #000 22px); }
  .line span { display: inline-block; min-width: 100%; padding-right: 22px; }
  .line i { font-style: normal; font-weight: 400; color: var(--glyph); }
  .words { position: absolute; display: flex; flex-direction: column; gap: 1px; }
  .words button { padding: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-align: left; }
  .name { height: 17px; font-size: 13.5px; font-weight: 600; line-height: 17px; color: var(--title); }
  .artist { height: 15px; font-size: 12px; line-height: 15px; color: var(--glyph); }
  .glyph { position: absolute; display: grid; place-items: center; padding: 0; border-radius: 7px; color: var(--glyph); }
  .glyph:enabled:hover { background: var(--over); }
  .glyph:disabled { opacity: 0.3333; }
  .rest .glyph { top: 4px; border-radius: 6px; }
  .corner { position: absolute; width: 24px; height: 24px; }
  .row { position: absolute; left: 0; right: 0; height: 0; }
  .row .glyph { translate: 0 -50%; }
  .back { border-radius: 7px; }
  .end { right: 6px; width: 22px; height: 22px; }
  .bars { position: absolute; left: 3.5px; bottom: 5.5px; display: flex; align-items: flex-end; gap: 1.8px; height: 11px; }
  .bars b { width: 2.4px; height: max(2.4px, calc(11px * var(--a))); border-radius: 1.2px; background: var(--glyph); animation: level infinite; }
  .end:hover .bars, .end:has(.bars):not(:hover) > :global(svg) { visibility: hidden; }
  @keyframes level {
    0%, 100% { height: max(2.4px, calc(11px * var(--a))); }
    20% { height: max(2.4px, calc(11px * var(--b))); }
    40% { height: max(2.4px, calc(11px * var(--c))); }
    60% { height: max(2.4px, calc(11px * var(--d))); }
    80% { height: max(2.4px, calc(11px * var(--e))); }
  }
  @media (prefers-reduced-motion: reduce) { .bars b { animation: none; } }
  .scrubber { position: absolute; left: 12px; right: 12px; height: 19px; outline: 0; touch-action: none; }
  .scrubber::before, .scrubber i { content: ""; position: absolute; left: 0; top: 7px; height: 5px; border-radius: 2.5px; }
  .scrubber::before { right: 0; background: var(--empty); }
  .scrubber i { width: max(5px, calc(100% * var(--at))); background: var(--filled); }
  .scrubber:focus-visible::before { box-shadow: 0 0 0 2px var(--filled); }
  .times { position: absolute; left: 12px; right: 12px; display: flex; justify-content: space-between; font-size: 10px; font-weight: 500; line-height: 13px; font-variant-numeric: tabular-nums; color: var(--glyph); }
  .slider { position: absolute; left: 8px; right: 8px; bottom: 6.500px; height: 20px; outline: 0; touch-action: none; }
  .slider::before, .slider i { content: ""; position: absolute; left: 0; top: 7px; height: 6px; border-radius: 3px; }
  .slider::before { right: 0; background: var(--empty); }
  .slider i { width: calc((100% - 20px) * var(--at) + 10px); background: var(--filled); }
  .slider b { position: absolute; left: calc((100% - 20px) * var(--at)); top: 2px; width: 20px; height: 16px; border-radius: 8px; background: var(--knob); }
  .light .slider b { box-shadow: 0 0.5px 3px rgb(0 0 0 / 0.18); }
  .slider:focus-visible b { box-shadow: 0 0 0 2px var(--filled); }
</style>
