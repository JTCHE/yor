<script lang="ts">
  import { t } from "./l10n";
  import Favicon from "./Favicon.svelte";
  import type { Command, SwitcherState } from "./host";
  let { switcher, send }: { switcher: SwitcherState; send: (c: Command) => void } = $props();
  // A new address each time, for a picture taken since.
  const opened = Date.now();
  // A panel that opens under a resting pointer keeps its keyboard selection until the pointer moves.
  let from: { x: number; y: number } | undefined;
  // Ctrl+W moved the cards under it: the same again (#2473).
  let listed = "";
  $effect.pre(() => {
    const cards = switcher.cards.map((c) => c.id).join();
    if (cards !== listed) from = undefined;
    listed = cards;
  });
  function hover(event: PointerEvent, n: number) {
    from ??= { x: event.screenX, y: event.screenY };
    if (from.x === event.screenX && from.y === event.screenY) return;
    if (n !== switcher.selected) send({ do: "switcherHover", n });
  }
</script>

<svelte:window onblur={() => send({ do: "switcherCancel" })} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) send({ do: "switcherCancel" }); }}>
  <div class={["panel", { dark: switcher.dark }]} role="listbox" aria-label={t("Recent tabs")} style:--highlight={switcher.highlight}>
    {#each switcher.cards as card, i (card.id)}
      <button class={{ selected: i === switcher.selected }} role="option" aria-selected={i === switcher.selected} tabindex="-1"
        onpointermove={(e) => hover(e, i)} onclick={() => send({ do: "switcherPick", n: i })}>
        <span class="page">
          <img src="./page/{card.id}.jpg?{opened}" alt="" draggable="false" onerror={(e) => { (e.currentTarget as HTMLElement).hidden = true; }} />
          {#if card.space}<i>{card.space}</i>{/if}
        </span>
        <span class="name"><Favicon url={card.url} /><b>{card.title}</b></span>
      </button>
    {/each}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 6; display: grid; place-items: center; }
  /* TabSwitcherMetrics, and no animation: Arc has none. */
  .panel { display: flex; padding: 16px 15px; border-radius: 26px; max-width: calc(100vw - 20px); background: rgb(247 247 247); color: rgb(0 0 0 / 0.85); --empty: rgb(230 230 230);
    box-shadow: 0 10px 48px rgb(0 0 0 / 0.18), inset 0 0 0 1px rgb(0 0 0 / 0.12), inset 0 0 0 2px rgb(255 255 255 / 0.8); }
  .dark { background: rgb(22 22 22); color: #fff; --empty: rgb(28 28 28); box-shadow: 0 10px 48px rgb(0 0 0 / 0.3), inset 0 0 0 1px rgb(0 0 0 / 0.92), inset 0 0 0 2px rgb(255 255 255 / 0.1); }
  button { position: relative; flex: 0 1 182px; min-width: 0; width: 182px; height: 158px; border-radius: 8px; }
  .selected { background: var(--highlight); }
  .page { position: absolute; left: 12px; right: 12px; top: 12px; height: 105px; border-radius: 6.5px; overflow: hidden; background: var(--empty); box-shadow: 0 3px 14px rgb(0 0 0 / 0.15); }
  .dark .page { box-shadow: 0 3px 14px rgb(0 0 0 / 0.4); }
  img { width: 100%; height: 100%; object-fit: cover; object-position: top; }
  i { position: absolute; left: 6px; top: 6px; max-width: calc(100% - 12px); height: 20px; padding: 0 7px; border-radius: 6px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font: 500 11px/20px var(--font); background: rgb(255 255 255 / 0.9); }
  .dark i { background: rgb(26 26 26 / 0.85); }
  .name { position: absolute; left: 14px; right: 10.5px; top: 117px; height: 41px; display: flex; align-items: center; gap: 8px; }
  b { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 14px; font-weight: 500; }
</style>
