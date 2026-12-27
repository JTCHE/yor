<!-- The download on the Library button [LibraryButtonView]: it falls onto the glyph and takes it down with it, stands there faint while the window is behind
     others, moves into the open list, and half a minute after the last one ends turns into the glyph. Arc's badge stands there while it runs. -->
<script lang="ts">
  import Badge from "./DownloadBadge.svelte";
  import { bin as place, drop, falls, tuck } from "./flight";
  import type { DownloadStanding } from "./host";
  import { icon } from "./media";
  import { moves } from "./motion";

  let { bin, progress, listed, away }: { bin: DownloadStanding; progress?: number; /** In the open list instead of here. */ listed: boolean; away: boolean } = $props();
  const glyph = (node: Element) => node.closest("button")?.querySelector("canvas");
  let bare = $state(false);
  function comes(node: HTMLElement) {
    if (listed) return;
    node.animate?.([{ opacity: 0 }, {}], { duration: drop.fade });
    if (!moves()) return;
    node.animate?.(falls(drop.file), drop.ms);
    glyph(node)?.animate?.(falls(drop.glyph), drop.ms);
  }
  function goes(node: Element) {
    if (listed || !moves()) return { duration: 0 };
    glyph(node)?.animate?.([{ scale: 1, easing: "ease-in-out" }, { scale: tuck.peak, easing: "ease-in-out" }, { scale: 1 }], { duration: tuck.bounceMs, delay: tuck.ms });
    return { duration: tuck.ms, css: (t: number, u: number) => `opacity: ${t * (away ? 0.4 : 1)}; translate: ${-place.x * u}px ${-place.y * u}px; rotate: ${-tuck.turn * u}deg; scale: ${1 - (1 - tuck.scale) * u}` };
  }
</script>

<span class={["bin", { away, listed }]} {@attach comes} out:goes title={bin.name} style:left="{16 + place.x - place.side / 2}px" style:top="{16 + place.y - place.side / 2}px" style:width="{place.side}px" style:height="{place.side}px">
  {#if progress !== undefined}<Badge {progress} size={place.badge} />
  {:else if !bare}<img src={icon({ path: bin.name, cloud: true })} alt="" draggable="false" onerror={() => (bare = true)} />{:else}<i></i>{/if}
</span>

<style>
  .bin { position: absolute; display: grid; place-items: center; }
  .away { opacity: 0.4; }
  .listed { opacity: 0; }
  img, i { width: 100%; height: 100%; object-fit: cover; border-radius: 8px; }
  i { background: rgb(255 255 255 / 0.9); }
</style>
