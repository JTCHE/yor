<!-- The pop-ups Chromium held back on the page `id` (rectangle.on.rectangle.slash in the Mac's bars): a button while there are any. -->
<script lang="ts">
  import type { MenuItem } from "./menus";
  import { over, popupMenu } from "./pages.svelte";
  let { id, open }: { id?: string; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const held = $derived(over.popups.find((p) => p.page === id));
  function press(e: Event) {
    e.stopPropagation();
    const at = (e.currentTarget as HTMLElement).getBoundingClientRect();
    open(popupMenu(held!), at.x, at.bottom + 4);
  }
</script>

{#if held}<span class="popups" role="button" tabindex="-1" aria-label={held.title} title={held.title} onclick={press} onkeydown={() => {}} onpointerdown={(e) => e.stopPropagation()}>
  <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5.500 4.500V3.800A1.300 1.300 0 0 1 6.800 2.500h5.900A1.300 1.300 0 0 1 14 3.800v4.400a1.300 1.300 0 0 1-1.300 1.300H12M3.300 6h6A1.300 1.300 0 0 1 10.600 7.300v4.400a1.300 1.300 0 0 1-1.300 1.300h-6A1.300 1.300 0 0 1 2 11.700V7.300A1.300 1.300 0 0 1 3.300 6ZM2 2l12 12" /></svg>
</span>{/if}

<style>
  .popups { display: grid; flex: none; place-items: center; width: 28px; height: 26px; border-radius: 7px; color: var(--barDim, var(--secondary)); }
  .popups:hover { background: var(--barHover, var(--hover)); }
</style>
