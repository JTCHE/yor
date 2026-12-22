<script lang="ts">
  // What stands for a space: an emoji, an SF Symbol's name, or a picture, in the theme's ink when it is tinted.
  import type { Glyph } from "../icons";
  import type { IconOf } from "./host";
  import { found, known, more } from "./symbols";
  /** `size`: a symbol's points; a picture covers a quarter more, as an emoji does (SpaceIconImage.glyph). */
  let { icon, size, picture: covers }: { icon: IconOf; size: number; picture?: number } = $props();
  let late = $state.raw<{ name: string; glyph: Glyph }>();
  const now = $derived(icon.symbol ? known(icon.symbol) ?? (late?.name === icon.symbol ? late.glyph : undefined) : undefined);
  $effect(() => {
    const name = icon.symbol;
    if (name && !known(name)) more().then((all) => { late = { name, glyph: found(all, name) }; });
  });
  const picture = $derived(icon.image ? `url("data:image/png;base64,${icon.image}")` : "");
  const side = $derived(covers ?? Math.round(size * 1.25));
</script>

{#if icon.image}<i class={{ tinted: icon.tinted }} style:width="{side}px" style:height="{side}px" style:--picture={picture}></i>
{:else if icon.symbol}<svg width={size * 1.2} height={size * 1.2} viewBox={now?.[0] ?? "0 0 1 1"} fill="currentColor" aria-hidden="true">{@html now?.[1] ?? ""}</svg>
{:else}{icon.emoji}{/if}

<style>
  i { display: block; background: var(--picture) center / contain no-repeat; }
  i.tinted { background: currentColor; mask: var(--picture) center / contain no-repeat; }
  svg { display: block; }
</style>
