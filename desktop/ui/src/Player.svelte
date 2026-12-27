<!-- What plays in other tabs, at the bottom of the tab list (NowPlayingTray.swift, its measures): the cards lie one behind the
     other and open under the pointer. -->
<script lang="ts">
  import { t } from "./l10n";
  import { fade } from "svelte/transition";
  import Favicon from "./Favicon.svelte";
  import type { Command, PlayerCard, PlayerState } from "./host";
  import { places, speaker } from "./player";
  import Glyph from "./PlayerGlyph.svelte";
  import Wash from "./Wash.svelte";

  let { player, room, covered, send }: { player: PlayerState; room: number; /** The downloads' list is over it. */ covered: boolean; send: (c: Command) => void } = $props();
  let over = $state(false), volume = $state<string>(), held = $state<{ id: string; at: number }>();
  const open = $derived(over && !covered);
  $effect(() => { if (!open) volume = undefined; });
  const at = $derived(places(player.cards, open, volume, room || Infinity));
  // [CompactPlayerArtwork] The cards in sight in the open stack: only their covers are read.
  const seen = $derived(player.gradient && open ? player.cards.filter((card, i) => !card.call && at[i]!.alpha).map((card) => card.id).join() : "");
  let read = "";
  const covers = (of: string) => { if (of !== read) send({ do: "player", title: "covers", ids: of ? of.split(",") : [] }); read = of; };
  $effect(() => covers(seen));
  $effect(() => () => covers(""));
  /** The stack's height as it is, its gaps included: from card to card it stays open. */
  const height = $derived(Math.max(0, ...at.filter((p) => p.alpha).map((p) => p.y + p.height)));
  const look = $derived(player.look);
  const act = (card: PlayerCard, title: string, x?: number) => send({ do: "player", id: card.id, title, ...(x === undefined ? {} : { x }) });
  const back = (card: PlayerCard) => send({ do: "selectTab", id: card.id });
  const loud = (card: PlayerCard) => (held?.id === card.id ? held.at : card.volume);
  function slide(card: PlayerCard, x: number) {
    const to = Math.min(1, Math.max(0, x));
    if (to !== loud(card)) act(card, "volume", to);
    if (held) held = { id: card.id, at: to };
  }
  // NowPlayingSlider: the knob's middle follows the pointer.
  const along = (e: PointerEvent & { currentTarget: HTMLElement }) => { const r = e.currentTarget.getBoundingClientRect(); return (e.clientX - r.x - 10) / Math.max(1, r.width - 20); };
  function key(e: KeyboardEvent, card: PlayerCard) {
    const by = e.key === "ArrowRight" || e.key === "ArrowUp" ? 0.05 : e.key === "ArrowLeft" || e.key === "ArrowDown" ? -0.05 : 0;
    if (by) { e.preventDefault(); slide(card, card.volume + by); }
  }
</script>

{#snippet button(card: PlayerCard, action: string, symbol: string, help: string | undefined, place: string, size?: number, press?: () => void)}
  <button class={place} aria-label={help ?? action} title={help} disabled={!help} onclick={press ?? (() => act(card, action))}><Glyph name={symbol} {size} /></button>
{/snippet}

<div class={["player", { open }]} role="group" aria-label={t("Sidebar player")} style:height="{height}px" onpointerenter={() => (over = true)} onpointerleave={() => (over = false)}
  style:--fill={look.fill} style:--glyph={look.ink} style:--title={look.title} style:--over={look.hover} style:--blankIcon={look.placeholder} style:--filled={look.filled} style:--empty={look.empty} style:--knob={look.knob}>
  {#each player.cards as card, i (card.id)}
    {const level = $derived(player.cards.length - 1 - i)}
    {const p = $derived(at[i]!)}
    <article class={{ behind: level > 0, second: level === 1, light: !look.dark, drawn: volume === card.id }} aria-label={card.title} inert={!p.alpha} out:fade={{ duration: 150 }}
      style:left="{p.x}px" style:right="{p.x}px" style:bottom="{p.y}px" style:height="{p.height}px" style:opacity={p.alpha}>
      {#if open && card.cover && !card.call}<Wash src={card.cover} dark={look.dark} />{/if}
      <div class="content">
        <div class="heading">
          <button class={["title", { wide: !card.video || card.call }]} tabindex="-1" onclick={() => back(card)}>{card.title}</button>
          {#if card.video && !card.call}{@render button(card, "pictureInPicture", "pip", t("Open Picture in Picture"), "pip", 12)}{/if}
          {@render button(card, "dismiss", "xmark", t("Close Mini Player"), "shut", 14)}
        </div>
        <div class="controls">
          <button class="icon" aria-label={t("Back to Tab")} title={t("Back to Tab")} onclick={() => back(card)}><Favicon url={card.url} row={{ id: `player ${card.id}`, title: card.title, icon: card.icon, inked: card.inked }} asks={false} /></button>
          {#if card.call}
            {#each card.call as c, n (c.action)}{@render button(card, c.action, c.symbol, c.help, n ? "camera" : "microphone")}{/each}
          {:else}
            {@render button(card, "previoustrack", "backward.end.fill", card.previous ? t("Previous Track") : undefined, "previous")}
            {@render button(card, "toggle", card.playing ? "pause.fill" : "play.fill", card.playing ? t("Pause") : t("Play"), "play")}
            {@render button(card, "nexttrack", "forward.end.fill", card.next ? t("Next Track") : undefined, "next")}
            {@render button(card, "volume", speaker(loud(card)), t("Adjust Tab Volume"), "loud", 14, () => (volume = volume === card.id ? undefined : card.id))}
          {/if}
        </div>
      </div>
      {#if volume === card.id && !card.call}
        <div class="slider" role="slider" tabindex="0" aria-label={t("Volume")} aria-valuemin="0" aria-valuemax="1" aria-valuenow={loud(card)} aria-valuetext="{Math.round(loud(card) * 100)}%" style:--at={loud(card)}
          onkeydown={(e) => key(e, card)} onpointerdown={(e) => { e.currentTarget.setPointerCapture?.(e.pointerId); held = { id: card.id, at: card.volume }; slide(card, along(e)); }}
          onpointermove={(e) => { if (held) slide(card, along(e)); }} onpointerup={() => (held = undefined)} onpointercancel={() => (held = undefined)}><i></i><b></b></div>
      {/if}
    </article>
  {/each}
</div>

<style>
  .player { position: absolute; left: 0; right: 0; bottom: 0; }
  article { position: absolute; overflow: hidden; border-radius: 6px; background: var(--fill); transition: left var(--ride), right var(--ride), bottom var(--ride), height var(--ride), opacity var(--ride); --ride: 0.2s cubic-bezier(0.15, 0.45, 0.4, 1); }
  .content { position: absolute; inset: auto 0 0; height: 65.5px; transition: bottom var(--ride); }
  .drawn .content { bottom: 33px; }
  /* PlayerCardMotion: the title rides the card's top edge from behind the controls, and is gone well before it folds. */
  .heading { position: absolute; inset: 0 0 auto; height: 32.75px; opacity: 0; visibility: hidden; translate: 0 32.5px;
    transition: translate var(--ride), opacity 0.07s cubic-bezier(0.3, 0.75, 0.75, 0.8), visibility 0s 0.2s; }
  .open .heading { opacity: 1; visibility: visible; translate: 0 0; transition: translate var(--ride), opacity 0.2s cubic-bezier(0.4, 0.3, 0.35, 0.9), visibility 0s; }
  .title { position: absolute; left: 0; right: 61.5px; top: 0; height: 32.5px; padding: 0 4px 0 14.5px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-align: left; font-size: 13px; line-height: 32.5px; color: var(--title); }
  .title.wide { right: 37.75px; }
  .controls { position: absolute; inset: auto 0 0; height: 33px; }
  /* A card behind has its controls out of the way, but the second's, whose tops show (NowPlayingGhostRow). */
  .player:not(.open) .behind .controls { opacity: 0; pointer-events: none; transition: opacity 0s 0.2s, translate 0s 0.2s; }
  .player:not(.open) .second .controls { opacity: 0.15; translate: 0 -7.25px; }
  button:not(.title, .icon) { position: absolute; top: 5px; display: grid; place-items: center; width: 24px; height: 23px; margin-left: -12px; border-radius: 6px; color: var(--glyph); }
  button:not(.title, .icon):enabled:hover { background: var(--over); }
  button:disabled { opacity: 0.3333; }
  .pip { left: calc(100% - 45.5px); }
  .shut { left: calc(100% - 21.75px); }
  /* [PlayerControlsRow] Five glyphs, 16, 13, 8.5, 13 and 16 wide, the same space between them, 14 before and 13.5 after. */
  .icon { position: absolute; left: 14px; top: 8.5px; width: 16px; height: 16px; border-radius: 3px; overflow: hidden; --blank: 0; }
  .icon:has(> :global(span)) { background: var(--blankIcon); }
  .previous { left: calc((100% - 94px) / 4 + 36.5px); }
  .play { left: calc((100% - 94px) / 2 + 47.25px); }
  .next { left: calc((100% - 94px) * 0.75 + 58px); }
  .loud { left: calc(100% - 21.5px); }
  .microphone { left: calc(100% - 50px); }
  .camera { left: calc(100% - 21.75px); }
  .slider { position: absolute; left: 8px; right: 8px; bottom: 6.75px; height: 20px; outline: 0; touch-action: none; }
  .slider::before, i { content: ""; position: absolute; left: 0; top: 7px; height: 6px; border-radius: 3px; }
  .slider::before { right: 0; background: var(--empty); }
  i { width: calc((100% - 20px) * var(--at) + 10px); background: var(--filled); }
  b { position: absolute; left: calc((100% - 20px) * var(--at)); top: 2px; width: 20px; height: 16px; border-radius: 8px; background: var(--knob); }
  .light b { box-shadow: 0 0.5px 3px rgb(0 0 0 / 0.18); }
  .slider:focus-visible b { box-shadow: 0 0 0 2px var(--filled); }
</style>
