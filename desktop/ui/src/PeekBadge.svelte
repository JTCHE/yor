<!-- The page of a Peek, on the favorite it came from [FavoritePeekBadge]: it springs out of the tile's middle to its corner, and goes back into it. A grey
     square until its icon is there. -->
<script lang="ts">
  import Favicon from "./Favicon.svelte";
  import { moves, peekSpring, springAt } from "./motion";
  let { url, dark }: { url: string; dark: boolean } = $props();
  /** From the badge's middle to the tile's. */
  const middle = (node: Element) => { const tile = node.parentElement!; return [10 - 4 - tile.clientWidth / 2, tile.clientHeight / 2 - 10 + 4] as const; };
  const at = (x: number, y: number, s: number, opacity: number) => `translate: ${x * (1 - s)}px ${y * (1 - s)}px; scale: ${0.1 + 0.9 * s}; opacity: ${opacity}`;
  function comes(node: Element) {
    const [x, y] = middle(node);
    return { duration: moves() ? 600 : 0, css: (t: number) => { const s = t === 1 ? 1 : springAt([peekSpring.stiffness, peekSpring.damping, 0], t * 0.6); return at(x, y, s, Math.min(1, Math.max(0, s))); } };
  }
  function goes(node: Element) {
    const [x, y] = middle(node);
    return { duration: moves() ? peekSpring.outMs : 0, css: (t: number) => { const s = t * t; return at(x, y, s, s); } };
  }
</script>

<span class={["peek", { dark }]} in:comes out:goes><Favicon {url} /></span>

<style>
  .peek { --iconSide: 16px; position: absolute; z-index: 1; right: -4px; top: -4px; display: grid; place-items: center; width: 20px; height: 20px; border-radius: 6px; background: #fff; box-shadow: 0 1.5px 8px rgb(0 0 0 / 0.25); pointer-events: none; }
  .dark { background: #000; }
</style>
