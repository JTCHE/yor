<!-- A link dragged over the pages: they have it, but for the edges of each, where it opens a split [SplitDropProposal.linkEdgeBand]. -->
<script lang="ts">
  import type { Attachment } from "svelte/attachments";
  import { hand } from "./hand.svelte";
  import numbers from "./drag.json";
  import type { PaneState } from "./host";
  let { panes, cover }: { /** None: a page alone, all of the room. */ panes?: PaneState[]; cover: (...moves: unknown[]) => Attachment<HTMLElement> } = $props();
  const band = `${numbers.link}px`;
  const sides = [`inset: 0 auto 0 0; width: ${band}`, `inset: 0 0 0 auto; width: ${band}`, `inset: 0 0 auto; height: ${band}`, `inset: auto 0 0; height: ${band}`];
  const pages = $derived(panes ? panes.map((p) => ({ id: p.id, ...p.frame })) : [{ id: "", x: 0, y: 0, width: undefined, height: undefined }]);
</script>

{#if pages.length < hand.most}
  {#each pages as p (p.id)}
    <div class="page" style:left="{p.x}px" style:top="{p.y}px" style:width={p.width ? `${p.width}px` : "100%"} style:height={p.height ? `${p.height}px` : "100%"}>
      {#each sides as side (side)}<div class="linkEdge" style={side} {@attach cover(p.x, p.y, p.width, p.height)}></div>{/each}
    </div>
  {/each}
{/if}

<style>
  .page { position: absolute; pointer-events: none; }
  .linkEdge { position: absolute; pointer-events: auto; }
</style>
