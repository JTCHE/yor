<script lang="ts">
  import type { Attachment } from "svelte/attachments";
  import type { Command, PanesState, PaneState, Place, ShellState } from "./host";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";
  import DeveloperBar from "./DeveloperBar.svelte";
  import Hang from "./Hang.svelte";
  import Easel from "./Easel.svelte";
  import PaneBar from "./PaneBar.svelte";
  import { drag } from "./TabRow.svelte";
  import Elsewhere from "./Elsewhere.svelte";
  import { barHeight } from "./toolbar";

  let { panes, shell, corner, past, drags, window, away, slide, cover, send, open, besideLibrary, settled }: {
    panes: PanesState; shell: ShellState; /** The pane whose bar ends with Windows' buttons. */ corner?: string; /** And how far past the window it goes. */ past: number; /** The bar of a page alone moves the window; in a split it moves its pane. */ drags: boolean; window: string; away: (id: string) => boolean; slide?: ShellState["slide"]; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void;
    open: (items: MenuItem[], x: number, y: number, end?: boolean) => void;
    /** A press on a page beside the open Library, `settled` wide. */
    besideLibrary?: (e: PointerEvent) => void; settled?: number;
  } = $props();
  const icons = $derived(Object.fromEntries(panes.pins.map((t) => [t.id, t])));
  const several = $derived(panes.panes.length > 1);
  const at = (p: Place) => `left: ${p.x}px; top: ${p.y}px; width: ${p.width}px; height: ${p.height}px`;

  // A slide lasts 0.2 s from when it is told; the panes jump to any other place.
  let slid = 0;
  let curve = $state<string>();
  $effect.pre(() => {
    if (!slide || slide.n === slid) return;
    slid = slide.n;
    if (!moves()) return;
    curve = `cubic-bezier(${slide.curve.join()})`;
    const over = setTimeout(() => (curve = undefined), 220);
    return () => clearTimeout(over);
  });

  let held = $state<number>();
  /** [SplitPaneLayout.handleHitOutset] It takes the pointer over the pages' edges too. */
  const grabbed = ({ frame: f, sideways }: PanesState["dividers"][number], by = panes.grab ?? 0): Place =>
    sideways ? { ...f, x: f.x - by, width: f.width + 2 * by } : { ...f, y: f.y - by, height: f.height + 2 * by };
  function divide(event: PointerEvent, n: number, sideways: boolean) {
    if (event.button !== 0) return;
    const node = event.currentTarget as HTMLElement, from = sideways ? event.clientX : event.clientY;
    node.setPointerCapture(event.pointerId);
    held = n;
    node.onpointermove = (e) => send({ do: "divider", title: "drag", n, x: (sideways ? e.clientX : e.clientY) - from });
    node.onpointerup = node.onpointercancel = () => { node.onpointermove = node.onpointerup = node.onpointercancel = null; held = undefined; send({ do: "divider", title: "end" }); };
  }

  // A pane is dragged by its bar onto another, which it trades places with.
  let carried = $state<{ pane: PaneState; x: number; y: number }>();
  let root = $state<HTMLElement>();
  function carry(event: PointerEvent, pane: PaneState) {
    if (event.button !== 0) return;
    if (!pane.focused) send({ do: "paneAct", id: pane.id, title: "focus" });
    if (!several) return;
    const node = event.currentTarget as HTMLElement, { clientX: x0, clientY: y0, pointerId } = event;
    const move = (e: PointerEvent) => {
      if (!carried && Math.hypot(e.clientX - x0, e.clientY - y0) < 3) return;
      if (!carried) node.setPointerCapture(pointerId);
      carried = { pane, x: e.clientX, y: e.clientY };
    };
    const up = (e: PointerEvent) => {
      node.removeEventListener("pointermove", move);
      node.removeEventListener("pointerup", up);
      node.removeEventListener("pointercancel", up);
      const box = root?.getBoundingClientRect();
      if (carried && box && e.type === "pointerup") send({ do: "paneMove", id: pane.id, x: e.clientX - box.x, y: e.clientY - box.y });
      carried = undefined;
    };
    node.addEventListener("pointermove", move);
    node.addEventListener("pointerup", up);
    node.addEventListener("pointercancel", up);
  }
</script>

<div class={["panes", { sliding: curve }]} style:--slide={curve} bind:this={root}>
  {#if panes.glow}{#each panes.panes as p (p.id)}{#if p.focused}<div class="glow" style={at(p.frame)}></div>{/if}{/each}{/if}
  {#each panes.panes as p (p.id)}
    <section class={["pane", { empty: p.empty && !p.easel }]} data-pane={p.id} aria-current={p.focused || undefined} aria-label={p.title} style={at(p.frame)}>
      {#if p.bar && p.floats}<Hang bar={shell.peek ? undefined : shell.floatBar} height={32} corner="var(--contentCornerRadius) var(--contentCornerRadius) 0 0" {cover} {send}><PaneBar pane={p} {shell} width={p.frame.width} several={false} {icons} {send} {open} /></Hang>
      {:else if p.bar}<div role="presentation" data-drag={(drags && !several) || undefined} onpointerdown={(e) => carry(e, p)}>{#if p.bar.developer}<DeveloperBar pane={p} {shell} room={p.id !== corner ? 0 : several && !shell.sidebar ? 206 : 174} past={p.id === corner ? past : 0} width={p.frame.width} {several} {icons} {send} {open} />{:else}<PaneBar pane={p} {shell} room={p.id !== corner ? 0 : several && !shell.sidebar ? 206 : 174} past={p.id === corner ? past : 0} lead={p.id !== corner && shell.look?.right && p.frame.x < 1 ? past : 0} width={p.frame.width} {several} {icons} {send} {open} />{/if}</div>{/if}
      {const easel = $derived(p.easel ? shell.easels?.find((e) => e.page === p.id) : undefined)}
      {#if easel}<div class="away" style:top="{p.floats ? 0 : barHeight(p.bar)}px">{#key easel.board.id}<Easel {easel} {send} {open} />{/key}</div>{/if}
      {#if away(p.id)}<div class="away" style:top="{p.floats ? 0 : barHeight(p.bar)}px"><Elsewhere {window} id={p.id} {send} /></div>{/if}
      {#if besideLibrary && (!p.empty || p.easel) && !away(p.id)}<div class="away" data-beside style:top="{p.floats ? 0 : barHeight(p.bar)}px" {@attach cover(settled, p.frame.x, p.frame.width, p.frame.height)} role="presentation" onpointerdown={besideLibrary}></div>{/if}
      {#if p.id === panes.ringed && panes.ring}<i class="ring" style:border-color={panes.ring}></i>{/if}
    </section>
  {/each}
  {#each panes.dividers as d, n (n)}
    <div class={["divider", { sideways: d.sideways, held: held === n }]} role="separator" aria-orientation={d.sideways ? "vertical" : "horizontal"} style={at(grabbed(d))} {@attach cover(d.frame.x, d.frame.y, d.frame.width, d.frame.height)}
      style:--rest={panes.pill} style:--over={panes.pillHover} onpointerdown={(e) => divide(e, n, d.sideways)} ondblclick={() => send({ do: "divider", title: "even", n })}><i></i></div>
  {/each}
  {#if panes.region}<div class="region" style={at(panes.region.frame)}>{#if panes.region.label}<span>{panes.region.label}</span>{/if}</div>{/if}
</div>
{#if drag.tab || carried}<div class="over" {@attach cover()}></div>{/if}
{#if carried}<div class="card" style:left="{carried.x}px" style:top="{carried.y}px">{carried.pane.title}</div>{/if}

<style>
  .panes { position: absolute; inset: 0; }
  .panes > div, .pane { position: absolute; }
  .sliding > * { transition: left 0.2s var(--slide), top 0.2s var(--slide), width 0.2s var(--slide), height 0.2s var(--slide); }
  /* 26 % black, a Gaussian of sigma 3.6, 0.8 low. */
  .pane { border-radius: var(--contentCornerRadius); box-shadow: 0 0.8px 7.2px rgb(0 0 0 / 0.26); }
  .pane.empty { background: var(--emptyCard); box-shadow: none; }
  .away { position: absolute; inset: 0; border-radius: var(--contentCornerRadius); }
  .glow { border-radius: var(--contentCornerRadius); box-shadow: 0 0 13px rgb(255 255 255 / 0.46); }
  .ring { position: absolute; inset: 0; border: 2px solid; border-radius: var(--contentCornerRadius); pointer-events: none; }
  .divider { display: grid; place-items: center; touch-action: none; cursor: row-resize; }
  .divider.sideways { cursor: col-resize; }
  .divider i { width: 24px; height: 2px; border-radius: 1px; background: #fff; opacity: var(--rest); transition: opacity 0.12s; }
  .divider.sideways i { width: 2px; height: 24px; }
  .divider:hover i, .divider.held i { opacity: var(--over); }
  .region { display: grid; place-items: center; border: 1px solid light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.1)); border-radius: var(--contentCornerRadius); background: light-dark(rgb(0 0 0 / 0.03), rgb(255 255 255 / 0.04)); overflow: hidden; }
  .region span { max-width: calc(100% - 16px); padding: 6px 12px; border-radius: 999px; font-size: 13px; line-height: 16px; font-weight: 500; color: light-dark(#000, #fff); background: light-dark(rgb(255 255 255 / 0.92), rgb(56 56 56 / 0.92)); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .over { position: absolute; inset: 0; pointer-events: none; }
  .card { position: fixed; z-index: 7; display: grid; place-items: center; width: 216px; height: 238px; padding: 16px; translate: -50% -50%; border-radius: 22px; color: #fff; background: rgb(0 0 0 / 0.9); font-size: 13px; font-weight: 500; text-align: center; overflow: hidden; pointer-events: none; }
</style>
