<script lang="ts" module>
  /** [SidebarCreationMenuView] its size, its rows' tops and its lines. */
  export const size = [210, 296], tops = [8, 48, 105, 145, 202, 242], lines = [96, 193];
  const clamp = (v: number, low: number, high: number) => Math.max(Math.min(v, high), low);
  /** [SidebarCreationMenuLayout.place] over the +, inside the window, its tail on the +. */
  export function hung(middle: number, top: number, width: number, wide = size[0]!) {
    const x = clamp(middle - (wide - 16), 6, width - wide - 6);
    return { x, y: Math.max(4, top - 10 - size[1]!), tail: clamp(middle - x - 3.5, 18, wide - 18) };
  }
</script>
<script lang="ts">
  // The + menu (SidebarCreationMenu): Arc's, in the space's colours.
  import { untrack } from "svelte";
  import CreateMark from "./CreateMark.svelte";
  import type { Command, Palette } from "./host";
  import type { Making } from "./menus";
  import { bezier, moves } from "./motion";
  let { rows, middle, top, tones, keys = {}, width, send, close }: { rows: Making[]; /** The +'s. */ middle: number; top: number; tones?: Palette["menu"]; keys?: Record<string, string>; width: number; send: (c: Command) => void; close: () => void } = $props();
  /** "Ctrl+Alt+Shift+E" is longer than ⌥⌘E: wider than the Mac's when a name and its keys need it. */
  let wide = $state(size[0]!);
  const fit = (menu: HTMLElement) => { wide = Math.max(size[0]!, ...[...menu.querySelectorAll("button")].map((b) => 38 + 21 + [...b.children].reduce((sum, e) => sum + e.clientWidth, 0))); };
  const at = $derived(hung(middle, top, width, wide));
  const usable = $derived(rows.flatMap((r, i) => (r.off ? [] : [i])));
  // Return makes a tab: the last row is picked as it opens.
  let picked = $state<number | undefined>(untrack(() => rows.findLastIndex((r) => !r.off)));
  const choose = (i?: number) => { const row = i === undefined ? undefined : rows[i]; if (row?.off) return; close(); if (row) send({ do: "perform", title: row.id }); };
  function key(e: KeyboardEvent) {
    const by = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (by) { const now = picked === undefined ? (by === 1 ? -1 : 0) : usable.indexOf(picked); picked = usable[(now + by + usable.length) % usable.length]; }
    else if (e.key === "Enter") { if (picked !== undefined) choose(picked); }
    else if (e.key === "Escape") close();
    else return;
    e.preventDefault();
    e.stopPropagation();
  }
  const ease = bezier(0.215, 0.61, 0.355, 1);
  /** [ArcMenuMotion] from 95 % about the tail's tip in 100 ms, clear in 50; gone in 70. */
  const grow = (_: Element) => ({ duration: moves() ? 100 : 0, easing: (t: number) => t, css: (t: number) => `scale: ${0.95 + 0.05 * ease(t)}; opacity: ${ease(Math.min(1, 2 * t))}` });
  const go = (_: Element) => ({ duration: moves() ? 70 : 0, easing: ease, css: (t: number) => `scale: ${0.95 + 0.05 * t}; opacity: ${t}` });
</script>

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }} oncontextmenu={(e) => { e.preventDefault(); if (e.target === e.currentTarget) close(); }}>
  <div class="menu create" role="menu" tabindex="-1" {@attach (node: HTMLElement) => { untrack(() => fit(node)); node.focus(); }} onkeydown={key} onpointerleave={() => (picked = undefined)} in:grow|global out:go|global
    style:left="{at.x}px" style:top="{at.y}px" style:width="{wide}px" style:height="{size[1]}px" style:transform-origin="{at.tail}px 100%"
    style:--fill={tones?.fill} style:--over={tones?.hover} style:--line={tones?.separator} style:--keys={tones?.shortcut} style:--off={tones?.disabled} style:--ink={tones?.ink}>
    <i class="card"></i><svg class="tail" width="12" height="7" style:left="{at.tail - 6}px" aria-hidden="true"><path d="M0 0L6 7L12 0Z" fill="var(--fill)" /></svg>
    {#each lines as y}<hr style:top="{y}px" />{/each}
    {#each rows as row, i (row.id)}
      <button class={{ picked: i === picked }} role="menuitem" disabled={row.off} style:top="{tops[i]}px" onpointermove={() => (picked = row.off ? undefined : i)} onclick={() => choose(i)}><CreateMark name={row.mark} /><span class="name">{row.title}</span>{#if keys[row.id]}<kbd>{keys[row.id]}</kbd>{/if}</button>
    {/each}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .menu { position: absolute; outline: 0; color: var(--ink); filter: drop-shadow(0 0 0.5px rgb(0 0 0 / 0.35)) drop-shadow(0 8px 14px rgb(0 0 0 / 0.26)); }
  .card { position: absolute; inset: 0 0 6px; border-radius: 12px; background: var(--fill); }
  .tail { position: absolute; bottom: 0; }
  hr { position: absolute; left: 10px; right: 10px; height: 1px; margin: 0; border: 0; background: var(--line); }
  button { position: absolute; left: 8px; right: 8px; display: flex; align-items: center; height: 40px; padding: 0 13px 0 9px; border-radius: 7px; color: inherit; white-space: nowrap; }
  .name { margin-left: 9px; font-size: 13px; font-weight: 600; }
  button.picked { background: var(--over); }
  button:disabled, button:disabled kbd { color: var(--off); }
  .name, kbd { flex: none; }
  kbd { margin-left: auto; font: inherit; font-size: 12px; font-weight: 500; color: var(--keys); }
</style>
