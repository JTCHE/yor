<!-- [PaneCardView.setToolbarRevealed] a bar that hides until it is needed: it slides over the page's top, from above its card. -->
<script lang="ts">
  import type { Snippet } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import type { Command } from "./host";
  import { hang } from "./motion";

  let { bar, height, corner = "", over, landed, cover, send, children }: {
    bar?: { out: boolean; ms: number[] }; height: number; /** The round of the card's top. */ corner?: string; /** The page it is over, where it isn't in it. */ over?: HTMLElement; /** It is all the way out. */ landed?: () => void; cover?: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; children: Snippet;
  } = $props();
  let place = $state<HTMLElement>();
  let told = "";
  /** Its slide, for one that leaves with its bar: the window's buttons went elsewhere, and there is no `bar` to ask. */
  let ms = $state([0, 0]);
  $effect.pre(() => { if (bar) ms = bar.ms; });
  // Where the pointer finds it: the page it is over, which may move with the window.
  $effect(() => {
    void bar;
    const page = over ?? place?.parentElement;
    if (!page) return;
    const tell = () => { const r = page.getBoundingClientRect(), now: Command = { do: "barArea", x: r.x, y: r.y, width: r.width, height: r.height, n: height }; if (told !== (told = JSON.stringify(now))) send(now); };
    const watch = new ResizeObserver(tell);
    tell();
    watch.observe(page);
    return () => watch.disconnect();
  });
</script>

<div class="place" bind:this={place}></div>
{#if bar?.out}
  <div class="hang" style:height="{height + 1}px" style:border-radius={corner} {@attach cover?.(height)}>
    <div in:hang|global={{ ms: ms[0]! }} out:hang|global={{ ms: ms[1]! }} onintroend={landed}>{@render children()}<i></i></div>
  </div>
{/if}

<style>
  .place { position: absolute; inset: 0; pointer-events: none; }
  .hang { position: absolute; z-index: 2; inset: 0 0 auto; overflow: hidden; }
  /* [PaneCardView.floatingEdge] */
  i { position: absolute; inset: auto 0 0; height: 1px; background: rgb(0 0 0 / 0.14); }
  .hang > div { position: relative; padding-bottom: 1px; }
</style>
