<!-- What follows the pointer: the row as it is at rest on a rounded card [SpaceListView.dragImage], picked rows as a stack with their
     count [lineStack], a favorite as a light card with its icon. The system draws the picture taken of it (setDragImage). Where the engine
     can take that one away (drag_picture.h), and under a finger, it is this that follows, and then it changes with what is under it:
     a dark card over the pages [PageSplitDrop.showCard], a tile over the empty favorites [FavoritesEmptyCard.showTile]. -->
<script lang="ts">
  import { flushSync } from "svelte";
  import { t } from "./l10n";
  import { drag, paints } from "./drag.svelte";
  import numbers from "./drag.json";
  import DragCard from "./DragCard.svelte";
  import Favicon from "./Favicon.svelte";
  import type { Command, Row, Space } from "./host";
  import { hand } from "./hand.svelte";
  import { moves } from "./motion";
  import { colours } from "./palette";

  let { space, card, carries, solid = false, send }: { /** Nothing shows through a picture: X11 without a compositor paints what is clear in it. */ solid?: boolean; space: Space; /** A room is open for it among the pages. */ card: boolean; /** The engine takes the system's picture away. */ carries: boolean; send: (c: Command) => void } = $props();
  const { badge, fold, out, step } = numbers.stack;
  /** `float`: on cards [SidebarDragGap.floatingFrame], see-through and over the pointer, as wide as the gap's rows; `whole`: an open folder with what is in it. */
  let taken = $state<{ kind: "row" | "tile" | "float"; whole?: boolean; width: number; height: number; count: number; /** Where it was pressed in it. */ dx: number; dy: number }>();
  /** Room around for the stack's cards, its badge and a favorite's shadow. */
  const room = $derived(solid && !carries && taken && taken.kind !== "tile" && taken.count < 2 ? 0 : Math.max(out, 2 * step, 6));
  let box = $state<HTMLElement>(), front = $state<HTMLElement>();
  /** [SidebarDragGap.stackTitle] */
  const words = (rows: Row[]) => rows.length > fold ? t("%@ and %@ more", rows[0]!.title, rows.length - 1) : rows.map((r) => r.title).join(", ");

  /** The row, without what the pointer shows on it. */
  function still(node: HTMLElement): HTMLElement {
    const copy = node.cloneNode(true) as HTMLElement;
    for (const e of [copy, ...copy.querySelectorAll<HTMLElement>("*")]) {
      for (const name of e.getAttributeNames()) if (name.startsWith("data-") || name === "draggable" || name.startsWith("aria-")) e.removeAttribute(name);
    }
    copy.querySelectorAll(".close, .region, .combine, .drop").forEach((e) => e.remove());
    copy.style.margin = "0";
    return copy;
  }
  const spot = (id: string) => document.querySelector<HTMLElement>(`section:not([inert]) :is([data-row="${id}"], [data-tile="${id}"])`);
  function takes(node: HTMLElement, dx?: number, dy?: number) {
    const { x, y, width, height } = node.getBoundingClientRect(), rows = drag.rows, tile = !!node.dataset.tile, float = hand.cards && !tile, fold = float ? node.closest<HTMLElement>(".row.folder")?.parentElement?.closest<HTMLElement>(".fold.card") : undefined;
    going?.cancel();
    going = drag.returns = undefined;
    taken = { kind: tile ? "tile" : "row", width, height, count: rows.length, dx: dx ?? width / 2, dy: dy ?? height / 2 };
    if (float) {
      const box = fold?.getBoundingClientRect(), less = numbers.float.less;
      taken = { ...taken, kind: "float", whole: !!box, width: box?.width ?? width, height: box?.height ?? height - less, dx: taken.dx + (box ? x - box.x : 0), dy: (box ? y - box.y + height / 2 : (height - less) / 2) + numbers.float.lift };
    }
    flushSync();
    if (fold) {
      const copy = still(fold);
      // No more of it than can be seen.
      [...copy.querySelectorAll(".row")].slice(40).forEach((e) => e.remove());
      copy.style.height = "100%";
      front!.append(copy);
    } else if (tile) front!.append(...[...node.children].slice(0, 1).map((e) => e.cloneNode(true)));
    else {
      const copy = still(node), title = copy.querySelector(".title");
      if (rows.length > 1 && title) title.textContent = words(rows);
      front!.append(copy);
    }
  }
  function lifts(event: DragEvent, node: HTMLElement) {
    const { x, y } = node.getBoundingClientRect();
    takes(node, event.clientX - x, event.clientY - y);
    event.dataTransfer?.setDragImage?.(box!, taken!.dx + room, taken!.dy + room);
  }
  /** Of a row of another window, this one's draws it if it is in sight. */
  function adopts(id: string) { const node = spot(id); if (node) takes(node); }

  // A link's own picture is the program's it comes from, but over the pages.
  const look = $derived(card && (drag.tab || drag.link) ? "card" : taken && drag.over?.row === "favorites" && !space.favorites.length ? "tile" : undefined);
  const mine = $derived(!!drag.inside && (!!look || !!taken) && (!!drag.id || !!drag.link));
  const carried = $derived(mine && carries && !drag.finger), drawn = $derived(carried || mine && !!drag.finger);
  $effect(() => { if (!carried) return; send({ do: "carry", on: true }); return () => send({ do: "carry", on: false }); });
  let at = { x: 0, y: 0 };
  const level = $derived(taken?.kind === "float" && !taken.whole && drag.listed && !look ? drag.level : undefined);
  /** Straight on the element: a dragged row moves over a hundred times a second. */
  function stands() { if (box) box.style.translate = drawn ? `${level?.x !== undefined ? level.x - room : at.x - (taken?.dx ?? 0) - room}px ${at.y - (taken?.dy ?? 0) - room}px` : ""; }
  function follows(to: { x: number; y: number }) { at = to; if (drawn) stands(); }
  $effect(() => { void [drawn, box, taken, level]; stands(); });
  const linked = $derived(drag.link && (drag.link.title && drag.link.title !== drag.link.url ? drag.link.title : URL.parse(drag.link.url)?.host || drag.link.url));
  let going: Animation | undefined;
  /** Home, to where its row is now; it is a while there already when its row is out of sight. */
  function returns(id: string, at: { x: number; y: number }) {
    const to = spot(id)?.getBoundingClientRect();
    if (!taken || !box || !to?.height || !moves()) return;
    const from = `${at.x - taken.dx - room}px ${at.y - taken.dy - room}px`;
    going = box.animate([{ translate: from }, { translate: `${to.x - room}px ${to.y - room}px` }], { duration: 250, easing: "ease-out" });
    drag.returns = true;
    going.onfinish = () => { going = taken = drag.returns = undefined; };
  }
  $effect(() => paints({ lifts, adopts, follows, returns }));
  $effect(() => { if (!drag.id && !going) taken = undefined; });
</script>

{#if taken || look}
  <div class={["ghost", taken?.kind, { drawn, solid: solid && !drawn }]} bind:this={box} style="{colours(space)}; color-scheme: {space.palette.dark ? "dark" : "light"}; --floats: {numbers.float.opacity}; padding: {room}px; --under: {space.palette.ground}" aria-hidden="true" inert>
    {#if look && drawn}
      <div class="look" style:left="{room + (look === "tile" ? taken!.dx : (taken?.width ?? 0) / 2)}px" style:top="{room + (look === "tile" ? taken!.dy : (taken?.height ?? 0) / 2)}px">
        {#if look === "tile"}<div class="favorite"><Favicon url={drag.rows[0]?.url} row={drag.rows[0]} /></div>
        {:else}<DragCard title={drag.tab?.title ?? linked ?? ""} url={drag.tab?.url ?? drag.link?.url} row={drag.tab} />{/if}
      </div>
    {/if}
    {#if taken}<div class={["stand", { other: look && drawn }]} style:width="{level && drawn ? level.width : taken.width}px" style:height="{taken.height}px">
      {#if taken.count > 1}{#each taken.count > fold ? [2, 1] : [1] as k (k)}<i style:translate="{k * step}px {k * step}px"></i>{/each}{/if}
      <div class={{ card: taken.kind !== "tile", header: taken.kind === "float" && drag.rows[0]?.folder, tile: taken.kind === "tile", edged: taken.count > 1 }} bind:this={front}></div>
      {#if taken.count > 1}<b style:height="{badge}px" style:min-width="{badge}px" style:top="{-out}px" style:right="{-out}px">{taken.count}</b>{/if}
    </div>{/if}
  </div>
{/if}

<style>
  /* Out of sight but on its way home: the picture of it is the system's. */
  .ghost { position: fixed; z-index: 9; left: 0; top: 0; translate: -4000px; width: max-content; font-size: var(--titleSize); color: var(--ink); pointer-events: none; }
  .drawn { will-change: translate; }
  .solid { background: var(--under); }
  .other { visibility: hidden; }
  .look { position: absolute; translate: -50% -50%; }
  /* White at 47 % with a rim of 2 at 77 %, and its icon a tenth darker. */
  .favorite { display: grid; place-items: center; box-sizing: border-box; width: var(--tileHeight); height: var(--tileHeight); --iconSide: 16px; --blank: 0.25; border: 2px solid rgb(255 255 255 / 0.77); border-radius: var(--tileCorner); background: rgb(255 255 255 / 0.47) padding-box; }
  .favorite > :global(*) { filter: brightness(0.9); }
  .stand { position: relative; }
  .stand > div { position: absolute; inset: 0; }
  /* [SidebarDensity.rowCorner] 10 where a tab's fill has 12. */
  .card, .stand > i { border-radius: calc(var(--tabFillCorner) * 5 / 6); background: light-dark(rgb(255 255 255 / 0.92), rgb(46 46 46 / 0.92)); }
  .stand > i { position: absolute; inset: 0; }
  /* The open tab's fill, or the folder's box. */
  .float :is(.card, .stand > i) { opacity: var(--floats); border-radius: var(--tabFillCorner); background: var(--selected); }
  .float .card { display: grid; align-content: center; overflow: hidden; }
  .float .card.header { border-radius: var(--cardCorner); background: none; }
  .stand > i, .edged { box-shadow: inset 0 0 0 1px light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); }
  .stand > b { position: absolute; display: grid; place-items: center; box-sizing: border-box; padding: 0 5px; border-radius: 9px; font-size: 11px; font-weight: 700; color: #fff; background: light-dark(#ff3b30, #ff453a); }
  .tile { display: grid; place-items: center; --iconSide: var(--tileFavicon); border-radius: var(--tileCorner); background: rgb(255 255 255 / 0.67); box-shadow: 0 1px 4px rgb(0 0 0 / 0.18); }
</style>
