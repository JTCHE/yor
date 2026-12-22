<!-- [TabHoverCardController] a tab's name, its site and what can be done with it, beside its row. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Attachment } from "svelte/attachments";
  import Favicon from "./Favicon.svelte";
  import { cardTop, measures, site, tip, under } from "./hangs";
  import type { Command, Row } from "./host";
  import Icon, { type IconName } from "./Icon.svelte";
  import { moves } from "./motion";

  let { off, rows, picks, renaming, open, splits, blank, x, right, height, cover, send }: {
    off: boolean; /** The tabs there are, by id. */ rows: (id: string) => Row | undefined; picks: string[]; renaming?: string; /** The open tab. */ open?: string;
    /** There is a page to put one beside. */ splits: boolean; blank: boolean; /** The sidebar's edge over the page. */ x: number; /** It is on the right: the card ends there. */ right?: boolean; height: number; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void;
  } = $props();
  const { card, cardMs, cardTones } = measures;
  let on = $state.raw<{ id: string; pinned: boolean; mid: number }>();
  let hovered: Element | undefined, showing: ReturnType<typeof setTimeout> | undefined, closing: ReturnType<typeof setTimeout> | undefined, resting: ReturnType<typeof setTimeout> | undefined;
  let scrolls = false, now: Element | undefined;
  /** Gone with no motion: a press, a menu, a drag, a rename or a scroll. */
  let still = false;

  const cancel = () => { clearTimeout(showing); showing = undefined; };
  function dismiss() { cancel(); clearTimeout(closing); still = true; on = undefined; now = undefined; }
  const leave = () => { clearTimeout(closing); if (on) closing = setTimeout(() => { still = false; on = undefined; now = undefined; }, cardMs.grace); };
  const free = (id: string) => !off && !scrolls && renaming !== id && !(picks.length > 1 && picks.includes(id));
  function over(node: Element | undefined) {
    if (!node) { cancel(); return leave(); }
    if (node === now) { cancel(); return clearTimeout(closing); }
    cancel();
    leave();
    showing = setTimeout(() => {
      const hit = under(node, (t) => !!t.tab);
      if (!node.isConnected || hit?.node !== node || !free(hit.tip.tab!.id)) return;
      const box = node.getBoundingClientRect();
      clearTimeout(closing);
      now = node;
      on = { id: hit.tip.tab!.id, pinned: !!hit.tip.pinned, mid: box.y + box.height / 2 };
    }, cardMs.show);
  }
  function move(event: PointerEvent) {
    if (event.pointerType === "touch" || (event.target as Element).closest?.(".tabCard")) return;
    const node = event.buttons ? undefined : under(event.target, (t) => !!t.tab)?.node;
    if (node === hovered) return;
    hovered = node;
    over(node);
  }
  // The row at rest under the pointer has its card once the list has stopped.
  function wheel() {
    dismiss();
    scrolls = true;
    clearTimeout(resting);
    resting = setTimeout(() => { scrolls = false; hovered = undefined; }, 200);
  }
  $effect(() => { if (off || (on && (renaming === on.id || !rows(on.id)))) dismiss(); });
  $effect(() => () => { cancel(); clearTimeout(closing); clearTimeout(resting); });

  const row = $derived(on && rows(on.id));
  const host = $derived(site(row?.url));
  const buttons = $derived.by((): { icon: IconName; help: string; off?: boolean; run: Command }[] => {
    if (!row) return [];
    const { id } = row, shown = id === open;
    return [
      ...(blank ? [] : [{ icon: on!.pinned ? "pinOff" : "pin", help: on!.pinned ? t("Unpin Tab") : t("Pin Tab"), run: { do: on!.pinned ? "unpinTab" : "pinTab", id } }, { icon: "star", help: t("Add to Favorites"), run: { do: "favoriteTab", id } }] as const),
      { icon: "split", help: shown ? t("Add Split View") : t("Open in Split View"), off: !shown && !splits, run: { do: "act", id, title: shown ? "addSplitView" : "openInSplit" } },
    ];
  });
  let tall = $state(card.height);
  const top = $derived(on ? cardTop(on.mid, tall, height) : 0);
  // From the middle of the edge beside the sidebar.
  const grow = (_: Element) => ({ duration: moves() ? cardMs.open : 0, easing: (t: number) => 1 - (1 - t) ** 2, css: (t: number) => `opacity: ${t}; scale: ${card.openScale + (1 - card.openScale) * t}` });
  const shrink = (_: Element) => () => ({ duration: moves() && !still ? cardMs.close : 0, easing: (t: number) => 1 - (1 - t) ** 2, css: (t: number) => `opacity: ${t}; scale: ${card.closeScale + (1 - card.closeScale) * t}` });
</script>

<svelte:window onpointermove={move} onpointerdowncapture={(e) => { if (!(e.target as Element).closest?.(".tabCard")) dismiss(); }} onwheelcapture={wheel} ondragstartcapture={dismiss} onblur={dismiss} />
<svelte:document onpointerleave={() => { hovered = undefined; over(undefined); }} />

{#if on && row}{#key on.id}
  <!-- The room its shadow takes over the page. -->
  <div class={["room", { right }]} style:left={right ? undefined : `${x + 4 - 16}px`} style:right={right ? `calc(100% - ${x - 4 + 16}px)` : undefined} style:top="{top - 16}px" {@attach cover(top, x, tall)}>
    <div class="tabCard" role="toolbar" tabindex="-1" aria-label={row.title} bind:offsetHeight={tall} in:grow|global out:shrink|global
      onpointerenter={() => clearTimeout(closing)} onpointerleave={() => { hovered = undefined; leave(); }}
      style:min-width="{card.minWidth}px" style:max-width="{card.maxWidth}px" style:min-height="{card.height}px" style:border-radius="{card.corner}px" style:padding="{card.top}px {card.inset}px {card.height - card.top - 33}px"
      style:background={cardTones.fill} style:border-color={cardTones.ring} style:--drop={cardTones.shadow} style:--over={cardTones.buttonHover}>
      <div class="about" style:font-size="{card.size}px">
        <span class="icon" style:width="{card.iconColumn}px" style:color={cardTones.glyph}><Favicon url={row.url} {row} /></span>
        <span class="words"><b style:color={cardTones.title}>{row.title}</b>{#if host}<span class="site" style:color={cardTones.site}>{host}</span>{/if}</span>
      </div>
      <div class="buttons" style:bottom="{card.buttonCentre - card.button / 2 - 1}px">
        {#each buttons as b (b.icon)}<span><button aria-label={b.help} {@attach tip(() => ({ text: b.help }))} disabled={b.off} style:width="{card.button}px" style:height="{card.button}px" style:color={b.off ? cardTones.glyphOff : cardTones.glyph}
          onclick={() => { dismiss(); send(b.run); }}><Icon name={b.icon} size={card.glyph + 2} line={1.3} /></button></span>{/each}
      </div>
    </div>
  </div>
{/key}{/if}

<style>
  .room { position: absolute; z-index: 19; padding: 16px; pointer-events: none; }
  .tabCard { position: relative; box-sizing: border-box; width: max-content; border: 1px solid; box-shadow: 0 4px 20px var(--drop); transform-origin: 0 50%; pointer-events: auto; outline: 0; margin: 0; }
  .right .tabCard { transform-origin: 100% 50%; }
  .about { display: flex; align-items: center; margin: -1px; line-height: 16px; }
  .icon { flex: none; }
  .words { display: flex; flex-direction: column; gap: 1px; min-width: 0; }
  b { display: -webkit-box; overflow: hidden; font-weight: 500; overflow-wrap: anywhere; -webkit-box-orient: vertical; -webkit-line-clamp: 2; line-clamp: 2; }
  .site { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .buttons { position: absolute; left: -1px; right: -1px; display: flex; }
  .buttons span { display: grid; flex: 1; place-items: center; }
  button { display: grid; place-items: center; border-radius: 8px; }
  button:hover:enabled { background: var(--over); }
</style>
