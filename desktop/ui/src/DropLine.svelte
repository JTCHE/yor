<!-- Arc's insertion line, one to a list: it slides from place to place, and is at its first one at once [SpaceListView.updateDropChrome, SidebarListMetrics]. -->
<script lang="ts" module>
  /** Between which rows a drop goes: the line's middle in what `list` holds, where the rows there start, and their end. Nothing in an
      empty list, nor over a row that takes it in. */
  export function lineAt(list: HTMLElement, over: Over): { x: number; y: number; right: number } | undefined {
    const rows = [...list.querySelectorAll<HTMLElement>("[data-row]")].filter((r) => r.style.position !== "absolute"), depth = (r: HTMLElement) => Number(r.dataset.depth);
    if (!rows.length || over.at === "into") return undefined;
    const box = list.getBoundingClientRect(), half = (parseFloat(getComputedStyle(rows[0]!).marginBottom) || 0) / 2, indent = parseFloat(getComputedStyle(list).getPropertyValue("--indent")) || 0;
    const at = (r: HTMLElement, below: boolean, start = r, deeper = 0) => {
      const { y, bottom } = r.getBoundingClientRect(), { x, right } = start.getBoundingClientRect();
      return { x: x - box.x + deeper * indent, y: (below ? bottom + half : y - half) - box.y + list.scrollTop, right: right - box.x };
    };
    /** With the rows in it. */
    const last = (i: number) => { let end = i; while (rows[end + 1] && depth(rows[end + 1]!) > depth(rows[i]!)) end++; return rows[end]!; };
    if (over.row === "end") {
      const mine = rows.findIndex((r) => r.dataset.list === over.list), end = rows.findLastIndex((r) => r.dataset.list === over.list);
      return mine < 0 ? undefined : over.index ? at(last(end), true, rows[end]) : at(rows[mine]!, false);
    }
    const i = rows.findIndex((r) => r.dataset.row === over.row), row = rows[i];
    if (!row || !over.at) return undefined;
    return over.at === "before" ? at(row, false) : over.at === "top" ? at(row, true, row, row.dataset.flat ? 0 : 1) : at(last(i), true, row);
  }
</script>
<script lang="ts">
  import { untrack } from "svelte";
  import { drag, type Over } from "./drag.svelte";
  import { hand } from "./hand.svelte";
  let { list }: { list?: HTMLElement } = $props();
  let place = $state.raw<{ x: number; y: number; right: number }>(), shown = $state(false), first = $state(true);
  $effect(() => {
    const next = !(hand.cards && drag.id) && drag.over && list && lineAt(list, drag.over);
    untrack(() => {
      if (next) [first, place] = [!shown, next];
      shown = !!next;
    });
  });
</script>

{#if drag.id || drag.outside}<i class={["insertion", { shown, first }]} style:translate="0 {(place?.y ?? 0) - 4}px" style:left="{place?.x ?? 0}px" style:width="{(place?.right ?? 0) - (place?.x ?? 0)}px"></i>{/if}

<style>
  .insertion { position: absolute; z-index: 1; top: 0; height: 8px; opacity: 0; pointer-events: none; transition: translate 0.2s, left 0.2s, width 0.2s, opacity 0.2s; }
  .insertion.first { transition: opacity 0.2s; }
  .insertion.shown { opacity: 0.92; }
  /* A ring 2 px before the icon, and a line that ends 3 px in. */
  .insertion::before { content: ""; position: absolute; left: calc(var(--rowLeading) - 2px); right: 3px; height: 8px;
    background: radial-gradient(circle at 4px 4px, transparent 1.75px, var(--ink) 2.25px, var(--ink) 3.75px, transparent 4.25px) 0 0 / 8px 8px no-repeat, linear-gradient(var(--ink), var(--ink)) 8px 3px / calc(100% - 8px) 2px no-repeat; }
  @media (prefers-reduced-motion: reduce) { .insertion { transition: none; } }
</style>
