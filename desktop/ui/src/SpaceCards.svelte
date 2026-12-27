<!-- Library ▸ Spaces (SpacesManagerView.swift, its measures): each space a card in its own colours. -->
<script lang="ts">
  import ScrollEdge from "./ScrollEdge.svelte";
  import { t } from "./l10n";
  import { tip } from "./hangs";
  import type { Command, Row, ShellState, Space } from "./host";
  import Icon from "./Icon.svelte";
  import { cardSlot, cardX, rail } from "./library";
  import { folderMenu, spaceMenu, splitMenu, tabMenu, type MenuItem } from "./menus";
  import { colours } from "./palette";
  import LockedSpace from "./LockedSpace.svelte";
  import Rename from "./Rename.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import TabRow from "./TabRow.svelte";
  import { departs, drag, land, overLists } from "./drag.svelte";
  import DropLine from "./DropLine.svelte";
  import Slides from "./Slides.svelte";

  let { shell, send, open }: { shell: ShellState; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number, up?: boolean) => void } = $props();
  const C = rail.cards;
  let strip = $state<HTMLElement>();
  let naming = $state<string>();
  /** The card held by its handle: how far from its place, and where it would go. */
  let held = $state<{ id: string; x: number; y: number; to: number }>();
  /** Just let go, on its way to its place. */
  let landing = $state<string>();
  const lists = $state<Record<string, HTMLElement>>({});
  const find = (id: string) => { const all = (rows: Row[]): Row[] => rows.flatMap((r) => [r, ...all(r.children)]); return all(shell.spaces.flatMap((s) => [...s.pinned, ...s.today])).find((r) => r.id === id); };
  const moving = (id: string) => held?.id === id;
  const order = $derived.by(() => {
    const ids = shell.spaces.map((s) => s.id);
    if (held) { ids.splice(ids.indexOf(held.id), 1); ids.splice(held.to, 0, held.id); }
    return ids;
  });
  const menu = (e: MouseEvent, row: Row, pinned: boolean, space: Space) => {
    e.preventDefault();
    open(row.folder ? folderMenu(row, pinned, space, shell) : row.split ? splitMenu(row, pinned, space, shell) : tabMenu(row, pinned, space, shell), e.clientX, e.clientY);
  };
  function hold(event: PointerEvent, id: string, from: number) {
    if (event.button) return;
    const handle = event.currentTarget as HTMLElement, box = strip!;
    handle.setPointerCapture(event.pointerId);
    const x = event.clientX + box.scrollLeft, y = event.clientY, left = box.getBoundingClientRect().x;
    handle.onpointermove = (e) => {
      const at = e.clientX + box.scrollLeft;
      if (!held && Math.hypot(at - x, e.clientY - y) < 3) return;
      held = { id, x: at - x, y: e.clientY - y, to: cardSlot(at - left - C.lead, shell.spaces.length) };
    };
    const end = (drop: boolean) => () => {
      handle.onpointermove = handle.onpointerup = handle.onpointercancel = null;
      if (!held) return;
      const to = held.to;
      landing = id;
      setTimeout(() => (landing = undefined), 250);
      if (drop && to !== from) send({ do: "library", title: "moveSpace", id, n: to });
      held = undefined;
    };
    handle.onpointerup = end(true);
    handle.onpointercancel = end(false);
  }
</script>

<div class="strip" bind:this={strip} data-control role="presentation" ondrop={(e) => land(e, send)} ondragover={(e) => overLists(e, (id) => shell.spaces.find((s) => s.id === id))} ondragleave={departs}>
  {#each shell.spaces as space, at (space.id)}
    <section class={["card", { moving: moving(space.id), landing: landing === space.id }]} aria-label={space.title} style="{colours(space)}; left: {cardX(moving(space.id) ? at : order.indexOf(space.id))}px"
      style:translate={moving(space.id) ? `${held!.x}px ${held!.y}px` : undefined}>
      <div class="ground" style:background={space.palette.ground}>
        {#if space.palette.grain}<i style:background-image="url(./grain/{space.palette.grain.texture}.png)" style:opacity={space.palette.grain.opacity} style:mix-blend-mode={space.palette.grain.blend}></i>{/if}
      </div>
      <header class={{ dark: space.palette.dark }} role="presentation" oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(space, shell, "library"), e.clientX, e.clientY); }}>
        <span class="emoji" data-icon="card {space.id}"><SpaceIcon icon={space} size={13} /></span>
        {#if naming === space.id}<Rename id={space.id} title={space.title} send={(c) => { naming = undefined; send(c); }} />
        {:else}<button class="name" onclick={() => (naming = space.id)}>{space.title}</button>{/if}
        <button class="brush" aria-label={t("Edit Theme Color")} {@attach tip(() => ({ text: t("Edit Theme Color") }))} onclick={() => send({ do: "openTheme", id: space.id })}><Icon name="brush" size={14} /></button>
      </header>
      {#if space.locked}<div class="lock"><LockedSpace {space} {send} /></div>{:else}
      <Slides list={lists[space.id]} pinned={space.pinned} today={space.today} />
      <nav aria-label={space.title} class={{ carrying: !!drag.id }} data-space={space.id} bind:this={lists[space.id]}>
        <DropLine list={lists[space.id]} />
        {#each space.pinned as row, i (row.id)}<TabRow {row} selected={space.selectedTab} pinned list={space.pinnedList} index={i} renaming={shell.renaming} {send} menu={(e, r, p) => menu(e, r, p, space)} {find} />{/each}
        <div class="line"><hr />{#if space.today.length}<button aria-label={t("Clear Today")} {@attach tip(() => ({ text: t("Clear Today tabs"), keys: shell.tipKeys?.clearToday }))} onclick={() => send({ do: "act", id: space.id, title: "clearToday" })}>{t("Clear")}</button>{/if}</div>
        {#each space.today as row, i (row.id)}<TabRow {row} selected={space.selectedTab} pinned={false} list={space.todayList} index={i} renaming={shell.renaming} {send} menu={(e, r, p) => menu(e, r, p, space)} {find} />{/each}
        <div class="rest"></div>
      </nav>
      <ScrollEdge list={lists[space.id]} dark={space.palette.dark} told={space} lines />
      {/if}
      <button class="move" aria-label={t("Drag to Reorder Space")} {@attach tip(() => ({ text: t("Drag to Reorder Space") }))} onpointerdown={(e) => hold(e, space.id, at)}><Icon name="reorder" /></button>
      <button class="more" aria-label={t("%@ options", space.title)} onclick={(e) => open(spaceMenu(space, shell, "library"), e.clientX, e.clientY)}><Icon name="more" /></button>
    </section>
  {/each}
  <button class="plus" aria-label={t("New Space")} {@attach tip(() => ({ text: t("New Space") }))} style:left="{cardX(shell.spaces.length) - C.gap + C.plusGap}px" onclick={() => send({ do: "perform", title: "newSpace" })}><Icon name="plus" line={1.8} /></button>
  <span class="end" style:left="{cardX(shell.spaces.length) - C.gap + C.plusGap + C.plus}px"></span>
</div>

<style>
  .strip { position: absolute; inset: 0; overflow: auto hidden; scrollbar-width: thin; }
  .card { position: absolute; top: 48px; bottom: 48px; width: 240px; color: var(--ink); border-radius: 14px; box-shadow: 0 1px 12px rgb(0 0 0 / 0.15); transition: left 0.15s; }
  .moving { z-index: 2; transition: none; }
  .landing { z-index: 1; transition: left 0.25s, translate 0.25s; }
  .ground { position: absolute; inset: 0; z-index: -1; isolation: isolate; border-radius: inherit; overflow: hidden; }
  .card { isolation: isolate; }
  .ground i { position: absolute; inset: 0; background-size: 96px; }
  header { position: absolute; left: 8px; right: 8px; top: 7px; height: 36px; padding: 0 33px 0 36px; display: flex; align-items: center; border-radius: 9px; font-size: 13px; font-weight: 600; color: var(--sectionTitle); transition: background 0.15s; }
  header:hover { background: rgb(0 0 0 / 0.06); }
  header.dark:hover { background: rgb(255 255 255 / 0.1); }
  .emoji { position: absolute; left: 18px; translate: -50% 0; font-size: 14.5px; }
  .name { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; cursor: text; }
  .brush, .move, .more { position: absolute; display: grid; place-items: center; width: 28px; height: 28px; border-radius: 7px; color: var(--rowGlyph); }
  .brush { right: 4px; top: 4px; color: color-mix(in srgb, var(--ink) 30%, transparent); }
  .brush:hover { color: color-mix(in srgb, var(--ink) 82%, transparent); }
  .brush:hover, .move:hover, .more:hover { background: var(--hover); }
  .move { left: 8px; bottom: 8px; cursor: grab; touch-action: none; }
  .moving .move { cursor: grabbing; }
  .more { right: 8px; bottom: 8px; }
  nav { position: absolute; left: 0; right: 0; top: 40.5px; bottom: 42px; padding: 3px var(--rowInset) 0; display: flex; flex-direction: column; overflow-y: auto; scrollbar-width: none; }
  .lock { position: absolute; inset: 40.5px 0 42px; }
  nav > :global(*) { flex-shrink: 0; }
  .line { display: flex; align-items: center; height: var(--rowHeight); padding: 0 18px; }
  hr { flex: 1; height: 1px; margin: 0; border: 0; background: var(--separator); }
  .line button { display: none; margin-left: 10px; font-size: 10px; font-weight: 700; line-height: 14px; white-space: nowrap; color: var(--clear); }
  .card:hover .line button { display: block; }
  .line button:hover { color: var(--ink); }
  .line button:active { color: color-mix(in srgb, var(--ink) 82%, transparent); }
  nav.carrying { overflow-y: hidden; }
  .rest { flex: 1 0 24px; }
  .plus { position: absolute; top: calc(50% - 15px); display: grid; place-items: center; width: 30px; height: 30px; border-radius: 50%; background: var(--addFill); color: var(--addInk); }
  /* [SpaceManagerAddButton] the disc and its + trade colours, filling from the rim, with a pulse. */
  .plus { isolation: isolate; }
  .plus::before { content: ""; position: absolute; z-index: -1; inset: 0; border-radius: 50%; background: var(--addFill); scale: 0; }
  .plus:hover { background: var(--addInk); color: var(--addFill); animation: pulse 0.2s; }
  .plus:hover::before { animation: fill 0.15s linear; }
  @keyframes fill { from { scale: 1; } }
  @keyframes pulse { 25% { scale: 1; } 62% { scale: 1.13; } }
  .end { position: absolute; width: 37.5px; height: 1px; }
</style>
