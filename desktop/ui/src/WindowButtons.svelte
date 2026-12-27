<!-- Windows' own minimise, maximise and close at the window's top right (CraCore's DesktopWindowButtons): Windows 11's sizes,
     fills and glyphs. On Windows the engine has a button of its own over each (window_buttons.cc), so that the system knows
     them (its snap layouts open from the middle one): it says which one the pointer is on, and presses them itself. On Linux
     they are the desktop's (captions.svelte.ts), where it has any. With `side` they are in a sidebar's corner. -->
<script lang="ts">
  import { t } from "./l10n";
  import { light, looks, picture, turned } from "./captions.svelte";
  import type { Command, PaneBarState, WindowTold } from "./host";
  let { dark, only, bar, side, round, told, send }: { /** At the top of a sidebar there, and not of the window. */ side?: "left" | "right"; /** That one's corners are round. */ round?: boolean; /** A window that is only closed. */ only?: "close"; dark: boolean; /** The page's bar they are at the end of, in its ink: they fill that bar, and take the pointer up to the window's edges. */ bar?: PaneBarState; told: WindowTold; send: (c: Command) => void } = $props();
  const buttons = $derived([
    { name: "minimize", label: t("Minimize"), does: "minimizeWindow", path: "M0 5.5H10" },
    { name: "maximize", label: told.maximized ? t("Restore") : t("Maximize"), does: "zoomWindow",
      path: told.maximized ? "M2.5 2.5V2A1.5 1.5 0 0 1 4 .5H8A1.5 1.5 0 0 1 9.5 2V6A1.5 1.5 0 0 1 8 7.5H7.5M2 2.5H6A1.5 1.5 0 0 1 7.5 4V8A1.5 1.5 0 0 1 6 9.5H2A1.5 1.5 0 0 1 .5 8V4A1.5 1.5 0 0 1 2 2.5Z"
        : "M2 .5H8A1.5 1.5 0 0 1 9.5 2V8A1.5 1.5 0 0 1 8 9.5H2A1.5 1.5 0 0 1 .5 8V2A1.5 1.5 0 0 1 2 .5Z" },
    { name: "close", label: t("Close"), does: "closeWindow", path: "M.35 .35 9.65 9.65M9.65 .35 .35 9.65" },
  ] as const);
  const own = $derived(looks(told.maximized)?.filter((b) => !only || b.name === only));
  const over = $derived(turned(bar?.fill && bar.ink ? light(bar.ink) : dark));
</script>

<div class={["caption", side, { dark, bar, inked: bar?.fill, tall: bar?.developer, away: !told.active, own, round: side && round }]} style:--on={bar?.ink} data-control>
  {#if own?.length}
    {#each own as look (look.name)}
      {const b = $derived(buttons.find((b) => b.name === look.name)!)}
      <button class={[look.name, { hovered: told.hovered === look.name, pressed: told.pressed === look.name }]} style:--captionWidth="{look.width}px" data-caption={look.name} tabindex="-1" aria-label={b.label} onclick={() => send({ do: b.does })}>
        <img class={{ over }} src={picture(look, told.active, told.hovered === look.name, told.pressed === look.name)} width={look.size[0]} height={look.size[1]} alt="" draggable="false" /></button>
    {/each}
  {:else}{#each buttons.filter((b) => !only || b.name === only) as b (b.name)}
    <button class={[b.name, { hovered: told.hovered === b.name, pressed: told.pressed === b.name }]} data-caption={b.name} tabindex="-1" aria-label={b.label} onclick={() => send({ do: b.does })}>
      <i></i><svg width="10" height="10" viewBox="0 0 10 10" fill="none" stroke="currentColor" aria-hidden="true"><path d={b.path} /></svg></button>
  {/each}{/if}
</div>

<style>
  .caption { --glyph: 0 0 0; --ink: rgb(var(--glyph) / 0.9); --over: rgb(var(--glyph) / 0.037); --held: rgb(var(--glyph) / 0.024); --heldInk: rgb(var(--glyph) / 0.61);
             position: absolute; z-index: 20; top: 0; right: 0; display: flex; }
  .dark { --glyph: 255 255 255; --ink: #fff; --over: rgb(var(--glyph) / 0.06); --held: rgb(var(--glyph) / 0.04); --heldInk: rgb(var(--glyph) / 0.79); }
  .inked { --ink: var(--on); --over: color-mix(in srgb, var(--on) 7%, transparent); --held: color-mix(in srgb, var(--on) 5%, transparent); --heldInk: color-mix(in srgb, var(--on) 70%, transparent); }
  button { position: relative; display: grid; place-items: center; box-sizing: border-box; width: var(--captionWidth); height: var(--captionHeight); padding: 0; border-radius: 0; color: var(--ink); }
  .left { right: auto; left: 0; }
  .round { overflow: hidden; border-top-right-radius: var(--corner); }
  .round.left { border-radius: var(--corner) 0 0; }
  i { position: absolute; inset: 0; }
  img { display: block; }
  /* Light glyphs for dark ones, and what is coloured keeps its hue. */
  .over { filter: invert(1) hue-rotate(180deg); }
  svg { position: relative; }
  /* The bar is contentInset from the window's edges: the fill is the bar's, the button reaches them. */
  .bar button { height: calc(var(--contentInset) + var(--toolbarHeight)); padding-top: var(--contentInset); }
  .bar.tall { --toolbarHeight: 40px; }
  .bar i { top: var(--contentInset); }
  .bar button:last-child { width: calc(var(--captionWidth) + var(--contentInset)); padding-right: var(--contentInset); }
  .bar .close i { right: var(--contentInset); border-top-right-radius: var(--contentCornerRadius); }
  .away button { color: color-mix(in srgb, var(--ink) 40%, transparent); }
  .caption button:hover, .caption .hovered { color: var(--ink); }
  button:hover i, .hovered i { background: var(--over); }
  .caption button:active, .caption .pressed { color: var(--heldInk); }
  button:active i, .pressed i { background: var(--held); }
  .caption .close:hover, .caption .close.hovered { color: #fff; }
  .close:hover i, .close.hovered i { background: #c42b1c; }
  .caption .close:active, .caption .close.pressed { color: rgb(255 255 255 / 0.7); }
  .close:active i, .close.pressed i { background: rgb(196 43 28 / 0.9); }
</style>
