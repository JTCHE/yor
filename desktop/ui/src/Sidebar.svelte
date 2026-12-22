<script lang="ts">
  import { shownAddress } from "./address";
  import DownloadBadge from "./DownloadBadge.svelte";
  import Downloads from "./Downloads.svelte";
  import Favicon from "./Favicon.svelte";
  import { favoriteGrid } from "./favorites";
  import type { Command, Download, Row, ShellState, Space } from "./host";
  import { clickFavorite, clickHeader, hand } from "./hand.svelte";
  import Icon from "./Icon.svelte";
  import LibraryButton from "./LibraryButton.svelte";
  import Lights from "./Lights.svelte";
  import BoostSparks from "./BoostSparks.svelte";
  import { createMenu, folderMenu, pickedMenu, spaceMenu, splitMenu, tabMenu, type MenuItem } from "./menus";
  import { moves, reveal, sidebar as sidebarSlide, sidebarMs, slide, tuck } from "./motion";
  import { fade } from "svelte/transition";
  import { marks } from "./PluginMark.svelte";
  import Rename from "./Rename.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import TabRow, { drag, endDrag, land, overEnd } from "./TabRow.svelte";

  let { shell, space, tab, colours, width, way, still, send, open, settled }: {
    shell: ShellState; space: Space; tab?: Row; colours?: string; width: number; way: number; /** The Library uncovers it: it is there at once. */ still: boolean; send: (c: Command) => void;
    open: (items: MenuItem[], x: number, y: number, up?: boolean) => void;
    /** It stopped moving; `docked` when it came from over the page. */
    settled: (docked: boolean) => void;
  } = $props();
  $effect.pre(() => { marks.all = shell.pluginIcons ?? {}; });
  // With tabs picked, the open one shows as the others do unless it is one of them.
  $effect.pre(() => { hand.picks = shell.picks?.ids ?? []; hand.canSplit = !!tab; hand.cards = !!shell.cards; });
  const blank = () => { if (shell.picks) send({ do: "picks", title: "clear" }); };
  const perform = (title: string) => send({ do: "perform", title });
  // SidebarTopBar: under 212 pt there is no room for the toggle beside the circles.
  const narrow = $derived(!shell.caption && width < 212);

  function menu(event: MouseEvent, row: Row, pinned: boolean) {
    event.preventDefault();
    const picked = (shell.picks?.ids.length ?? 0) > 1 && shell.picks!.ids.includes(row.id);
    open(picked ? pickedMenu(row, pinned, space, shell) : row.folder ? folderMenu(row, pinned, space, shell) : row.split ? splitMenu(row, pinned, space, shell) : tabMenu(row, pinned, space, shell), event.clientX, event.clientY);
  }
  // SidebarUIState.downloadsHoverChanged: the list opens 0.2 s into a hover of the Library button, and goes 0.07 s after the
  // pointer leaves the button, the list and the way between them. The rows stay drawn while they leave.
  let listed = $state<Download[]>([]);
  let library = $state<HTMLElement>();
  let list = $state<HTMLElement>();
  let hover: ReturnType<typeof setTimeout> | undefined;
  const listOpen = $derived(!!shell.downloads.rows?.length);
  $effect(() => { if (shell.downloads.rows?.length) listed = shell.downloads.rows; });
  $effect(() => () => clearTimeout(hover));
  function near(event: PointerEvent) {
    const over = (e?: HTMLElement) => { const r = e?.getBoundingClientRect(); return !!r && event.clientX >= r.x && event.clientX < r.right && event.clientY >= r.y && event.clientY < r.bottom; };
    const at = list?.querySelector("ul")?.getBoundingClientRect(), side = list?.getBoundingClientRect(), button = library?.getBoundingClientRect();
    const way = listOpen && !!at && !!side && !!button && event.clientX >= side.x && event.clientX < side.right && event.clientY >= at.y && event.clientY < button.y;
    hovers(over(library) || way);
  }
  let wanted = false;
  function hovers(on: boolean) {
    if (on === wanted) return;
    wanted = on;
    clearTimeout(hover);
    hover = setTimeout(() => send({ do: "downloadsOpen", on }), on ? 200 : 70);
  }
  // Out over the page, then docked: it grows into place while the page makes room [SidebarMotion].
  const floats = $derived(!!shell.floating && !shell.sidebar);
  let node = $state<HTMLElement>();
  let docking = $state(false), was = false;
  $effect.pre(() => {
    const now = floats;
    if (was && !now && shell.sidebar && node) {
      const m = 5, over = { duration: moves() ? sidebarMs : 0, easing: "cubic-bezier(0.3, 0.7, 0.5, 1)" };
      docking = true;
      node.animate([{ marginRight: `${-width}px`, transform: `translate(${m}px, ${m}px)` }, { marginRight: "0px", transform: "none" }], over).onfinish = () => { docking = false; settled(true); };
    }
    was = now;
  });
  // What came last decides how it goes: Svelte asks once it is on its way out.
  const enter = (n: HTMLElement) => still ? { duration: 0 } : floats ? reveal(n, { spring: shell.floating?.placed ? undefined : shell.floating?.spring }) : sidebarSlide(n);
  const leave = (n: HTMLElement) => n.classList.contains("floating") ? tuck(n) : sidebarSlide(n);

  $effect(() => {
    void shell.reveals;
    const on = shell.ring;
    (node?.querySelector("nav .ringed, .favorites .ringed") ?? (on ? null : node?.querySelector("nav .row.selected")))?.scrollIntoView?.({ block: "nearest" });
  });
  const grid = $derived(favoriteGrid(space.favorites.length, width - 16, shell.favoritesPerRow, shell.stretchesFavorites));
</script>

{#snippet newTab()}<button class={["new", { active: shell.bar && !shell.bar.push.text && (!space.selectedTab || tab), ringed: shell.ring === "newTab" }]} onclick={() => perform("newTab")}><Icon name="plus" line={1.5} />New Tab</button>{/snippet}

<aside class={{ floating: floats, docking }} style:width="{width}px" bind:this={node} in:enter|global out:leave|global onintroend={() => settled(false)}
  style:--edge={space.palette.floatingDark ? (shell.floating?.edge ?? 0) : 0} style:--rest="{shell.floating?.margin ?? 5}px" style:--corner="{shell.floating?.corner ?? 12}px" onpointermove={near} onpointerleave={() => hovers(false)}>
  {#if floats || docking}<div class="ground" style:background={space.palette.ground}>
    {#if space.palette.grain}<i style:background-image="url(./grain/{space.palette.grain.texture}.png)" style:opacity={space.palette.grain.opacity} style:mix-blend-mode={space.palette.grain.blend}></i>{/if}
  </div>{/if}
  <header data-drag class={{ caption: shell.caption }}>
    {#if !shell.caption}<Lights {send} />{/if}
    {#if !narrow}<button class="toggle" data-control aria-label="Hide Sidebar" onclick={() => perform("toggleSidebar")}><Icon name="sidebar" /></button>{/if}
    <span class="fill"></span>
    {#if !shell.navigationInBar}<div class="nav" data-control>
      <button aria-label="Back" disabled={!shell.back} onclick={() => perform("goBack")}><Icon name="back" /></button>
      <button aria-label="Forward" disabled={!shell.forward} onclick={() => perform("goForward")}><Icon name="forward" /></button>
      <button aria-label="Reload" onclick={() => perform("reload")}><Icon name="reload" /></button>
    </div>{/if}
  </header>
  {#if !shell.addressInBar}<button class={["address", { empty: !tab?.url || shell.ring, asking: shell.permission || shell.siteControls }]} onclick={() => perform(tab?.url ? "editURL" : "newTab")}>
    {#if !tab?.url || shell.ring}<Icon name="search" size={14} line={1.4} />{/if}<span>{tab?.url && !shell.ring ? shownAddress(tab.url) : "Search..."}</span>
    {#if tab?.url && !shell.ring}
      <span class="link" role="button" tabindex="-1" aria-label="Copy Link" title="Copy Link" onkeydown={() => {}}
        onclick={(e) => { e.stopPropagation(); perform("copyURL"); }}><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" aria-hidden="true"><path d="M6.800 9.200a2.600 2.600 0 0 0 3.700 0l2-2a2.600 2.600 0 0 0-3.700-3.700l-.7.7M9.200 6.800a2.600 2.600 0 0 0-3.700 0l-2 2a2.600 2.600 0 0 0 3.700 3.700l.7-.7" /></svg></span>
      <span class="sites" data-sites role="button" tabindex="-1" aria-label="Site Control Center" title="Site Control Center" onkeydown={() => {}}
        onclick={(e) => { e.stopPropagation(); send({ do: "siteControls", on: true }); }}>{#if shell.boosted}<BoostSparks button />{:else}<Icon name="sites" />{/if}</span>
    {/if}
  </button>{/if}

  <div class="column" bind:this={list}>
  <div class={["spaces", { under: listOpen }]} style:--list="{listed.length * 56 - 16}px" role="presentation" ondrop={(e) => land(e, send)} ondragover={(e) => { if (drag.id) e.preventDefault(); }}>
    {#key space.id}
      <section style={colours} in:slide={{ by: way }} out:slide={{ by: -way }}>
        {#if space.favorites.length || drag.id}
          <div class={["favorites", { blank: !space.favorites.length }]} role="presentation" ondragover={(e) => overEnd(e, space.favoritesList, "favorites", space.favorites.length)}
            style:grid-template-columns="repeat({grid.tracks}, 1fr)" style:gap={grid.gap === 8 ? undefined : `${grid.gap}px`} style:--tileHeight={grid.height ? `${grid.height}px` : undefined}>
            {#each space.favorites as f, i (f.id)}
              <button class={{ selected: f.id === space.selectedTab, target: drag.over?.row === f.id, ringed: shell.ring === f.id }} title={f.title} aria-label={f.title} draggable="true" style:grid-column={grid.span > 1 || grid.wide > 1 ? `span ${i < grid.short ? grid.span : grid.wide}` : undefined}
                ondragstart={() => { drag.id = f.id; drag.from = space.favoritesList; drag.tab = f; }} ondragend={endDrag}
                ondragover={(e) => { if (!drag.id) return; e.preventDefault(); e.stopPropagation(); drag.over = { list: space.favoritesList, index: i, row: f.id, after: false }; }}
                oncontextmenu={(e) => menu(e, f, true)} onclick={(e) => clickFavorite(e, f, send)}
                onauxclick={(e) => { if (e.button === 1) send({ do: "act", id: f.id, title: "middleClick" }); }}><Favicon url={f.url} row={f} /></button>
            {/each}
          </div>
        {/if}
        {#if shell.moveTo}<h1 class="blank" oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(space, shell), e.clientX, e.clientY); }}>
          <span class="name">{space.title}</span><button class="moveTo" onclick={(e) => open(spaceMenu(space, shell), e.clientX, e.clientY)}>Move to…</button>
        </h1>{:else if !space.headerHidden}<h1 oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(space, shell), e.clientX, e.clientY); }}>
          <span class="emoji" data-icon="sidebar {space.id}"><SpaceIcon icon={space} size={13} /></span>
          {#if shell.renaming === space.id}<Rename id={space.id} title={space.title} {send} />{:else}
            <button class="name" onclick={() => clickHeader(space, send)}>{space.title}</button>{/if}
          <button class="more" aria-label="Space menu" onclick={(e) => open(spaceMenu(space, shell), e.clientX, e.clientY)}><Icon name="more" /></button>
        </h1>{/if}
        <nav class={{ bare: space.headerHidden && !space.favorites.length }} aria-label={space.title}>
          {#each space.pinned as row, i (row.id)}<TabRow {row} selected={space.selectedTab} pinned list={space.pinnedList} index={i} renaming={shell.renaming} ring={shell.ring} {send} {menu} />{/each}
          <div class={["line", { target: drag.over?.row === "line" }]} role="presentation" ondragover={(e) => overEnd(e, space.pinnedList, "line", space.pinned.length)}>
            <hr />{#if space.today.length}<button aria-label="Clear Today" onclick={() => send({ do: "act", id: space.id, title: "clearToday" })}><Icon name="down" size={12} line={1.5} />Clear</button>{/if}
          </div>
          {#if !shell.newTabBelow}{@render newTab()}{/if}
          {#each space.today as row, i (row.id)}<TabRow {row} selected={space.selectedTab} pinned={false} list={space.todayList} index={i} renaming={shell.renaming} ring={shell.ring} {send} {menu} />{/each}
          {#if shell.newTabBelow}{@render newTab()}{/if}
          <div class="rest" role="presentation" onpointerdown={blank} ondblclick={() => perform("newTab")} ondragover={(e) => overEnd(e, space.todayList, "rest", space.today.length)}
            oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(space, shell, "list"), e.clientX, e.clientY); }}></div>
        </nav>
      </section>
    {/key}
  </div>
  <Downloads rows={listed} shown={listOpen} {send} {open} />
  </div>

  <footer>
    <LibraryButton bind:node={library} dark={space.palette.dark} press={() => shell.downloads.progress === undefined ? send({ do: "library", title: "open" }) : send({ do: "library", title: "show", url: "downloads" })}>{#if shell.downloads.progress !== undefined}<span class="bin" transition:fade={{ duration: 200 }}><DownloadBadge progress={shell.downloads.progress} /></span>{/if}</LibraryButton>
    <div class="dock">
      {#each shell.standalone || shell.hidesDock ? [] : shell.spaces as s (s.id)}
        <button class={["space", { current: s.id === space.id, dot: !s.emoji && !s.symbol && !s.image, dark: space.palette.dark }]} data-icon="dock {s.id}" title={s.title} aria-label={s.title}
          oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(s, shell, "dock"), e.clientX, e.clientY, true); }}
          onclick={() => send({ do: "focusSpace", id: s.id })}>{#if s.emoji || s.symbol || s.image}<SpaceIcon icon={s} size={11} picture={16} />{/if}</button>
      {/each}
    </div>
    {#if shell.incognito}<span class="side"></span>{:else}<button class="side add" aria-label="Create" onclick={(e) => { const b = e.currentTarget.getBoundingClientRect(); open(createMenu(space, shell.standalone), b.x + b.width / 2 - 194, b.y - 10, true); }}><Icon name="plus" /></button>{/if}
  </footer>
</aside>

<style>
  aside { display: flex; flex-direction: column; flex: none; min-width: 0; }
  /* [FloatingSidebarController] 7 % black round it, 5 px out with a 1.5 px Gaussian edge. */
  .floating { position: absolute; z-index: 2; left: var(--rest); top: var(--rest); bottom: var(--rest); border-radius: var(--corner); box-shadow: 0 0 3px 5px rgb(0 0 0 / 0.07); }
  .docking { z-index: 2; }
  .ground { position: absolute; inset: 0; z-index: -1; isolation: isolate; border-radius: inherit; overflow: hidden; }
  .ground i { position: absolute; inset: 0; background-size: 96px; }
  .floating::after { content: ""; position: absolute; inset: 0; border-radius: inherit; border: 1px solid rgb(255 255 255 / var(--edge)); pointer-events: none; }
  /* [FocusRingLayer] */
  aside :global(.ringed) { position: relative; }
  aside :global(.ringed)::after { content: ""; position: absolute; inset: 0; border: 2px solid var(--ink); border-radius: var(--tabFillCorner); pointer-events: none; }
  .favorites :global(.ringed)::after { border-radius: var(--tileCorner); }
  header { display: flex; align-items: center; flex: none; height: 44px; padding: 4px 6px 0 0; position: relative; }
  .fill { flex: 1; }
  header .toggle, .nav button { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; color: var(--secondary); transition: background 0.15s; }
  .nav button:disabled { opacity: 0.35; background: none; }
  .toggle { position: absolute; left: 77px; }
  .nav { display: flex; gap: 2px; }
  /* Without the circles the row starts where they did. */
  .caption { padding: 4px 0 0 6px; }
  .caption .toggle { position: static; margin-right: 2px; }
  .caption .fill { order: 1; }
  header .toggle:hover, .nav button:hover, .side:hover { background: var(--hover); }
  .address { display: flex; align-items: center; gap: 9px; flex: none; height: var(--addressHeight); margin: 2px 8px 8px; padding: 0 4px 0 13px; border-radius: 12px; background: var(--pill); color: var(--address);
             font-size: 13px; transition: background 0.15s; overflow: hidden; }
  .address:hover { background: var(--pillHover); }
  .address.empty { padding-left: 11px; color: var(--placeholder); font-weight: 500; }
  .address > span:first-of-type { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; mask-image: linear-gradient(to left, transparent, #000 16px); }
  .link, .sites { display: none; place-items: center; width: 28px; height: 28px; border-radius: 8px; color: var(--secondary); }
  aside:hover .link, aside:hover .sites, .asking .link, .asking .sites { display: grid; }
  .link:hover, .sites:hover { background: var(--hover); }
  .column { position: relative; display: flex; flex-direction: column; flex: 1; min-height: 0; }
  .spaces { display: grid; flex: 1; min-height: 0; overflow: hidden; }
  /* The tabs go from 3 px above the first download, and come back over the 170 px above that. */
  .spaces.under { pointer-events: none; mask-image: linear-gradient(to top, transparent calc(var(--list) + 1px), #000 calc(var(--list) + 171px)); }
  .bin { position: absolute; right: -4px; top: -4px; pointer-events: none; }
  /* Its own colours: the space left keeps them while it slides away. */
  section { grid-area: 1 / 1; color: var(--ink); display: flex; flex-direction: column; min-width: 0; min-height: 0; padding: 0 var(--rowInset); }
  .favorites { display: grid; gap: var(--tileGap); margin-bottom: 8px; }
  .favorites.blank { height: var(--tileHeight); border-radius: var(--tileCorner); background: var(--pill); }
  .favorites button { display: grid; place-items: center; height: var(--tileHeight); border-radius: var(--tileCorner); background: var(--pill);
    transition: background 0.15s, scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  .favorites button:hover, .favorites button.selected { background: var(--pillHover); }
  .favorites button.selected { box-shadow: inset 0 0 0 2px var(--separator); }
  .favorites button.target { box-shadow: inset 0 0 0 2px var(--ink); }
  .favorites button:active { scale: 0.99; }
  /* [SpaceHeaderView] the icon's centre at 18.25, the name at 36, 13 pt semibold. */
  h1 { position: relative; display: flex; align-items: center; flex: none; height: var(--rowHeight); margin: 0; padding: 0 6.5px 0 36px; border-radius: 12px; font-size: var(--spaceNameSize); font-weight: 600; color: var(--sectionTitle); transition: background 0.15s; }
  h1:hover { background: var(--hover); }
  /* [BlankHeader] 5 pt higher and its tabs 1.5 pt closer; "Move to…" ends 15 pt in, while the pointer is over the sidebar. */
  h1.blank { padding: 0 15px 0 8px; margin: -5px 0 -1.5px; }
  h1.blank:hover { background: none; }
  .moveTo { position: relative; z-index: 0; display: none; font-size: 11px; font-weight: 500; color: var(--secondary); }
  aside:hover .moveTo, .moveTo:focus-visible { display: block; }
  .moveTo:active::before { content: ""; position: absolute; z-index: -1; inset: 50% -12.5px auto -11px; height: 27.5px; translate: 0 -50%; border-radius: 8px; background: var(--hover); }
  /* [SpaceColumnView.place] under the address, with neither favorites nor a header. */
  nav.bare { margin-top: -3px; }
  .emoji { position: absolute; left: 18.25px; translate: -50% 0; font-size: 14px; }
  .blank .name { height: auto; }
  .name { flex: 1; min-width: 0; height: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .more { display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; opacity: 0; }
  h1:hover .more, .more:focus-visible { opacity: 1; }
  .more:hover { background: var(--hover); }
  nav { display: flex; flex-direction: column; flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; }
  nav > :global(*) { flex-shrink: 0; }
  /* [DividerRowView] 18 pt in at both ends; ↓ Clear while the pointer is over the sidebar. */
  .line { display: flex; align-items: center; gap: 10px; height: var(--rowHeight); padding: 0 18px; }
  hr { flex: 1; height: 1px; margin: 0; border: 0; background: var(--separator); }
  .line.target hr { height: 2px; background: var(--ink); }
  .line button { display: none; align-items: center; gap: 3px; font-size: 11px; font-weight: 500; color: var(--clear); }
  aside:hover .line button, .line button:focus-visible { display: flex; }
  .line button:hover { color: var(--ink); }
  .new { display: flex; align-items: center; gap: 10px; width: 100%; height: var(--rowHeight); padding: 0 var(--rowLeading); margin-bottom: var(--rowSpacing); color: var(--secondary); border: solid transparent; border-width: var(--rowFillInset) 0;
         border-radius: calc(var(--tabFillCorner) + var(--rowFillInset)); background-clip: padding-box; transition: background 0.1s; }
  .new:hover { background-color: var(--hover); }
  .new.active { background-color: var(--selected); color: var(--ink); }
  .rest { flex: 1 0 24px; }
  /* [SpaceDockView] 36 pt, 6 pt from the bottom. */
  footer { display: flex; align-items: center; flex: none; height: 36px; margin: 8px 8px 6px; }
  .side { position: relative; display: grid; place-items: center; flex: none; width: 32px; height: 32px; border-radius: 8px; color: var(--secondary); transition: background 0.25s; }
  .dock { display: flex; justify-content: center; flex: 1; min-width: 0; overflow-x: auto; scrollbar-width: none; }
  .space { display: grid; place-items: center; flex: none; width: var(--dockCellWidth); height: 32px; font-size: var(--dockIconSize); border-radius: 8px; filter: grayscale(1); opacity: 0.55;
    transition: background 0.25s, filter 0.25s, opacity 0.25s, scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  .space:hover { background: var(--hover); opacity: 0.85; }
  .space:active { scale: 0.92; }
  .space.current { filter: none; opacity: 1; }
  /* SpaceDock.dotAlpha. */
  .space.dot { filter: none; opacity: 1; }
  .dot::after { content: ""; width: 8px; height: 8px; border-radius: 50%; background: rgb(0 0 0 / 0.25); }
  .dot.current::after { background: rgb(0 0 0 / 0.5); }
  .dot.dark::after { background: rgb(255 255 255 / 0.18); }
  .dot.dark.current::after { background: rgb(255 255 255 / 0.5); }
</style>
