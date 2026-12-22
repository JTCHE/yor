<script lang="ts" module>
  /** The row being dragged, and where it would land. */
  export const drag = $state<{ id?: string; /** The list it comes from. */ from?: string; /** A tab, with a page of its own. */ tab?: Row; over?: Spot & { row: string; after: boolean }; combine?: { row: string; leading: boolean } }>({});
  let hold: ReturnType<typeof setTimeout> | undefined, resting: string | undefined;
  export const endDrag = () => { clearTimeout(hold); resting = undefined; drag.id = drag.from = drag.tab = drag.over = drag.combine = undefined; };
  /** The row let go over a list. */
  export function land(event: DragEvent, send: (c: Command) => void) {
    event.preventDefault();
    const { id, over, combine } = drag;
    endDrag();
    if (id && combine) send({ do: "combine", id, url: combine.row, on: combine.leading });
    else if (id && over && over.row !== id) send({ do: "moveItem", id, url: over.list, n: over.index });
  }
  /** Over what follows the last row, or the line: the end of that list. */
  export function overEnd(event: DragEvent, list: string, row: string, count: number) {
    if (!drag.id) return;
    event.preventDefault();
    event.stopPropagation();
    drag.over = { list, index: count, row, after: true };
  }
</script>
<script lang="ts">
  import { onMiddle, splitHold, spot, type Spot } from "./drop";
  import Favicon from "./Favicon.svelte";
  import FolderGlyph from "./FolderGlyph.svelte";
  import type { Command, Row } from "./host";
  import Icon from "./Icon.svelte";
  import LiveAccessory from "./LiveAccessory.svelte";
  import { place } from "./motion";
  import Rename from "./Rename.svelte";
  import SplitRow from "./SplitRow.svelte";
  import Self from "./TabRow.svelte";

  let { row, selected, pinned, list, index, renaming, ring, send, menu, depth = 0, live = false }: {
    row: Row; selected?: string; pinned: boolean; list: string; index: number; renaming?: string; ring?: string;
    send: (c: Command) => void; menu: (e: MouseEvent, row: Row, pinned: boolean) => void; depth?: number;
    /** In a live folder, which fills itself: nothing goes in from outside, and its tabs make no split. */ live?: boolean;
  } = $props();
  const lead = $derived(`calc(var(--rowLeading) + ${depth} * var(--indent))`);
  const mark = $derived(drag.over?.row === row.id && drag.id !== row.id ? (drag.over.into ? "into" : drag.over.after ? "after" : "before") : undefined);

  function over(event: DragEvent) {
    if (!drag.id) return;
    event.preventDefault();
    event.stopPropagation();
    if (live && drag.from !== list) return nowhere();
    const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
    const share = (event.clientY - box.y) / box.height, leading = event.clientX < box.x + box.width / 2;
    if (drag.tab && !live && !row.folder && !row.split?.full && drag.id !== row.id && onMiddle(share)) {
      drag.over = undefined;
      if (drag.combine?.row === row.id) drag.combine.leading = leading;
      else if (resting !== row.id) {
        clearTimeout(hold);
        drag.combine = undefined;
        resting = row.id;
        hold = setTimeout(() => (drag.combine = { row: row.id, leading }), splitHold);
      }
      return;
    }
    clearTimeout(hold);
    resting = undefined;
    drag.combine = undefined;
    const at = spot(list, index, share, row.folder ? row.id : undefined);
    drag.over = at.into && row.live ? undefined : { ...at, row: row.id, after: share >= 0.5 };
  }
  function nowhere() {
    clearTimeout(hold);
    resting = undefined;
    drag.over = drag.combine = undefined;
  }
  function start(event: DragEvent) {
    drag.id = row.id;
    drag.from = list;
    if (!row.folder && !row.split) drag.tab = row;
    event.dataTransfer?.setData("text/uri-list", row.url ?? "");
    if (event.dataTransfer) event.dataTransfer.effectAllowed = "move";
  }
</script>

{#if row.folder}
  <div transition:place class={["row", "folder", mark, { ringed: ring === row.id }]} role="presentation" draggable="true" ondragstart={start} ondragend={endDrag}
    ondragover={over} oncontextmenu={(e) => menu(e, row, pinned)}>
    <button class="open" style:padding-left={lead} aria-expanded={row.expanded === true} onclick={() => send({ do: "toggleFolder", id: row.id })}>
      <FolderGlyph {row} />
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class="title">{row.title}</span>{/if}
    </button>
    {#if row.live && renaming !== row.id}<LiveAccessory {row} {send} />{/if}
  </div>
  {#if row.expanded}
    <div in:place={{ as: "open" }} out:place={{ as: "close" }}>
      {#if row.live?.status}<button class={["status", { opens: row.live.status.url }]} style:padding-left="calc(var(--rowLeading) + {depth + 1} * var(--indent) + var(--favicon) + 11px)"
        style:--in="calc({depth + 1} * var(--indent))" tabindex={row.live.status.url ? 0 : -1} onclick={() => { if (row.live?.status?.url) send({ do: "liveFolder", id: row.id, title: "status" }); }}><span>{row.live.status.text}</span></button>{/if}
      {#each row.children as child, i (child.id)}
        <Self row={child} {selected} {pinned} list={row.id} index={i} {renaming} {ring} {send} {menu} depth={depth + 1} live={!!row.live} />
      {/each}
    </div>
  {:else}
    <!-- FolderPeek: a closed folder keeps the open tab in sight, one level in. -->
    {#each row.peeked ?? [] as p (p.row.id)}<Self row={p.row} {selected} {pinned} list={p.list} index={p.index} {renaming} {ring} {send} {menu} depth={depth + 1} live={!!row.live} />{/each}
  {/if}
{:else if drag.combine?.row === row.id && drag.tab}
  <!-- CombineDropPreview: the two side by side, the dragged one in a dashed box. -->
  <div class={["row", "combine", { leading: drag.combine.leading }]} role="presentation" ondragover={over}>
    {#each [row, drag.tab] as half, i (half.id)}<div class={["half", { dashed: i }]}><Favicon url={(half.split ? half.children[0] : half)?.url} /><span class="title">{half.title}</span></div>{/each}
  </div>
{:else if row.split}
  <div transition:place class={["row", "split", { selected: row.children.some((c) => c.id === selected), ringed: ring === row.id }, mark]} role="presentation" draggable="true" ondragstart={start}
    ondragend={endDrag} ondragover={over} oncontextmenu={(e) => menu(e, row, pinned)}>
    <SplitRow {row} {selected} {pinned} {depth} {renaming} {send} />
  </div>
{:else}
  <div transition:place class={["row", { selected: row.id === selected, ringed: ring === row.id }, mark]} role="presentation" draggable="true" ondragstart={start}
    ondragend={endDrag} ondragover={over} oncontextmenu={(e) => menu(e, row, pinned)}>
    <button class="open" style:padding-left={lead} title={row.title} aria-current={row.id === selected ? "page" : undefined}
      onclick={() => send({ do: "selectTab", id: row.id })}
      onauxclick={(e) => { if (e.button === 1) send({ do: "closeTab", id: row.id }); }}>
      <Favicon url={row.url} {row} />
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class="lines"><span class={["title", { unread: row.unread }]}>{row.title}</span>{#if row.subtitle}<small>{row.subtitle}</small>{/if}</span>{/if}
    </button>
    {#if row.audible || row.muted}
      <button class="glyph" aria-label={row.muted ? "Unmute" : "Mute"} onclick={() => send({ do: "act", id: row.id, title: "mute" })}><Icon name={row.muted ? "muted" : "speaker"} /></button>
    {/if}
    <button class="close" aria-label="Close {row.title}" onclick={() => send({ do: "closeTab", id: row.id })}><Icon name="close" size={14} line={1.6} /></button>
  </div>
{/if}

<style>
  /* The row is 40 high; its fill stays rowFillInset in from the top and bottom, as SidebarRowViews draws it. */
  .row { position: relative; display: flex; align-items: center; width: 100%; height: var(--rowHeight); margin-bottom: var(--rowSpacing);
         border: solid transparent; border-width: var(--rowFillInset) 0; border-radius: calc(var(--tabFillCorner) + var(--rowFillInset)) / calc(var(--tabFillCorner) + var(--rowFillInset)); background-clip: padding-box;
         transition: background 0.1s, scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  /* [SidebarRowPress] */
  .row:active { scale: 0.992; }
  .row:hover { background-color: var(--hover); }
  .selected, .selected:hover { background-color: var(--selected); }
  .open { display: flex; align-items: center; gap: var(--tabTitleGap); flex: 1; min-width: 0; height: 100%; padding-right: 8px; }
  .title { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; mask-image: linear-gradient(to left, transparent, #000 16px); }
  .lines { display: flex; flex-direction: column; flex: 1; min-width: 0; text-align: left; }
  .lines .title { flex: none; }
  small { overflow: hidden; font-size: 11px; line-height: 14px; font-weight: 400; white-space: nowrap; color: var(--tertiary); mask-image: linear-gradient(to left, transparent, #000 16px); }
  /* [LiveStatusRowView] three lines of 12 pt at most, 8 over and under. */
  .status { position: relative; display: block; width: 100%; padding: 8px 10px 8px 0; font-size: 12px; line-height: 15px; text-align: left; color: var(--tertiary); cursor: default; }
  .status span { position: relative; display: -webkit-box; overflow: hidden; -webkit-box-orient: vertical; -webkit-line-clamp: 3; line-clamp: 3; }
  .status.opens:hover { color: var(--secondary); }
  .status.opens:hover::before { content: ""; position: absolute; inset: var(--rowFillInset) 0 var(--rowFillInset) var(--in); border-radius: var(--tabFillCorner); background: var(--hover); }
  .unread { font-weight: 600; }
  button.glyph, .close { display: grid; place-items: center; flex: none; width: 24px; height: 24px; margin-right: 8px; border-radius: 6px; color: var(--rowGlyph); }
  .close { display: none; color: var(--rowClose); }
  .row:hover .close, .close:focus-visible { display: grid; }
  .close:hover, button.glyph:hover { background: var(--hover); }
  .before::before, .after::after { content: ""; position: absolute; left: 8px; right: 8px; height: 2px; border-radius: 1px; background: var(--ink); opacity: 0.6; }
  .before::before { top: -3px; }
  .after::after { bottom: -4px; }
  .combine, .combine:hover { gap: 1px; padding: 0; background-color: var(--selected); box-shadow: inset 0 0 0 1.5px color-mix(in srgb, var(--ink) 35%, transparent), 0 2px 6px rgb(0 0 0 / 0.1); border-width: 0; border-radius: 12px; animation: grow 0.34s cubic-bezier(0.34, 1.36, 0.64, 1); }
  .combine.leading { flex-direction: row-reverse; }
  .half { position: relative; display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; height: 100%; padding: 0 14px 0 10px; animation: open 0.34s cubic-bezier(0.34, 1.36, 0.64, 1); }
  .dashed::before { content: ""; position: absolute; inset: 4px; border: 1.25px dashed color-mix(in srgb, var(--ink) 45%, transparent); border-radius: 9px; background: var(--hover); z-index: -1; }
  @keyframes grow { from { scale: 0.97; } }
  @keyframes open { from { flex-grow: 0.001; opacity: 0; } }
  .into { background-color: var(--selected); }
</style>
