<!-- [SidebarJumpPill] back to the open tab, while its row is scrolled wholly past an edge of the list (GitHub #1747). -->
<script lang="ts">
  import { t } from "./l10n";
  import { past, measures, tip } from "./hangs";
  import Icon from "./Icon.svelte";
  import { bezier, moves, springAt } from "./motion";

  let { list, title, told }: { list?: HTMLElement; /** The open tab's. */ title: string; /** Changes with the rows. */ told: unknown } = $props();
  const { jump } = measures, ease = bezier(0.3, 0, 0.2, 1);
  let edge = $state<"top" | "bottom">();
  let place = $state({ top: 0, height: 0 });
  let scrolling = 0, clicked = $state(false);
  const row = () => list?.querySelector("[aria-current=page]")?.closest(".row");
  function look() {
    if (!list || scrolling) return;
    const it = row();
    edge = it ? past(it.getBoundingClientRect(), list.getBoundingClientRect()) : undefined;
    if (edge) { clicked = false; place = { top: list.offsetTop, height: list.offsetHeight }; }
  }
  $effect(() => { void told; look(); });
  $effect(() => {
    const node = list;
    if (!node) return;
    const watch = new ResizeObserver(look);
    watch.observe(node);
    node.addEventListener("scroll", look, { passive: true });
    return () => { watch.disconnect(); node.removeEventListener("scroll", look); cancelAnimationFrame(scrolling); scrolling = 0; };
  });
  function go() {
    const node = list, it = row();
    clicked = true;
    edge = undefined;
    if (!node || !it) return;
    const box = it.getBoundingClientRect(), from = node.scrollTop, to = Math.max(0, Math.min(from + box.y + box.height / 2 - node.getBoundingClientRect().y - node.clientHeight / 2, node.scrollHeight - node.clientHeight));
    if (!moves()) { node.scrollTop = to; return look(); }
    const start = performance.now(), step = () => {
      const t = Math.min(1, (performance.now() - start) / jump.scrollMs);
      node.scrollTop = from + (to - from) * ease(t);
      scrolling = t < 1 ? requestAnimationFrame(step) : 0;
      if (!scrolling) look();
    };
    scrolling = requestAnimationFrame(step);
  }
  // A spring of 0.25 s with 0.3 of bounce, from 4 px past its place and three quarters of its size.
  const w = (2 * Math.PI) / 0.25, spring = [w * w, 2 * 0.7 * w, 0], ms = 450;
  const comes = (_: Element) => { const from = edge === "top" ? -4 : 4; return { duration: moves() ? ms : 0, css: (t: number) => { const s = t >= 1 ? 1 : springAt(spring, (t * ms) / 1000); return `opacity: ${Math.min(1, (t * ms) / 120)}; translate: 0 ${from * (1 - s)}px; scale: ${0.75 + 0.25 * s}`; } }; };
  const goes = (_: Element) => () => ({ duration: moves() && !clicked ? 150 : 0, css: (t: number) => `opacity: ${1 - (1 - t) ** 2}` });
</script>

{#if edge}
  <button in:comes out:goes aria-label={t("Scroll to the open tab")} onclick={go} {@attach tip(() => ({ text: title.trim() }))}
    style:top="{edge === "top" ? place.top + jump.inset : place.top + place.height - jump.inset - jump.side}px" style:width="{jump.side}px" style:height="{jump.side}px"
    style:--fill={jump.fill} style:--arrow={jump.arrow} style:--hover={jump.hover} style:--press={jump.press} style:--hoverMs="{jump.hoverMs}ms" style:--pressMs="{jump.pressMs}ms"><i><span style:rotate={edge === "top" ? "-90deg" : "90deg"}><Icon name="arrow" size={jump.arrowSize} line={2} /></span></i></button>
{/if}

<style>
  button { position: absolute; z-index: 1; left: 50%; margin-left: -14px; border-radius: 50%; }
  i { display: grid; place-items: center; width: 100%; height: 100%; border-radius: 50%; color: var(--arrow); background: var(--fill); transition: scale var(--hoverMs) ease-out; }
  span { display: grid; }
  button:hover i { scale: var(--hover); }
  button:active i { scale: var(--press); transition-duration: var(--pressMs); }
  @media (prefers-reduced-motion: reduce) { i { transition: none; } }
</style>
