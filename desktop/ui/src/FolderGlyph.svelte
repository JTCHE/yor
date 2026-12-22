<script lang="ts">
  import { density } from "./density.svelte";
  import { hole, SIDE, shape, TAB, turned } from "./folder";
  import type { Row } from "./host";
  import PluginMark from "./PluginMark.svelte";
  import { found, known, more } from "./symbols";
  import type { Glyph } from "../icons";
  let { row }: { row: Row } = $props();
  const open = $derived(row.expanded === true), look = $derived<NonNullable<Row["look"]>>(row.live ? { style: row.look?.style } : row.look ?? {}), lines = $derived(shape(density()));
  const emoji = $derived(look.icon?.startsWith("emoji:") ? look.icon.slice(6) : undefined);
  /** On the front panel, 2.5 pt inside its shorter side; or alone, the whole square. */
  const side = $derived(look.alone ? SIDE : SIDE - TAB - 2.5);
  let late = $state.raw<{ name: string; glyph: Glyph }>();
  const glyph = $derived(look.icon && !emoji ? known(look.icon) ?? (late?.name === look.icon ? late.glyph : undefined) : undefined);
  $effect(() => {
    const name = look.icon;
    if (name && !emoji && !known(name)) more().then((all) => { late = { name, glyph: found(all, name) }; });
  });
  /** A symbol fits by what it draws, 15 of the 16 pt; Arc's glyphs keep their own margins (FolderIconPickImages). */
  function fit(box: string) {
    return (svg: SVGSVGElement): void => {
      svg.setAttribute("viewBox", box);
      if (look.icon?.startsWith("folder:") || !svg.getBBox) return;
      const ink = svg.getBBox(), edge = Math.max(ink.width, ink.height) * 16 / 15;
      if (edge) svg.setAttribute("viewBox", `${ink.x + ink.width / 2 - edge / 2} ${ink.y + ink.height / 2 - edge / 2} ${edge} ${edge}`);
    };
  }
</script>

{#snippet emblem()}
  {#if row.live?.icon}<span class="mark"><PluginMark plugin={row.live.icon} size={side} /></span>
  {:else if emoji}<span class="mark" style:width="{side}px" style:height="{side}px" style:font-size="{side * 52 / 64}px">{emoji}</span>
  {:else if glyph}<svg class="mark" width={side} height={side} fill="currentColor" {@attach fit(glyph[0])}>{@html glyph[1]}</svg>{/if}
{/snippet}

<span class={["folder", look.style, { open }]} data-icon="sidebar {row.id}" aria-hidden="true">
  {#if look.alone && look.icon}{@render emblem()}
  {:else}
    <span class="behind" style:clip-path={look.style ? hole(open) : undefined}>
      <svg class="back" width="16" height="16" style:transform={turned(true, open)}>
        <path d={lines.back} stroke-width={lines.line} /><foreignObject width="16" height="16" style:clip-path="path('{lines.back}')"><div class="shade"></div></foreignObject>
      </svg>
    </span>
    <span class="front" style:transform={turned(false, open)} style:--line="{lines.line}px">
      {@render emblem()}<span class="shade"></span>
    </span>
    {#if row.peeked && !open && !look.icon && !row.live?.icon}<svg class="dots" width="16" height="16"><circle cx="4" cy="10" r="1" /><circle cx="8" cy="10" r="1" /><circle cx="12" cy="10" r="1" /></svg>{/if}
  {/if}
</span>

<style>
  .folder { --tint: var(--folderTint); --fill: var(--folderFill); --behind: var(--folderBack); position: relative; display: grid; place-items: center; flex: none; width: 16px; height: 16px; color: var(--tint); }
  .white { --tint: rgb(255 255 255 / 0.92); --fill: rgb(255 255 255 / 0.22); --behind: var(--fill); }
  .black { --tint: rgb(0 0 0 / 0.8); --fill: rgb(0 0 0 / 0.12); --behind: var(--fill); }
  .behind, .back, .dots { position: absolute; inset: 0; overflow: visible; }
  .back, .front { transform-origin: 0 100%; }
  .back path { fill: var(--behind); stroke: var(--tint); }
  .front { position: absolute; left: 0; top: 4px; display: grid; place-items: center; width: 16px; height: 12px; }
  /* The line straddles the panel's edge, over its fill. */
  .front::before { content: ""; position: absolute; inset: 0; border-radius: 2px; background: var(--fill); }
  .front::after { content: ""; position: absolute; inset: calc(var(--line) / -2); border: var(--line) solid var(--tint); border-radius: calc(2px + var(--line) / 2); }
  .mark { position: relative; display: grid; place-items: center; line-height: 1; }
  .shade { position: absolute; inset: 0; opacity: 0; }
  .front .shade { border-radius: 2px; background: linear-gradient(133.15deg, transparent 5.9%, rgb(0 0 0 / 0.15) 94.1%); z-index: 1; }
  .back .shade { opacity: 0.2; background: linear-gradient(149deg, transparent, rgb(0 0 0 / 0.36) 85%); }
  .open .shade { opacity: 1; }
  .dots { fill: var(--tint); }
  /* The rows' own: SpaceListView.motion, opening and closing. */
  .behind, .back, .front, .shade { transition: 0.25s cubic-bezier(0.25, 0.1, 0.25, 1); transition-property: transform, opacity, clip-path; }
  .open :is(.behind, .back, .front, .shade) { transition-duration: 0.2s; transition-timing-function: cubic-bezier(0, 0, 0.58, 1); }
  @media (prefers-reduced-motion: reduce) { .behind, .back, .front, .shade { transition: none !important; } }
</style>
