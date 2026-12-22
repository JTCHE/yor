<!-- The Boost editor beside the page (BoostEditor.swift; its measures and colours, light on any theme). -->
<script lang="ts">
  import { lookup, t } from "./l10n";
  import { flushSync } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import { boost, boostMenu, caseMenu, ease, look, sizeMenu } from "./boosts";
  import BoostGlyph, { type BoostGlyphName } from "./BoostGlyph.svelte";
  import BoostWheel from "./BoostWheel.svelte";
  import type { BoostEditorState, Command } from "./host";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { above, editor, width, height, cover, send, open }: { /** What is over the page at the window's top, with Windows' buttons. */ above: number;
    editor: BoostEditorState; width: number; height: number; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  const act = (title: string, more: { url?: string; n?: number; x?: number; on?: boolean } = {}) => send(boost(title, more));
  const wide = $derived(editor.code ? look.codeWidth : look.width);
  /** How far it was dragged: not kept [BoostEditorLook.remembersPosition]. */
  let off = $state({ x: 0, y: 0 });
  // The Mac's panel is a window of its own and can hang below the browser's.
  const top = $derived(Math.max(10, above, Math.min(look.top, height - look.height - 10)) + off.y);
  const left = $derived(width - look.right - wide + off.x);
  // Nor can it be taller than the window: what doesn't fit scrolls.
  const tall = $derived(Math.min(look.height, Math.max(120, height - Math.max(10, above) - 10)));
  let colours = $state(false);
  const popover = $derived({ x: Math.max(8, Math.min(left + look.width / 2 - 112, width - 232)), y: Math.max(8, Math.min(top + 41 + 18 + look.wheel + 14 + 38 + 12, height - 210)) });

  const grow = (node: HTMLElement) => { if (moves()) node.animate([{ transform: `scale(${look.openScale})` }, { transform: "none" }], { duration: look.open * 1000, easing: ease }); };
  function drag(event: PointerEvent) {
    if (event.button || (event.target as HTMLElement).closest("button, input, textarea, [role=group]")) return;
    const node = event.currentTarget as HTMLElement, from = { x: event.clientX - off.x, y: event.clientY - off.y }, start = { x: event.clientX, y: event.clientY };
    let moving = false;
    node.setPointerCapture?.(event.pointerId);
    node.onpointermove = (e) => { moving ||= Math.hypot(e.clientX - start.x, e.clientY - start.y) >= 2; if (moving) off = { x: e.clientX - from.x, y: e.clientY - from.y }; };
    node.onpointerup = node.onpointercancel = () => { node.onpointermove = node.onpointerup = node.onpointercancel = null; };
  }
  const under = (event: MouseEvent, items: MenuItem[]) => { const b = (event.currentTarget as HTMLElement).getBoundingClientRect(); open(items, b.x, b.bottom + 4); };
  function code(on: boolean) { colours = false; act("code", { on }); }
  /** The field keeps what is typed: the shell's text comes in only as another's (CSS or JS, an undone edit). */
  const field = (text: () => string): Attachment<HTMLTextAreaElement> => (node) => { $effect(() => { const now = text(); if (now !== node.value && document.activeElement !== node) node.value = now; }); };
  const sliders = [[t("Contrast"), "contrast"], [t("Brightness"), "brightness"], [t("Original Saturation"), "saturation"]] as const;
</script>

{#snippet square(glyph: BoostGlyphName, help: string, on: boolean, press: () => void, side = 42, dim = false)}
  <button class={["button square", { on, dim }]} style:width="{side}px" aria-label={help} aria-pressed={on} title={help} onclick={press}><BoostGlyph name={glyph} /></button>
{/snippet}

<svelte:window onpointerdowncapture={(e) => { if (colours && !(e.target as Element).closest?.(".advanced, [aria-label='Advanced color controls']")) flushSync(() => (colours = false)); }} />

<div class="place" style:left="{left}px" style:top="{top}px" style:width="{wide}px" style:height="{tall}px" {@attach cover(left, top, wide)}>
  <div class="panel" role="dialog" tabindex="-1" aria-label={editor.name} style:width="{wide}px" style:background={look.panel} style:--button={look.button} style:--buttonHover={look.buttonHover}
    style:transition="width {editor.code ? look.widen : look.narrow}s {ease}" {@attach grow} onpointerdown={drag}>
    <div class="laid" style:width="{wide}px">
      {#if editor.code}
        <header style:background="none">
          <div class="tabs" role="tablist">{#each ["CSS", "JS"] as title, i (title)}<button role="tab" aria-selected={editor.js === !!i} onclick={() => act("script", { on: !!i })}>{title}</button>{/each}</div>
          <button class="back" onclick={() => code(false)}><BoostGlyph name="back" size={13} line={1.7} />{t("Back")}</button>
        </header>
        <hr />
        {#key editor.js}<textarea aria-label={editor.js ? "JavaScript" : "CSS"} spellcheck="false" autocapitalize="off" value={editor.text} {@attach field(() => editor.text)}
          oninput={(e) => act(editor.js ? "js" : "css", { url: e.currentTarget.value })}></textarea>{/key}
        <div class="strip">
          {@render square("eyedropper", editor.picking ? t("Hide Selector Picker") : t("Show Selector Picker"), editor.picking, () => act("pick"), 38)}
          {@render square("hammer", editor.devTools ? t("Hide Developer Tools") : t("Show Developer Tools"), editor.devTools, () => act("devTools"), 38)}
          {#if editor.js}{@render square("reload", t("Refresh this Page"), false, () => act("reload"), 38)}{/if}
        </div>
      {:else}
        <header style:background={look.header}>
          <button class="done" aria-label={t("Done")} title={t("Done")} style:--done={look.done} style:--doneHover={look.doneHover} onclick={() => act("close")}><svg width="19" height="19" viewBox="0 0 19 19" aria-hidden="true"><circle cx="9.500" cy="9.500" r="9" fill="currentColor" /><path d="m6.300 6.300 6.400 6.400M12.700 6.300l-6.400 6.400" stroke={look.header} stroke-width="1.600" stroke-linecap="round" /></svg></button>
          <button class="name" aria-haspopup="menu" onclick={(e) => under(e, boostMenu(editor))}><span>{editor.name}</span><BoostGlyph name="chevron" size={10} line={1.6} /></button>
          <button class="undo" aria-label={t("Undo")} title={t("Undo")} disabled={!editor.canUndo} onclick={() => act("undo")}><BoostGlyph name="undo" size={14} line={1.7} /></button>
        </header>
        <hr />
        <div class={["controls", { short: tall < look.height }]}>
          <BoostWheel wheel={editor.wheel} {send} />
          <div class="squares">
            {@render square("lightbulb", t("Invert lightness"), editor.invert, () => act("invert"))}
            {@render square("sliders", t("Advanced color controls"), colours, () => (colours = !colours))}
            {@render square("none", t("Reset to original colors"), false, () => act("colors"), 42, editor.plain)}
          </div>
          <div class="fonts" style:--picked={look.fontPicked} style:--fontHover={look.fontHover}>
            {#each look.fonts as font (font.name)}<button class={{ picked: editor.font === font.at }} aria-label={lookup(font.name)} aria-pressed={editor.font === font.at} title={lookup(font.name)} style:font-family={font.family.replace(/^"-apple-system", |^"ui-[a-z]+", /, "")} onclick={() => act("font", { n: font.at })}>Aa</button>{/each}
          </div>
          <div class="pair">
            <button class="button" aria-haspopup="menu" title={t("Change text size")} onclick={(e) => under(e, sizeMenu)}>{t("Size")}</button>
            <button class="button" aria-haspopup="menu" title={t("Change text case")} onclick={(e) => under(e, caseMenu)}>{t("Case")}</button>
          </div>
          <button class={["button wide", { on: editor.zapping }]} aria-pressed={editor.zapping} aria-label={editor.zapped.length ? t("Zap, %@", editor.zapped.length) : t("Zap")} title={t("Click things on the page to hide them")} onclick={() => act("zap")}>
            {t("Zap")}{#if editor.zapped.length}<b>{editor.zapped.length}</b>{:else}<BoostGlyph name="bolt" size={13} />{/if}</button>
          <button class="button wide" onclick={() => code(true)}>{t("Code")}<BoostGlyph name="braces" size={14} line={1.7} /></button>
        </div>
      {/if}
    </div>
  </div>
</div>
{#if colours && !editor.code}
  <div class="advanced" role="dialog" aria-label={t("Advanced color controls")} style:left="{popover.x}px" style:top="{popover.y}px" {@attach cover(popover.x, popover.y)}>
    <i style:left="{left + look.width / 2 - popover.x}px"></i>
    {#each sliders as [title, key] (key)}<label>{title}<input type="range" min="0" max="100" step="any" value={editor[key]} oninput={(e) => act(key, { x: e.currentTarget.valueAsNumber })} /></label>{/each}
  </div>
{/if}

<style>
  .place { position: absolute; z-index: 3; pointer-events: none; }
  .panel, .advanced { --ink: rgb(51 51 51); color: var(--ink); color-scheme: light; }
  .panel { position: absolute; right: 0; top: 0; bottom: 0; overflow: hidden; border-radius: 12px; outline: 0; pointer-events: auto; transform-origin: 100% 50%; box-shadow: 0 3px 20px rgb(0 0 0 / 0.25), 0 0 0 0.5px rgb(0 0 0 / 0.12); }
  /* Laid out at its final width and centred while the panel gets there. */
  .laid { position: absolute; left: 50%; top: 0; bottom: 0; display: flex; flex-direction: column; translate: -50%; }
  header { position: relative; display: flex; align-items: center; flex: none; height: 40px; }
  hr { flex: none; width: 100%; height: 1px; margin: 0; border: 0; background: rgb(0 0 0 / 0.04); }
  .done, .undo { display: grid; place-items: center; flex: none; width: 40px; height: 40px; }
  :global(.rightClose) .done { order: 1; }
  :global(.rightClose) .undo { order: -1; }
  .done { color: var(--done); }
  .done:hover { color: var(--doneHover); }
  .undo:disabled { color: rgb(191 191 191); }
  .name { display: flex; align-items: center; justify-content: center; gap: 4px; flex: 1; min-width: 0; font-size: 14px; font-weight: 600; }
  .name span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .name :global(svg) { flex: none; }
  .controls { display: flex; flex-direction: column; align-items: center; gap: 14px; padding-top: 18px; }
  .short { flex: 1; min-height: 0; padding-bottom: 18px; overflow: hidden auto; }
  .short > :global(*) { flex: none; }
  .squares { display: flex; gap: 10px; }
  .button { display: flex; align-items: center; height: 38px; border-radius: 8px; font-size: 14px; font-weight: 600; background: var(--button); }
  .button:hover { background: var(--buttonHover); }
  .button.on { color: #fff; background: var(--ink); }
  .square { justify-content: center; }
  .dim { opacity: 0.45; }
  .fonts { display: grid; grid-template-columns: repeat(5, 26px); column-gap: 1.5px; justify-content: center; width: 147px; padding: 8px 5px; border-radius: 10px; background: #fff; box-shadow: 0 1px 4px rgb(0 0 0 / 0.08); }
  .fonts button { width: 26px; height: 26px; border-radius: 50%; font-size: 13px; line-height: 26px; text-align: center; color: rgb(140 140 140); }
  .fonts button:hover { background: var(--fontHover); }
  .fonts .picked { background: var(--picked); }
  .pair { display: grid; grid-template-columns: 1fr 1fr; gap: 9px; width: 147px; }
  .pair .button { justify-content: center; }
  .wide { justify-content: space-between; width: 147px; padding: 0 12px; }
  .wide b { font-size: 13px; font-weight: 600; font-variant-numeric: tabular-nums; }
  .back { position: absolute; left: 10px; display: flex; align-items: center; gap: 5px; height: 28px; font-size: 13px; font-weight: 600; }
  .tabs { display: grid; grid-template-columns: 1fr 1fr; width: 92px; height: 22px; margin: auto; padding: 1px; border-radius: 6px; background: rgb(0 0 0 / 0.07); }
  .tabs button { border-radius: 5px; font-size: 13px; line-height: 20px; text-align: center; }
  .tabs [aria-selected="true"] { background: #fff; box-shadow: 0 0.5px 1.5px rgb(0 0 0 / 0.25); }
  textarea { flex: 1; min-height: 0; padding: 10px 15px; border: 0; outline: 0; resize: none; color: rgb(235 235 235); caret-color: #fff; background: rgb(33 33 38); font: 12px/1.25 ui-monospace, "SF Mono", Menlo, Consolas, monospace; user-select: text; overflow-wrap: anywhere; color-scheme: dark; }
  .strip { display: flex; align-items: center; gap: 10px; flex: none; height: 69px; padding: 0 15px; }
  .advanced { position: absolute; z-index: 3; display: flex; flex-direction: column; gap: 18px; width: 224px; padding: 20px 19px; border-radius: 10px; background: rgb(246 246 246 / 0.98); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px rgb(0 0 0 / 0.2); }
  .advanced i { position: absolute; top: -9px; width: 0; margin-left: -10px; border: 10px solid transparent; border-top-width: 0; border-bottom: 9px solid rgb(246 246 246 / 0.98); }
  .advanced label { display: flex; flex-direction: column; gap: 6px; font-size: 13px; font-weight: 500; }
  .advanced input { width: 100%; margin: 0; }
</style>
