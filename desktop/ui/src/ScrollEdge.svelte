<!-- A list of the sidebar while it scrolls [SidebarScroller]: a thin knob in the gutter beside its rows. `lines`: and one at an edge that rows are hidden past
  [SpaceListView.updateHairlines]. -->
<script lang="ts">
  let { list, dark, told, lines = false }: { list?: HTMLElement; dark: boolean; /** Changes with the rows. */ told?: unknown; lines?: boolean } = $props();
  const STAYS = 500; // an overlay scroller's, before it fades
  let box = $state({ top: 0, right: 0, left: 0, height: 0 }), knob = $state({ y: 0, height: 0 }), past = $state({ top: false, bottom: false });
  let shown = $state(false), held = false, hide: ReturnType<typeof setTimeout> | undefined;
  function look() {
    if (!list) return;
    const { scrollTop: at, clientHeight: height, scrollHeight: all, offsetTop: top, offsetLeft: left } = list, tall = Math.max(24, (height * height) / all), end = list.querySelector<HTMLElement>(".rest")?.offsetTop ?? all;
    box = { top, left, right: left + list.offsetWidth, height };
    knob = all > height + 0.5 ? { y: ((height - tall) * at) / (all - height), height: tall } : { y: 0, height: 0 };
    past = { top: at > 0.5, bottom: end - at > height + 0.5 };
  }
  function rest() { clearTimeout(hide); hide = setTimeout(() => { if (!held) shown = false; }, STAYS); }
  function scrolled() { look(); shown = knob.height > 0; rest(); }
  $effect(() => { void told; look(); });
  $effect(() => {
    const node = list;
    if (!node) return;
    const watch = new ResizeObserver(look);
    watch.observe(node);
    node.addEventListener("scroll", scrolled, { passive: true });
    return () => { watch.disconnect(); node.removeEventListener("scroll", scrolled); clearTimeout(hide); };
  });
  function hold(e: PointerEvent) {
    const from = list!.scrollTop, y = e.clientY, by = (list!.scrollHeight - box.height) / Math.max(1, box.height - knob.height), it = e.currentTarget as HTMLElement;
    it.setPointerCapture?.(e.pointerId);
    held = true;
    it.onpointermove = (m) => { list!.scrollTop = from + (m.clientY - y) * by; };
    it.onpointerup = it.onpointercancel = () => { it.onpointermove = null; held = false; rest(); };
  }
</script>

{#if lines}{#each ["top", "bottom"] as const as edge (edge)}<i class={["edge", { dark, past: past[edge] }]} data-edge={edge} style:left="{box.left}px" style:width="{box.right - box.left}px" style:top="{edge === "top" ? box.top : box.top + box.height - 1}px"></i>{/each}{/if}
<i class={["knob", { dark, shown }]} role="presentation" onpointerdown={hold} style:left="{box.right - 7}px" style:top="{box.top + knob.y + 2}px" style:height="{Math.max(0, knob.height - 4)}px"></i>

<style>
  i { position: absolute; }
  .edge { height: 1px; background: rgb(0 0 0 / 0.05); opacity: 0; pointer-events: none; transition: opacity 0.25s ease-in-out; }
  .edge.dark { background: rgb(255 255 255 / 0.07); }
  .past { opacity: 1; }
  .knob { z-index: 1; width: 4px; border-radius: 2px; background: rgb(0 0 0 / 0.3); opacity: 0; pointer-events: none; transition: opacity 0.25s; }
  .knob.dark { background: rgb(255 255 255 / 0.49); }
  .knob.shown { opacity: 1; pointer-events: auto; transition: none; }
</style>
