<script lang="ts">
  // What stands for a space: an emoji, an SF Symbol's name, or a picture [SpaceIconTint]: of one colour, in the theme's ink.
  import type { Glyph } from "../icons";
  import type { IconOf } from "./host";
  import { reads, tints } from "./picture";
  import { found, known, more } from "./symbols";
  /** `size`: a symbol's points; a picture covers a quarter more, as an emoji does (SpaceIconImage.glyph). */
  let { icon, size, picture: covers, foot }: { icon: IconOf; size: number; picture?: number; /** At the sidebar's foot a picture of several colours is in two shades of the ink while its space is closed. */ foot?: { open: boolean; dark: boolean } } = $props();
  let late = $state.raw<{ name: string; glyph: Glyph }>();
  const now = $derived(icon.symbol ? known(icon.symbol) ?? (late?.name === icon.symbol ? late.glyph : undefined) : undefined);
  $effect(() => {
    const name = icon.symbol;
    if (name && !known(name)) more().then((all) => { late = { name, glyph: found(all, name) }; });
  });
  const picture = $derived(icon.image ? `url("data:image/png;base64,${icon.image}")` : "");
  $effect(() => { if (icon.image) void reads(icon.image); });
  const tint = $derived(icon.image ? tints.get(icon.image) : undefined);
  const two = $derived(foot && tint && !tint.one ? (foot.dark ? tint.dark : tint.light) : undefined);
  const side = $derived(covers ?? Math.round(size * 1.25));
</script>

{#if icon.image}<i class={{ tinted: tint?.one ?? icon.tinted, two, shut: two && !foot!.open }} style:--shades={two} style:width="{side}px" style:height="{side}px" style:--picture={picture}></i>
{:else if icon.symbol}<svg width={size * 1.2} height={size * 1.2} viewBox={now?.[0] ?? "0 0 1 1"} fill="currentColor" aria-hidden="true">{@html now?.[1] ?? ""}</svg>
{:else}{icon.emoji}{/if}

<style>
  i { display: block; background: var(--picture) center / contain no-repeat; }
  i.tinted { background: currentColor; mask: var(--picture) center / contain no-repeat; }
  i.two { position: relative; background: none; }
  i.two::before, i.two::after { content: ""; position: absolute; inset: 0; transition: opacity 0.25s cubic-bezier(0.25, 0.1, 0.25, 1); }
  i.two::before { background: var(--picture) center / contain no-repeat; }
  i.two::after { background: currentColor; mask: var(--shades) center / contain no-repeat; }
  i.two.shut::before, i.two:not(.shut)::after { opacity: 0; }
  @media (prefers-reduced-motion: reduce) { i.two::before, i.two::after { transition: none; } }
  svg { display: block; }
</style>
