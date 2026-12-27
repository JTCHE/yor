<!-- The Aa and ✕ buttons at the top right of the Reader over a page (ReaderOverlayView), 28 px, 4 apart and 12 from its edges and scroll bar, and the
     Aa menu (ReaderSettingsController). The article itself is in the page (DesktopReader). -->
<script lang="ts">
  import type { Attachment } from "svelte/attachments";
  import type { Command, PageExtras, ReaderChoice } from "./host";
  import { t } from "./l10n";

  let { reader, at, cover, send }: {
    reader: NonNullable<PageExtras["readers"]>[number]; at: { x: number; y: number; w: number; h: number };
    cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void;
  } = $props();
  // Chromium's scroll bar, which has a place of its own here.
  const BAR = 15;
  const act = (title: string) => send({ do: "reader", id: reader.page, title });
  const menu = $derived(reader.look.menu);
  let box = $state<HTMLElement>(), aa = $state<HTMLElement>();
  const press = (e: PointerEvent) => { if (menu && !box?.contains(e.target as Node) && !aa?.contains(e.target as Node)) act("menuClosed"); };
  function key(e: KeyboardEvent) {
    if (e.key !== "Escape" || !menu) return;
    e.preventDefault(); e.stopPropagation();
    act("menuClosed");
    aa?.focus();
  }
  $effect(() => { if (menu && box && !box.contains(document.activeElement)) box.focus(); });
</script>

<svelte:window onpointerdowncapture={press} onblur={() => { if (menu) act("menuClosed"); }} />

{#snippet segments(name: string, kind: string, choices: ReaderChoice[])}
  <div class="row"><span id="{kind}-{reader.page}">{name}</span>
    <div class="segments" role="radiogroup" aria-labelledby="{kind}-{reader.page}">
      {#each choices as c (c.id)}<button role="radio" aria-checked={c.on} onclick={() => act(`${kind}:${c.id}`)}>{c.title}</button>{/each}
    </div></div>
{/snippet}

<div class="buttons" style:left="{at.x + at.w - 72 - BAR}px" style:top="{at.y + 12}px" style:--ink={reader.look.ink} {@attach cover(at.x, at.y, at.w)}>
  <button bind:this={aa} aria-label={t("Reader Settings")} title={t("Reader Settings")} aria-expanded={!!menu} onclick={() => act("menu")}><b>A</b><b class="small">a</b></button>
  <button aria-label={reader.close} title={reader.close} onclick={() => act("close")}><svg width="12" height="12" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" aria-hidden="true"><path d="m1.800 1.800 8.400 8.400M10.200 1.800l-8.400 8.400" /></svg></button>
</div>
{#if menu}
  <div class="menu" role="dialog" aria-label={t("Reader Settings")} tabindex="-1" bind:this={box} onkeydown={key} style:right="calc(100% - {at.x + at.w - 12 - BAR}px)" style:top="{at.y + 46}px" {@attach cover(at.x, at.y, at.w)}>
    <div class="row"><span>{t("Text Size")}</span>
      <div class="size">
        <button aria-label={t("Smaller Text")} title={t("Smaller Text")} disabled={!menu.shrinks} onclick={() => act("size:smaller")}><b class="small">A</b></button>
        <output>{menu.size}</output>
        <button aria-label={t("Larger Text")} title={t("Larger Text")} disabled={!menu.grows} onclick={() => act("size:larger")}><b>A</b></button>
      </div></div>
    {@render segments(t("Font"), "font", menu.fonts)}
    {@render segments(t("Width"), "width", menu.widths)}
    <div class="row"><span id="theme-{reader.page}">{t("Page")}</span>
      <div class="themes" role="radiogroup" aria-labelledby="theme-{reader.page}">
        {#each menu.themes as c (c.id)}<button role="radio" aria-checked={c.on} onclick={() => act(`theme:${c.id}`)}><i style:background={c.dot && c.dot.length > 1 ? `linear-gradient(90deg, ${c.dot[0]} 50%, ${c.dot[1]} 50%)` : c.dot?.[0]}></i>{c.title}</button>{/each}
      </div></div>
  </div>
{/if}

<style>
  .buttons { position: absolute; z-index: 3; display: flex; gap: 4px; color: var(--ink); }
  .buttons button { display: flex; align-items: baseline; justify-content: center; width: 28px; height: 28px; border-radius: 50%; line-height: 28px; }
  .buttons button:last-child { align-items: center; }
  .buttons button:hover { background: color-mix(in srgb, var(--ink) 16%, transparent); }
  b { font-size: 15px; font-weight: 500; }
  b.small { font-size: 11px; }
  .menu { position: absolute; z-index: 5; display: flex; flex-direction: column; gap: 14px; box-sizing: border-box; width: 320px; padding: 16px; outline: 0; border-radius: 10px; font-size: 13px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85));
          background: light-dark(rgb(246 246 246), rgb(40 40 42)); box-shadow: 0 0 0 0.5px rgb(0 0 0 / 0.2), 0 6px 22px rgb(0 0 0 / 0.3); }
  .row { display: flex; flex-direction: column; align-items: flex-start; gap: 6px; }
  .row > span, output { color: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); font-size: 12px; font-weight: 500; }
  .segments, .size, .themes { align-self: stretch; }
  .segments { display: flex; padding: 1px; border-radius: 6px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.09)); }
  .segments button { flex: 1; height: 22px; padding: 0 4px; border-radius: 5px; text-align: center; white-space: nowrap; }
  .segments button[aria-checked="true"] { background: light-dark(#fff, rgb(255 255 255 / 0.22)); box-shadow: 0 0.5px 1.5px rgb(0 0 0 / 0.25); }
  /* [ReaderSettingsController.swatch] 38 wide: the ground 5 in, and a ring round the one in use. */
  .themes { display: grid; grid-template-columns: repeat(4, 1fr); }
  .themes button { display: flex; flex-direction: column; align-items: center; gap: 2px; border-radius: 6px; font-size: 11px; }
  .themes i { position: relative; box-sizing: border-box; width: 28px; height: 28px; margin: 5px; border: 1px solid rgb(128 128 128 / 0.5); border-radius: 50%; }
  .themes button[aria-checked="true"] i::after { content: ""; position: absolute; inset: -6px; border: 2px solid light-dark(#007aff, #0a84ff); border-radius: 50%; }
  .size { display: flex; align-items: center; gap: 8px; }
  .size button { display: flex; align-items: center; justify-content: center; flex: 1; height: 22px; border-radius: 5px; background: light-dark(#fff, rgb(255 255 255 / 0.16)); box-shadow: 0 0.5px 1.5px rgb(0 0 0 / 0.25); }
  .size button:disabled { opacity: 0.4; }
  output { width: 44px; text-align: center; font-weight: 400; font-variant-numeric: tabular-nums; }
</style>
