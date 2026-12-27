<script lang="ts">
  import { blursPage } from "./glass";
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import Dock from "./Dock.svelte";
  import { shownAddress } from "./address";
  import DownloadBadge from "./DownloadBadge.svelte";
  import UpdateCard from "./UpdateCard.svelte";
  import DownloadRenameCard from "./DownloadRenameCard.svelte";
  import Downloads from "./Downloads.svelte";
  import Favicon from "./Favicon.svelte";
  import dragNumbers from "./drag.json";
  import { changes, edge } from "./drop";
  import { arrives, begin, departs, drag, ends, land, nowhere, overLists, overPlace, tells } from "./drag.svelte";
  import DropGap from "./DropGap.svelte";
  import DropLine from "./DropLine.svelte";
  import Slides from "./Slides.svelte";
  import { favoriteGrid, slotAt } from "./favorites";
  import { iconSource } from "./icons.svelte";
  import { glow } from "./look";
  import { isDark, tileStyle } from "./tints";
  import { tintOf } from "./tints.svelte";
  import type { Command, Download, Row, ShellState, Space, WindowTold } from "./host";
  import WindowButtons from "./WindowButtons.svelte";
  import { clickFavorite, clickHeader, hand } from "./hand.svelte";
  import { tip } from "./hangs";
  import BarGlyph from "./BarGlyph.svelte";
  import FavoritesCard from "./FavoritesCard.svelte";
  import Icon from "./Icon.svelte";
  import Navigation from "./Navigation.svelte";
  import Player from "./Player.svelte";
  import Island from "./Island.svelte";
  import { restHeight } from "./player";
  import AgentCards from "./AgentCards.svelte";
  import AgentFace from "./AgentFace.svelte";
  import { marks as atWork } from "./agentPages.svelte";
  import JumpButton from "./JumpButton.svelte";
  import DownloadBin from "./DownloadBin.svelte";
  import { bin, tray } from "./flight";
  import LibraryButton from "./LibraryButton.svelte";
  import Lights from "./Lights.svelte";
  import LockedSpace from "./LockedSpace.svelte";
  import BoostSparks from "./BoostSparks.svelte";
  import Address from "./Address.svelte";
  import { appMenu, folderMenu, pickedMenu, refreshMenu, spaceMenu, splitMenu, tabMenu, type MenuItem } from "./menus";
  import { comes, moves, reveal, sidebar as sidebarSlide, sidebarCurve, sidebarMs, tuck } from "./motion";
  import NewSpacePage from "./NewSpacePage.svelte";
  import NewSpacePlus from "./NewSpacePlus.svelte";
  import type { Pager } from "./pager.svelte";
  import { colours } from "./palette";
  import { quadOut } from "svelte/easing";
  import { fade } from "svelte/transition";
  import { marks } from "./PluginMark.svelte";
  import PermissionGlyph from "./PermissionGlyph.svelte";
  import Rename from "./Rename.svelte";
  import ScrollEdge from "./ScrollEdge.svelte";
  import PeekBadge from "./PeekBadge.svelte";
  import SplitTile from "./SplitTile.svelte";
  import SidePin from "./SidePin.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import Tidy from "./Tidy.svelte";
  import TabRow from "./TabRow.svelte";

  let { shell, menuOpen = false, making = false, create, more, moreOpen = false, appMenuHere, space, tab, width, pager, still, send, open, pick, settled, gone, glassy = false, away = false, told, captions, lowers }: {
    told: WindowTold; /** The window's buttons are at its top. */ captions: boolean; /** Its own row is under them. */ lowers: boolean;
    shell: ShellState; /** A menu is open: what it came from stays lit. */ menuOpen?: boolean; /** The + menu is. */ making?: boolean; create?: (middle: number, top: number) => void; /** Opens what a narrow header has no room for, under its •••. */ more?: (middle: number, bottom: number) => void; moreOpen?: boolean; /** Not at the end of a page's bar. */ appMenuHere: boolean; space: Space; tab?: Row; width: number; pager: Pager; /** The Library uncovers it: it is there at once. */ still: boolean; send: (c: Command) => void;
    open: (items: MenuItem[], x: number, y: number, up?: boolean) => void; /** The icon picker, on what has `data-icon`. */ pick: (icon: { id: string; at: string }) => void;
    /** It stopped moving; `docked` when it came from over the page. */
    settled: (docked: boolean) => void;
    /** Held out, it is a glass over the page [SidebarGlass]. */
    glassy?: boolean;
    /** Its window isn't in front. */
    away?: boolean;
    /** It is out of sight. */
    gone: () => void;
  } = $props();
  $effect.pre(() => { marks.all = shell.pluginIcons ?? {}; });
  // With tabs picked, the open one shows as the others do unless it is one of them.
  $effect.pre(() => { hand.picks = shell.picks?.ids ?? []; hand.canSplit = !!tab && (!!tab.easel || !!tab.url && tab.url !== "about:blank"); hand.cards = !!shell.cards; hand.most = shell.splitMost ?? 4; hand.panes = shell.panes && shell.panes.panes.length > 1 ? shell.panes.panes.map((p) => p.id) : []; hand.closeKeys = shell.tipKeys?.closeTab; });
  const blank = () => { if (shell.picks) send({ do: "picks", title: "clear" }); };
  const perform = (title: string) => send({ do: "perform", title });
  // SidebarHeaderLayout: under 212 pt, beside the circles, ••• has the toggle and Reload; without Back and Forward there the toggle stays, smaller.
  const narrow = $derived(!shell.caption && width < 212);

  let menuOf = $state<string>();
  function menuFor(s: Space, x: number, y: number) { menuOf = s.id; open(spaceMenu(s, shell), x, y); }
  $effect(() => { if (!menuOpen) menuOf = undefined; });
  // SpaceHeaderLook: with something pinned a chevron takes the icon's place under the pointer, and stays there folded without an icon.
  const pins = (s: Space) => !!s.folded || s.pinned.length > 0;
  const bareName = (s: Space) => !s.emoji && !s.symbol && !s.image;
  /** CollapsedPinnedDrop: the name takes a tab of Today while its pinned tabs are folded. */
  const takes = (s: Space) => !!s.folded && !drag.outside && !!drag.id && s.today.some((r) => r.id === drag.id);

  const peeked = (f: Row) => f.peek ?? f.children.find((p) => f.split && p.peek)?.peek;
  /** The open favorite, or the one with the open pane. */
  // A dragged-out window lights the favorite its open tab came from (#2589).
  const lit = (space: Space) => (space.lent ? space.lent.lit : space.selectedTab);
  const chosen = (f: Row, space: Space) => f.id === lit(space) || !!f.split && f.children.some((p) => p.id === lit(space));
  function menu(event: MouseEvent, row: Row, pinned: boolean) {
    event.preventDefault();
    // One that lives in another window is changed there.
    if (space.lent && space.favorites.some((f) => f.id === row.id)) return open([{ title: t("Copy Link"), run: { do: "act", id: row.id, title: "copyLink" } }], event.clientX, event.clientY);
    const picked = (shell.picks?.ids.length ?? 0) > 1 && shell.picks!.ids.includes(row.id);
    open(picked ? pickedMenu(row, pinned, space, shell) : row.folder ? folderMenu(row, pinned, space, shell) : row.split ? splitMenu(row, pinned, space, shell) : tabMenu(row, pinned, space, shell), event.clientX, event.clientY);
  }
  // SidebarUIState.downloadsHoverChanged: the list opens 0.125 s into a hover of the Library button, at once with a download on it, and
  // goes 0.07 s after the pointer leaves the button, the list and the way between them, or half a second in the bar beside the button. The rows stay drawn while they leave.
  let listed = $state<Download[]>([]);
  let library = $state<HTMLElement>();
  let list = $state<HTMLElement>();
  let room = $state(0);
  const under = $derived(shell.player ? restHeight(shell.player.cards.length, shell.player.island) : 0);
  let hover: ReturnType<typeof setTimeout> | undefined;
  const listOpen = $derived(!!shell.downloads.rows?.length);
  // Gone once they have fallen back, so that they fan out of the button again.
  $effect(() => {
    if (shell.downloads.rows?.length) { listed = shell.downloads.rows; return; }
    const gone = setTimeout(() => (listed = []), tray.closeMs + 3 * tray.apart + 80);
    return () => clearTimeout(gone);
  });
  /** Where the download on the button stands from its row's place at the bottom of the list. */
  let from = $state<{ row: string; x: number; y: number }>();
  $effect.pre(() => {
    if (!shell.downloads.rows?.length) return;
    from = undefined;
    const row = shell.bin?.row, column = list?.getBoundingClientRect(), button = library?.getBoundingClientRect();
    if (row && column && button) from = { row, x: button.x + button.width / 2 + bin.x - (column.x + 28), y: button.y + button.height / 2 + bin.y - (column.bottom + 6 - 24) };
  });
  $effect(() => () => clearTimeout(hover));
  function near(event: PointerEvent) {
    const over = (e?: HTMLElement) => { const r = e?.getBoundingClientRect(); return !!r && event.clientX >= r.x && event.clientX < r.right && event.clientY >= r.y && event.clientY < r.bottom; };
    const at = list?.querySelector("ul")?.getBoundingClientRect(), side = list?.getBoundingClientRect(), button = library?.getBoundingClientRect();
    const way = listOpen && !!at && !!side && !!button && event.clientX >= side.x && event.clientX < side.right && event.clientY >= at.y && event.clientY < button.y;
    const bar = over(library?.closest("footer") ?? undefined);
    if (docked && !bar) { docked = false; if (!wanted) again(); }
    docked = bar;
    hovers(over(library) || way);
  }
  let wanted = false, docked = false;
  function hovers(on: boolean) {
    if (on === wanted) return;
    wanted = on;
    again();
  }
  function again() {
    clearTimeout(hover);
    const on = wanted;
    hover = setTimeout(() => send({ do: "downloadsOpen", on }), on ? (shell.bin ? 0 : tray.openWait) : docked ? tray.dockWait : tray.closeWait);
  }
  // Out over the page, then docked: it grows into place while the page makes room [SidebarMotion].
  const floats = $derived(!!shell.floating && !shell.sidebar);
  let node = $state<HTMLElement>();
  let docking = $state(false), was = false;
  // Opaque while it slides: the page's blur stays where it is.
  let landed = $state(false);
  /** Behind the list a drag would move its row to, when that is another than its own [updateDropChrome]. */
  function band(space: Space) {
    const part = changes(space, drag.from, drag.combine ? space.todayList : drag.over?.list), line = lists[space.id]?.querySelector<HTMLElement>(".line");
    if (!part || !line || drag.over?.row === "name" || part === "pinned" && !space.pinned.length) return;
    const foot = line.offsetTop + line.offsetHeight;
    return part === "pinned" ? { part, top: 3, bottom: `calc(100% - ${foot}px)` } : { part, top: foot, bottom: "0" };
  }
  const clear = $derived(glassy && floats && landed && !docking);
  $effect.pre(() => {
    const now = floats;
    if (was && !now && shell.sidebar && node) {
      const m = shell.floating?.margin ?? 5, out = right ? "marginLeft" : "marginRight", over = { duration: moves() ? sidebarMs : 0, easing: `cubic-bezier(${sidebarCurve})` };
      docking = true;
      node.animate([{ [out]: `${-width}px`, transform: `translate(${right ? -m : m}px, ${m}px)` }, { [out]: "0px", transform: "none" }], over).onfinish = () => { docking = false; settled(true); };
    }
    was = now;
  });
  // What came last decides how it goes: Svelte asks once it is on its way out.
  /** Over a page whose bar has the address, the arrows and the button that shows the sidebar: its own row would be a hole. */
  const headless = $derived(floats && !!shell.caption && !!shell.addressInBar && !!shell.navigationInBar);
  /** Held out over a window with no tab there is no such bar: that button is in its foot. */
  const footed = $derived(headless && (!!shell.floating?.placed || !!shell.home));
  /** On the right [SidebarSide]: a mirror of the left, but for what is in it. */
  const right = $derived(!!shell.look?.right);
  /** The window's buttons are over its top there, and its own row beside them while it has the room. */
  const topped = $derived(right && !!shell.caption && !shell.fullScreen), led = $derived(!right && !!shell.sideButtons && !shell.fullScreen);
  /** The Create a Space page has the column [SidebarView.showSpaceCreation]. */
  const creating = $derived(!!shell.newSpace);
  const enter = (n: HTMLElement) => still ? { duration: 0 } : floats ? reveal(n, { spring: shell.floating?.placed ? undefined : shell.floating?.spring, right }) : sidebarSlide(n, right);
  const leave = (n: HTMLElement) => n.classList.contains("floating") ? tuck(n, n.classList.contains("right")) : sidebarSlide(n, n.classList.contains("right"));

  $effect(() => {
    void shell.reveals;
    const on = shell.ring;
    const row = node?.querySelector<HTMLElement>("section:not([inert]) .ringed") ?? (on ? null : node?.querySelector<HTMLElement>("section:not([inert]) nav .row.selected"));
    if (row) return comes(row);
  });
  const lists = $state<Record<string, HTMLElement>>({});
  const findRow = (id: string) => { const all = (rows: Row[]): Row[] => rows.flatMap((r) => [r, ...all(r.children)]); return all(shell.spaces.flatMap((s) => [...s.favorites, ...s.pinned, ...s.today])).find((r) => r.id === id); };
  /** [SpaceColumnView.dropSlot] what is dragged over the favorites opens a slot under the pointer, the tiles after it move along, and a favorite waits
      in it unseen. It closes as a row leaves, not as a favorite does. */
  let slot = $state.raw<{ of: string; at: number }>(), slides: Animation[] = [], stood = new Map<Element, DOMRect>();
  const others = (s: Space) => s.favorites.filter((f) => f.id !== drag.id);
  const placed = (s: Space, f: Row, i: number) => { if (slot?.of !== s.id) return i; const at = others(s).indexOf(f); return at < 0 ? slot.at : at >= slot.at ? at + 1 : at; };
  function overTiles(e: DragEvent, s: Space) {
    if (!drag.id || !canFavorite) return;
    const rest = others(s), box = (e.currentTarget as HTMLElement).getBoundingClientRect(), at = slotAt(e.clientX - box.x, e.clientY - box.y, box.width, rest.length + 1, gridFor(rest.length + 1), shell.look?.css?.tileHeight);
    if (slot?.of !== s.id || slot.at !== at) slot = { of: s.id, at };
    overPlace(e, s.favoritesList, rest[at] ? s.favorites.indexOf(rest[at]!) : s.favorites.length, "favorites");
  }
  $effect.pre(() => { if (!drag.id) slot = undefined; });
  const tilesIn = () => [...(node?.querySelectorAll("section:not([inert]) [data-tile]") ?? [])];
  $effect.pre(() => { void slot; stood = new Map(tilesIn().map((e) => [e, e.getBoundingClientRect()])); });
  $effect(() => {
    void slot;
    for (const s of slides) s.cancel();
    slides = [];
    if (!drag.id || !moves()) return;
    for (const e of tilesIn()) {
      const was = stood.get(e), is = e.getBoundingClientRect();
      if (was && (was.x !== is.x || was.y !== is.y)) slides.push(e.animate([{ translate: `${was.x - is.x}px ${was.y - is.y}px` }, {}], { duration: 150, easing: "ease-out" }));
    }
  });
  const gridFor = (n: number) => favoriteGrid(n, width - 16, shell.favoritesPerRow, shell.stretchesFavorites, shell.look?.narrow, shell.look?.css?.tileHeight);
  const gridOf = (s: Space) => gridFor(slot?.of === s.id ? others(s).length + 1 : s.favorites.length);
  const tiles = (s: Space) => { const g = gridOf(s); return `grid-template-columns: repeat(${g.tracks}, 1fr)${g.gap === 8 ? "" : `; gap: ${g.gap}px`}${g.height ? `; --tileHeight: ${g.height}px` : ""}`; };
  const spans = (s: Space, i: number) => { const g = gridOf(s); return g.span > 1 || g.wide > 1 ? `span ${i < g.short ? g.span : g.wide}` : undefined; };
  /** The open favorite in its site's colours, or one in a colour of its own. */
  function tile(f: Row, s: Space): string | undefined {
    const own = f.tile, dark = own ? isDark(own) : s.palette.dark, open = chosen(f, s), of = (f.split && f.children.find((p) => p.id === lit(s))) || f;
    return [own ? `--tile: ${own}; --shade: ${dark ? "rgb(255 255 255 / 0.12)" : "rgb(0 0 0 / 0.07)"}` : "",
      open ? tileStyle(tintOf(of.icon ? `data:image/png;base64,${of.icon}` : iconSource(of.url, of)), dark, shell.look?.logoOutline) : ""].filter(Boolean).join("; ") || undefined;
  }
  /** The favorites take a tab, and a split as one tile; one dragged over the space's name brings their closed card back [FavoritesEmptyCardDrop]. */
  const canFavorite = $derived.by(() => { const row = drag.id ? drag.tab ?? findRow(drag.id) : undefined; return !!row && !row.folder && !space.lent; });
  let overName = $state(false);
  /** [PinPlaceholderRowView] Nothing is pinned: a drag over the lists has a place of its own for it. */
  const pinHere = (s: Space) => (!!drag.listed || !!drag.settles) && !pins(s) && !shell.moveTo;
  /** [SidebarEdgePager] A row held at the sidebar's side brings the space next to it, and the next one after as long again. */
  let paging: { by: 1 | -1; timer: ReturnType<typeof setTimeout> } | undefined;
  function edges(e?: DragEvent) {
    const box = e && drag.id && !shell.library ? list?.getBoundingClientRect() : undefined, by = box && edge(e!.clientX, e!.clientY, box);
    if (by === paging?.by) return;
    clearTimeout(paging?.timer);
    paging = by && { by, timer: setTimeout(page, dragNumbers.edge.delay * 1000) };
  }
  function page() {
    const next = paging && shell.spaces[here + paging.by];
    if (!drag.id || !next) return;
    send({ do: "focusSpace", id: next.id });
    paging!.timer = setTimeout(page, dragNumbers.edge.delay * 1000);
  }
  $effect(() => { if (!drag.id) untrack(edges); });
  $effect(() => () => clearTimeout(paging?.timer));
  $effect(() => tells((c) => send(c)));
  $effect.pre(() => { if (!drag.id) overName = false; });
  /** [NewTabRowView] Ctrl alone over the New Tab row offers what is on the clipboard. The page may have the keys: the pointer says it too. */
  let overNewTab = false, offers = false;
  function pastes(e: PointerEvent | KeyboardEvent, over = overNewTab) {
    overNewTab = over;
    const on = over && e.ctrlKey && !e.shiftKey && !e.altKey && !e.metaKey;
    if (on !== offers) send({ do: "newTabPaste", on: (offers = on) });
  }
  // The spaces a swipe or a change of space goes over, each `by` from the open one.
  const here = $derived(shell.spaces.findIndex((s) => s.id === space.id));
  const strip = $derived(shell.spaces.map((s, i) => ({ s, by: i - here })).filter(({ by }) => by >= pager.from && by <= pager.to || !by));
  /** [SpaceSettleFavorites] favorites that every space on the way shows stay where they are. */
  const holds = $derived.by(() => {
    const lo = Math.floor(Math.min(0, pager.at)), hi = Math.ceil(Math.max(0, pager.at));
    return lo < hi && !!shell.spaces[here + lo] && !!shell.spaces[here + hi] && shell.spaces.slice(here + lo, here + hi + 1).every((s) => s.favoritesList === space.favoritesList);
  });
</script>

<svelte:window ondragovercapture={edges} ondragleavecapture={(e) => { if (!e.relatedTarget) edges(); }} onkeydown={(e) => pastes(e)} onkeyup={(e) => pastes(e)} />

{#snippet newTab()}<button class={["new", { active: shell.bar && !shell.bar.push.text && (!space.selectedTab || tab), ringed: shell.ring === "newTab" }]} onpointerenter={(e) => pastes(e, true)} onpointermove={(e) => pastes(e, true)} onpointerleave={(e) => pastes(e, false)}
  onclick={(e) => (shell.newTabPaste && e.ctrlKey ? send({ do: "newTabPaste" }) : perform("newTab"))}>{#if shell.newTabPaste}<PermissionGlyph name="doc.on.clipboard" /><span>{shell.newTabPaste.title}<small>{shell.newTabPaste.text}</small></span>{:else}<Icon name="plus" line={1.5} />{t("New Tab")}{/if}</button>{/snippet}

<aside data-pages class={{ floating: floats, docking, right, creating, held: creating && pager.tracking }} style:--pull={creating ? pager.out : undefined} style:width="{width}px" bind:this={node} in:enter|global out:leave|global onintrostart={() => (landed = false)} onintroend={() => { landed = true; settled(false); }} onoutrostart={() => (landed = false)} {@attach blursPage(() => clear, () => shell.floating?.corner ?? 12, send)} onoutroend={gone}
  style:--edge={space.palette.floatingDark ? (shell.floating?.edge ?? 0) : 0} style:--rest="{shell.floating?.margin ?? 5}px" style:--corner="{shell.floating?.corner ?? 12}px" onpointermove={near} onpointerleave={() => { const was = docked && !wanted; docked = false; if (was) again(); hovers(false); }}>
  {#if glassy && floats}<div class="ground glass" style:background={space.palette.glass!.blurred}></div>{/if}
  {#if floats || docking}<div class={["ground", { clear }]} style:background={(away && (space.palette.glass?.resting ?? space.palette.resting)) || space.palette.ground}>
    {#if space.palette.grain}<i style:background-image="url(./grain/{space.palette.grain.texture}.png)" style:opacity={space.palette.grain.opacity} style:mix-blend-mode={space.palette.grain.blend}></i>{/if}
  </div>{/if}
  {#if shell.newSpace}<NewSpacePage page={shell.newSpace} {space} profiles={shell.profiles ?? []} {width} pull={pager.out} held={pager.tracking} theming={!!shell.theme} {send} {open} {pick}
    top={headless ? (topped ? "calc(var(--captionHeight) + 4px)" : "8px") : lowers ? "calc(var(--captionHeight) + 44px)" : "44px"} />{/if}
  <header data-drag class={{ caption: shell.caption, headless, topped, led, lowered: lowers }}>
    {#if captions}<WindowButtons dark={space.palette.dark} side={right ? "right" : "left"} round={floats} {told} {send} />{/if}
    {#if !shell.caption}<Lights {send} />{/if}
    {#if !(narrow && !shell.navigationInBar) && !headless}<button class={["toggle presses", { small: narrow }]} data-control aria-label={t("Hide Sidebar")} title={t("Hide Sidebar") + (shell.tipKeys?.toggleSidebar ? ` (${shell.tipKeys.toggleSidebar})` : "")} onclick={() => perform("toggleSidebar")}><BarGlyph name="sidebar" /></button>{/if}
    <span class="fill"></span>
    {#if !shell.navigationInBar}<Navigation keys={shell.tipKeys} back={shell.back} forward={shell.forward} loading={shell.loading} more={narrow ? more : undefined} opened={moreOpen} {send} />
      {#if shell.refreshMenu && !narrow}<button class="refreshes" data-control aria-label={t("Refresh Options")} title={t("Refresh Options")} onclick={(e) => { const at = e.currentTarget.getBoundingClientRect(); open(refreshMenu(shell), e.detail ? e.clientX : at.x, e.detail ? e.clientY : at.bottom + 4); }}><Icon name="chevron" size={9} line={2.2} /></button>{/if}{/if}
  </header>
  {#if !shell.addressInBar}<Address {shell} {tab} {send} {open} />{/if}

  <div class={["column", { listing: listOpen }]} bind:this={list} bind:clientHeight={room}>
  <div class={["spaces", { under: listed.length > 0, shaded: listOpen, moving: pager.moving }]} style:--list="{listed.length * 56 - 16}px" style:margin-bottom={shell.player || shell.agents?.cards.length ? `${under + (shell.agents?.cards.length ?? 0) * 38}px` : undefined} role="presentation" ondrop={(e) => land(e, send)} ondragovercapture={(e) => arrives(e, findRow)} ondragover={(e) => overLists(e, (id) => shell.spaces.find((s) => s.id === id), !!shell.moveTo)} ondragleave={departs}>
    {#each strip as { s: space, by } (space.id)}
      <section class={{ glows: shell.look?.glow }} style:color-scheme={space.palette.dark ? "dark" : "light"} style={[colours(space), glow(shell.look, space.palette.dark)].filter(Boolean).join("; ")} style:translate={by - pager.at ? `${(by - pager.at) * width}px` : undefined} inert={!!by}>
        {#if shell.sidePins?.grid}{const grid = $derived(shell.sidePins.grid)}
          <div class="tools" data-pins style="grid-template-columns: repeat({grid.columns}, 1fr); gap: {grid.gap}px">{#each shell.sidePins.tiles as pin (pin.id)}<SidePin {pin} side={grid.icon} {send} {open} />{/each}</div>
        {/if}
        {#if !space.favorites.length && !space.locked && (space.favoritesCard || !shell.standalone && (overName || space.headerHidden && canFavorite))}
          <FavoritesCard dragging={canFavorite} dark={space.palette.dark} width={width - 16} over={drag.over?.row === "favorites"} close={() => send({ do: "act", id: space.id, title: "closeFavoritesCard" })} drag={(e) => { if (canFavorite) overPlace(e, space.favoritesList, 0, "favorites"); }} />
        {:else if space.favorites.length}
          <div class={["favorites", { gone: holds && by }]} style:translate={holds ? `${pager.at * width}px` : undefined} role="presentation" ondragover={(e) => overTiles(e, space)}
            ondragleave={(e) => { if (!(e.currentTarget as Element).contains(e.relatedTarget as Node | null) && !space.favorites.some((f) => f.id === drag.id)) { slot = undefined; nowhere(); } }}
            style={tiles(space)}>
            {#each space.favorites as f, i (f.id)}
              <button style={tile(f, space)} class={{ selected: chosen(f, space), painted: f.tile, faded: f.faded, waits: slot?.of === space.id && f.id === drag.id, ringed: (shell.ring ?? shell.switcherRing) === f.id }} {@attach tip(() => (f.previews && !chosen(f, space) ? { text: "", site: f.id } : { text: f.title, at: "pointer" }))} data-tile={f.id} aria-label={f.title} draggable={!space.lent} style:order={slot ? placed(space, f, i) : undefined} style:grid-column={spans(space, placed(space, f, i))}
                ondragstart={(e) => begin(e, f, space.favoritesList, i, findRow)} ondragend={(e) => ends(e, f, send)}
                oncontextmenu={(e) => menu(e, f, true)} onclick={(e) => clickFavorite(e, f, send, !!space.lent, chosen(f, space))}
                onauxclick={(e) => { if (e.button === 1 && !space.lent) send({ do: "act", id: f.id, title: "middleClick" }); }}>{#if f.split && f.children.length > 1}<SplitTile row={f} />{:else}<Favicon url={f.url} row={f} />{/if}{#if peeked(f)}<PeekBadge url={peeked(f)!} dark={space.palette.dark} />{/if}{#if f.badge}<i class="dot" transition:fade={{ duration: moves() ? 300 : 0, easing: quadOut }} style:--day={f.badge[0]} style:--night={f.badge[1]}></i>{/if}{#if f.countdown}<small>{f.countdown}</small>{:else if f.unread && !chosen(f, space)}<i class="unread"></i>{/if}{#if atWork.faces.has(f.id) || f.split && f.children.some((p) => atWork.faces.has(p.id))}<i class={["agent", atWork.mark]} role="img" aria-label={t("Agent working")}><AgentFace side={11} eyes={space.palette.dark ? "#000" : "#fff"} /></i>{/if}</button>
            {/each}
            {#if slot?.of === space.id && !space.favorites.some((f) => f.id === drag.id)}<span class="slot" style:order={slot.at} style:grid-column={spans(space, slot.at)}></span>{/if}
          </div>
        {/if}
        <!-- [FavoritesDropStrip] -->
        {#if space.favorites.length}<div class={["toFavorites", { aimed: drag.over?.row === "strip" }]} role="presentation" ondragover={(e) => { if (canFavorite && !space.favorites.some((f) => f.id === drag.id)) overPlace(e, space.favoritesList, space.favorites.length, "strip"); }}>{#if drag.over?.row === "strip"}<svg aria-hidden="true"><rect x="0.5" y="0.5" rx="9.5" /></svg>{t("Add to Favorites")}{/if}</div>{/if}
        {#if shell.moveTo}<h1 class="blank" oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(space, shell), e.clientX, e.clientY); }}>
          <span class="name">{space.title}</span><button class="moveTo" onclick={(e) => open(spaceMenu(space, shell), e.clientX, e.clientY)}>{t("Move to…")}</button>
        </h1>{:else if !space.headerHidden}<h1 class={{ pins: pins(space), folded: space.folded, bareName: bareName(space), lit: shell.renaming === space.id || menuOpen && menuOf === space.id, band: drag.over?.row === "name" && takes(space) }}
            ondragover={(e) => { if (canFavorite) overName = true; if (!takes(space)) return; overPlace(e, space.pinnedList, 9999, "name"); }} oncontextmenu={(e) => { e.preventDefault(); menuFor(space, e.clientX, e.clientY); }}>
          <span class="emoji" data-icon="sidebar {space.id}"><SpaceIcon icon={space} size={13} /></span>
          {#if pins(space)}<svg class="chevron" width="20" height="20" viewBox="-10 -10 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M-4.800-2.400 0 2.400 4.800-2.400" /></svg>{/if}
          {#if shell.renaming === space.id}<Rename id={space.id} title={space.title} {send} /><span class="done">{t("Done")}</span>{:else}
            <button class="name" onclick={() => clickHeader(space, send)}>{space.title}</button>
            <button class="more presses" aria-label={t("Space menu")} onclick={(e) => menuFor(space, e.clientX, e.clientY)}><Icon name="more" /></button>{/if}
        </h1>{/if}
        {#if space.locked}<div class="lock"><LockedSpace {space} {send} /></div>{:else}
        <Slides list={lists[space.id]} pinned={space.pinned} today={space.today} more={pinHere(space) ? "pin" : ""} />
        <nav bind:this={lists[space.id]} data-space={space.id} class={{ carrying: !!drag.id || !!drag.outside, bare: space.headerHidden && !space.favorites.length, headless: space.headerHidden && !!space.favorites.length, pins: space.pinned.length > 0, noToday: !space.today.length && !drag.id && !drag.outside }} aria-label={space.title}>
          {#each [band(space)] as b (b?.part)}{#if b}<i class="band" data-part={b.part} style:top="{b.top}px" style:bottom={b.bottom} transition:fade={{ duration: 200 }}></i>{/if}{/each}
          {#if hand.cards}<DropGap list={lists[space.id]} />{/if}
          <DropLine list={lists[space.id]} />
          {#each space.pinned as row, i (row.id)}<TabRow {row} selected={space.selectedTab} pinned list={space.pinnedList} index={i} renaming={shell.renaming} ring={shell.ring ?? shell.switcherRing} {send} {menu} find={findRow} />{/each}
          {#if pinHere(space)}<div class={["toPin", { aimed: drag.over?.list === space.pinnedList }]} role="presentation" ondragover={(e) => overPlace(e, space.pinnedList, 0, "pin")}><svg aria-hidden="true"><rect x="0.5" y="0.5" rx="9.5" /></svg><SpaceIcon icon={{ emoji: "", symbol: "pin" }} size={11} />{t("Drop to Pin")}</div>{/if}
          <div class="line">
            <Tidy tidy={space.today.length ? space.tidy : undefined} press={() => send({ do: "act", id: space.id, title: "tidy" })} />{#if space.today.length}<button class={{ after: space.tidy, kept: space.tidy === "running" }} aria-label={t("Clear Today")} {@attach tip(() => ({ text: t("Clear Today tabs"), keys: shell.tipKeys?.clearToday }))} onclick={() => send({ do: "act", id: space.id, title: "clearToday" })}>{t("Clear")}</button>{/if}
          </div>
          {#if !shell.newTabBelow}{@render newTab()}{/if}
          {#each space.today as row, i (row.id)}<TabRow {row} selected={space.selectedTab} pinned={false} list={space.todayList} index={i} renaming={shell.renaming} ring={shell.ring ?? shell.switcherRing} {send} {menu} find={findRow} />{/each}
          {#if shell.newTabBelow}{@render newTab()}{/if}
          <div class="rest" role="presentation" onpointerdown={blank} ondblclick={() => perform("newTab")} oncontextmenu={(e) => { e.preventDefault(); open(spaceMenu(space, shell, "list"), e.clientX, e.clientY); }}></div>
        </nav>
        <ScrollEdge list={lists[space.id]} dark={space.palette.dark} told={space} lines />
        {#if !by}<JumpButton list={lists[space.id]} title={(space.selectedTab && findRow(space.selectedTab)?.title) || ""} told={shell} />{/if}
        {/if}
      </section>
    {/each}
  </div>
  {#if shell.agents?.cards.length && !listOpen}<AgentCards cards={shell.agents.cards} bottom={under} {send} {open} />{/if}
  {#if shell.player?.island}<Island player={shell.player} {room} covered={listOpen} {send} />{:else if shell.player}<Player player={shell.player} {room} covered={listOpen} {send} />{/if}
  <Downloads rows={listed} shown={listOpen} {from} {send} {open} />
  {#if shell.downloads.renamed}{#key shell.downloads.renamed.n}<DownloadRenameCard card={shell.downloads.renamed} dark={space.palette.dark} {library} {send} />{/key}{/if}
  </div>

  {#if shell.updateCard}<UpdateCard card={shell.updateCard} palette={space.palette} {send} />{/if}
  {#if pager.shown}<NewSpacePlus {pager} dark={space.palette.dark} />{/if}

  <footer>
    {#if !creating}<LibraryButton keys={shell.tipKeys?.openLibrary} bind:node={library} dark={space.palette.dark} press={() => !shell.bin ? send({ do: "library", title: "open" }) : send({ do: "library", title: "show", url: "downloads" })}>{#if shell.bin}{#key shell.bin.n}<DownloadBin bin={shell.bin} progress={shell.downloads.progress} listed={listOpen && !!shell.bin.row} {away} />{/key}{/if}</LibraryButton>{/if}
    <Dock spaces={shell.standalone || shell.hidesDock ? [] : shell.spaces} {space} draft={shell.newSpace} swipe={pager.ground?.span === 1 ? pager.at : 0} narrow={shell.look?.narrow} find={findRow} keys={shell.tipKeys} profile={(s) => (shell.profiles?.length ? shell.profiles.find((p) => p.id === s.profile)?.name : undefined)} menu={(s, x, y) => open(spaceMenu(s, shell, "dock"), x, y, true)} {send} />
    {#if footed}<button class="side presses" aria-label={t("Show Sidebar")} title={t("Show Sidebar")} onclick={() => perform("toggleSidebar")}><Icon name="sidebar" /></button>{/if}
    {#if appMenuHere}<button class="side presses" aria-label={t("Cra menu")} title={t("Cra menu")} onclick={(e) => { const b = e.currentTarget.getBoundingClientRect(); open(appMenu(shell), b.x, b.y - 6, true); }}><Icon name="more" /></button>{/if}
    {#if shell.incognito}<span class="side"></span>{:else if !creating}<button class={["side presses add", { making }]} aria-label={t("Create")} aria-expanded={making} onclick={(e) => { const b = e.currentTarget.getBoundingClientRect(); create?.(b.x + b.width / 2, b.y); }}><svg width="14" height="14" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M1 7h12M7 1v12" /></svg></button>{/if}
  </footer>
</aside>

<style>
  aside { font-size: var(--titleSize); position: relative; display: flex; flex-direction: column; flex: none; min-width: 0; }
  /* [FloatingSidebarController] 7 % black round it, 5 px out with a 1.5 px Gaussian edge. */
  .floating { position: absolute; z-index: 2; left: var(--rest); top: var(--rest); bottom: var(--rest); border-radius: var(--corner); box-shadow: 0 0 3px 5px rgb(0 0 0 / 0.07); }
  .floating.right { left: auto; right: var(--rest); }
  .docking { z-index: 2; }
  .ground { position: absolute; inset: 0; z-index: -1; isolation: isolate; border-radius: inherit; overflow: hidden; }
  /* [FloatingSidebar] its cover holds 0.04 s, then goes in 0.08. */
  .ground.clear { opacity: 0; transition: opacity 0.08s 0.04s; }
  .ground.glass { backdrop-filter: blur(30px); }
  .ground i { position: absolute; inset: 0; background-size: 96px; }
  .floating::after { content: ""; position: absolute; inset: 0; border-radius: inherit; border: 1px solid rgb(255 255 255 / var(--edge)); pointer-events: none; }
  /* [FocusRingLayer] */
  aside :global(.ringed) { position: relative; }
  aside :global(.ringed)::after { content: ""; position: absolute; inset: 0; border: 2px solid var(--ink); border-radius: var(--tabFillCorner); pointer-events: none; }
  .favorites :global(.ringed)::after { border-radius: var(--tileCorner); }
  header { display: flex; align-items: center; flex: none; height: 44px; padding: 4px 6px 0 0; position: relative; }
  .fill { flex: 1; }
  header.headless { height: 8px; padding: 0; }
  /* Under Windows' buttons, or beside them. */
  header.topped { padding-right: var(--captionWidths); }
  /* On one line with them, at the top. */
  header.led { align-items: flex-start; height: 36px; padding: 0 6px 0 calc(var(--captionWidths) + 4px); }
  header.lowered { height: calc(var(--captionHeight) + 44px); padding: calc(var(--captionHeight) + 4px) 6px 0; }
  header.headless.topped { height: calc(var(--captionHeight) + 4px); padding: 0; }
  .right .toggle :global(svg) { scale: -1 1; }
  header .toggle, .refreshes { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; transition: background 0.15s; }
  header .toggle:not(:active), .refreshes { color: var(--topInk, var(--secondary)); }
  header .toggle.small { width: 28px; height: 28px; }
  header .refreshes { width: 14px; margin-left: -4px; border-radius: 5px; }
  .toggle { position: absolute; left: 77px; }
  /* Without the circles the row starts where they did. */
  .caption { padding: 4px 0 0 6px; }
  .caption .toggle { position: relative; left: 0; margin-right: 2px; }
  .caption .fill { order: 1; }
  .refreshes:hover { background: var(--hover); }
  /* Its column leaves to the left as the page comes from the right, on the space's spring [LibrarySwipe], and comes back in 0.12 s. */
  .column, aside > :global([data-address]) { transition: translate 0.12s ease-out, clip-path 0.12s ease-out, visibility 0s; }
  .creating .column, .creating > :global([data-address]) { --back: calc((1 - var(--pull)) * 100%); translate: calc(-1 * var(--back)) 0; clip-path: inset(0 0 0 var(--back)); transition-duration: 0.275s; pointer-events: none;
    transition-timing-function: linear(0, 0.157, 0.41, 0.622, 0.771, 0.865, 0.923, 0.957, 0.976, 0.987, 0.993, 0.996, 1); }
  .creating.held .column, .creating.held > :global([data-address]) { transition: none; }
  .column { position: relative; display: flex; flex-direction: column; flex: 1; min-height: 0; }
  .spaces { --shade: 0; transition: --shade 0.13s ease-in-out 0.11s; display: grid; flex: 1; min-height: 0; overflow: hidden; }
  /* The tabs go from 3 px above the first download, and come back over the 170 px above that. */
  .spaces.under { pointer-events: none; mask-image: linear-gradient(to top, rgb(0 0 0 / calc(1 - var(--shade))) calc(var(--list) + 1px), #000 calc(var(--list) + 171px)); }
  /* [PagerMask.fade] The tabs come back once the rows have gone, never through them. */
  .spaces.shaded { --shade: 1; transition: --shade 0.18s ease-in-out; }
  .spaces.moving { pointer-events: none; }
  .gone { visibility: hidden; }
  /* Its own colours: the space left keeps them while it slides away. */
  section { --lift: 0 1px 1.6px light-dark(rgb(0 0 0 / 0.16), transparent); position: relative; grid-area: 1 / 1; color: var(--ink); display: flex; flex-direction: column; min-width: 0; min-height: 0; padding: 0 var(--rowInset); }
  .tools { display: grid; margin-bottom: 8px; }
  .favorites { display: grid; gap: var(--tileGap); margin-bottom: 2px; }
  .toFavorites { position: relative; display: grid; place-items: center; flex: none; height: 6px; border-radius: 10px; overflow: hidden; font-size: 11px; font-weight: 500; white-space: nowrap; color: var(--secondary); transition: height 0.15s ease-out; }
  .toFavorites.aimed { height: 36px; background: var(--hover); }
  .agent { position: absolute; right: 4px; bottom: 4px; color: light-dark(#1c1c1f, #fff); }
  .favorites button:has(.agent.glow) { animation: agent 2.4s ease-in-out infinite alternate; }
  .favorites button:has(.agent.tint) { box-shadow: inset 0 0 0 1.5px #865fef; }
  @keyframes agent { from { box-shadow: 0 0 0 1px rgb(65 96 255 / 0.6), 0 0 6px rgb(134 95 239 / 0.6); } to { box-shadow: 0 0 0 1px rgb(65 96 255), 0 0 12px rgb(240 167 117); } }
  @media (prefers-reduced-motion: reduce) { .favorites button:has(.agent.glow) { animation: none; box-shadow: 0 0 0 1px rgb(65 96 255 / 0.8), 0 0 9px rgb(134 95 239 / 0.8); } }
  .favorites button { position: relative; --iconSide: var(--tileFavicon); display: grid; place-items: center; height: var(--tileHeight); border-radius: var(--tileCorner); background: var(--pill);
    transition: background 0.15s, scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  .favorites button:hover { background: var(--pillHover); }
  /* [FavoriteFill, FavoriteRim, FavoriteTileShadow] */
  .favorites button.selected { background: var(--openFill); box-shadow: 0 1px 4px rgb(0 0 0 / 0.1); }
  .favorites button.selected::before { content: ""; position: absolute; inset: 0; padding: 2px; border-radius: inherit; background: var(--rim); opacity: var(--rimAlpha); mask: linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0); pointer-events: none; }
  /* [FavoriteBadge] 5 px, its middle 10.5 from the corner. */
  .dot { position: absolute; right: 8px; bottom: 8px; width: 5px; height: 5px; border-radius: 50%; background: light-dark(var(--day), var(--night)); }
  /* [FavoriteTileView.unreadDot] */
  .unread { position: absolute; top: 5px; right: 5px; width: 6px; height: 6px; border-radius: 50%; background: var(--ink); opacity: 0.6; }
  .favorites small { position: absolute; top: 3px; right: 5px; font-size: 9px; font-weight: 600; line-height: 12px; }
  .favorites button.painted { background: var(--tile); }
  .favorites button.painted:hover, .favorites button.painted.selected { background: linear-gradient(var(--shade), var(--shade)) var(--tile); }
  /* [UnloadedTabFade.opacity] */
  .favorites button.faded > :global(*) { opacity: 0.5; }
  .favorites button.waits { opacity: 0; }
  .slot { height: var(--tileHeight); }
  .favorites button:active { scale: 0.99; }
  /* [SpaceHeaderView] 36 high, the icon's centre at 18.25, the name at 36, 13 pt semibold; its fill comes at once, with something pinned. */
  h1 { position: relative; display: flex; align-items: center; flex: none; height: 36px; margin: 0 0 -1px; padding: 0 6.5px 0 36px; border-radius: 12px; font-size: var(--spaceNameSize); font-weight: 600; color: var(--sectionTitle); }
  h1.bareName { padding-left: 8px; }
  h1.pins.bareName:is(:hover, .lit, .folded, .band) { padding-left: 36px; }
  h1.pins:is(:hover, .lit) { background: light-dark(var(--hover), rgb(255 255 255 / 0.1)); }
  .chevron { position: absolute; left: 8.25px; top: 8.5px; opacity: 0; color: var(--secondary); transition: rotate 0.12s ease-in-out; }
  .folded .chevron { left: 8.5px; top: 7.75px; rotate: -90deg; }
  h1:is(:hover, .lit, .band) .chevron, .folded.bareName .chevron { opacity: 1; }
  h1.pins:is(:hover, .lit, .band) .emoji { opacity: 0; }
  .done { flex: none; margin-left: 6px; font-size: 10px; color: var(--tertiary); }
  /* Folded, its name takes a tab: a band from edge to edge. */
  h1.band { background: none; }
  h1.band::before { content: ""; position: absolute; inset: 0 calc(-1 * var(--rowInset)); background: light-dark(rgb(255 255 255 / 0.32), rgb(255 255 255 / 0.1)); pointer-events: none; }
  h1.band .more { opacity: 0; }
  /* [BlankHeader] 5 pt higher and its tabs 1.5 pt closer; "Move to…" ends 15 pt in, while the pointer is over the sidebar. */
  h1.blank { padding: 0 15px 0 8px; margin: -5px 0 -2.5px; }
  .moveTo { position: relative; z-index: 0; display: none; font-size: 11px; font-weight: 500; color: var(--tertiary); }
  aside:hover .moveTo, .moveTo:focus-visible { display: block; }
  .moveTo:active::before { content: ""; position: absolute; z-index: -1; inset: 50% -12.5px auto -11px; height: 27.5px; translate: 0 -50%; border-radius: 8px; background: light-dark(var(--hover), rgb(255 255 255 / 0.1)); }
  .emoji { position: absolute; left: 18.25px; translate: -50% 0; font-size: 14px; }
  .blank .name { height: auto; }
  .name { flex: 1; min-width: 0; height: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  /* The whole row is its button, but for the •••. */
  h1:not(.blank) .name::before { content: ""; position: absolute; inset: 0; }
  .more { position: relative; top: 0.5px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 7px; opacity: 0; color: var(--secondary); }
  h1:is(:hover, .lit) .more, .more:focus-visible { opacity: 1; }
  /* [SpaceListView.layoutRows] 3 pt on top and 1 over the first pinned row. It reaches the sidebar's sides, for the open row's shadow. */
  .lock { position: relative; flex: 1; min-height: 0; }
  nav { position: relative; display: flex; flex-direction: column; flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; margin-inline: calc(-1 * var(--rowInset)); padding: 3px var(--rowInset) 0; }
  nav.pins, nav.noToday { padding-top: 4px; }
  /* [SidebarDragGap] the rows go apart in 0.125 s. */
  nav:global(.gaps) :global(:is([data-row], .line, .new, .toPin, .status)) { transition: translate 0.125s ease-out; }
  nav:global(.gaps) :global([data-box]) { transition: top 0.125s ease-out, bottom 0.125s ease-out; }
  @media (prefers-reduced-motion: reduce) { nav:global(.gaps) :global(:is([data-row], .line, .new, .toPin, .status, [data-box])) { transition: none; } }
  /* [SpaceColumnView.place] with no header, and with no favorites either. */
  nav.headless { margin-top: -1px; }
  nav.bare { margin-top: -4px; }
  /* It scrolls by [DragAutoscroller] then, not by Chromium's own as well. */
  nav.carrying { overflow-y: hidden; }
  nav > :global(*) { flex-shrink: 0; }
  /* [DividerRowView] 18 pt high and 18 in at both ends of the sidebar; Clear fades in while the pointer is over it, the line cut at once
     and whole again once the word has gone. With no tab under it, it takes no room. */
  .band { position: absolute; inset-inline: calc(var(--rowInset) - 2px); border-radius: 10px; background: var(--hover); pointer-events: none; }
  .line { display: flex; align-items: center; height: 18px; padding: 0 calc(18px - var(--rowInset)); }
  nav.pins .line { margin-top: calc(-1 * var(--rowSpacing)); }
  nav.noToday .line { height: 0; margin-top: 0; overflow: hidden; }
  /* [PinPlaceholderRowView] */
  .toPin { position: relative; display: flex; align-items: center; justify-content: center; gap: 6px; height: var(--rowHeight); margin-bottom: var(--rowSpacing); border-radius: 10px; font-size: 12px; font-weight: 500; color: var(--secondary); }
  .toPin > svg:first-child, .toFavorites svg { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; }
  .toPin rect, .toFavorites rect { width: calc(100% - 1px); height: calc(100% - 1px); fill: none; stroke: var(--tertiary); stroke-dasharray: 4 3; stroke-opacity: 0.3; }
  .toPin.aimed { background: var(--hover); }
  .toPin.aimed rect, .toFavorites rect { stroke-opacity: 0.6; }
  .line button { max-width: 0; margin-left: 0; font-size: 10px; font-weight: 700; line-height: 14px; white-space: nowrap; color: var(--clear); opacity: 0; visibility: hidden; transition: opacity 0.15s ease-out, visibility 0s 0.15s, max-width 0s 0.15s, margin 0s 0.15s; }
  aside:hover .line button { max-width: 200px; margin-left: 10px; opacity: 1; visibility: visible; transition: opacity 0.15s ease-out; }
  .line button.kept { max-width: 200px; opacity: 1; visibility: visible; }
  aside:hover .line button.after, .line button.kept { margin-left: 9px; }
  .line button:hover { color: var(--ink); }
  .line button:active { color: color-mix(in srgb, var(--ink) 82%, transparent); }
  .new { position: relative; display: flex; flex: none; align-items: center; gap: 10px; height: var(--rowHeight); padding: 0 var(--rowLeading); margin-bottom: var(--rowSpacing); color: var(--secondary); border: solid transparent; border-width: var(--rowFillInset) 0;
         border-radius: calc(var(--tabFillCorner) + var(--rowFillInset)) / calc(var(--tabFillCorner) + var(--rowFillInset)); background-clip: padding-box; }
  .new small { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 11px; line-height: 13px; font-weight: 400; color: var(--tertiary); }
  .new :global([data-name]) { margin: 0 1px; }
  .new span { flex: 1; min-width: 0; text-align: left; line-height: 16px; }
  .new { transition: scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  .new:active { scale: 0.992; }
  .new:hover { background-color: var(--hover); }
  .new.active { background-color: var(--selected); color: var(--ink); }
  .new.active::before { content: ""; position: absolute; inset: 0; border-radius: var(--tabFillCorner); box-shadow: var(--lift); pointer-events: none; }
  .rest { flex: 1 0 24px; }
  /* [SpaceDockView] 36 pt, 6 pt from the bottom. */
  footer { display: flex; align-items: center; flex: none; height: 36px; margin: 8px 8px 6px; }
  .side { position: relative; display: grid; place-items: center; flex: none; width: 32px; height: 32px; border-radius: 8px; color: var(--secondary); transition: background 0.25s; }
  .side.presses:active { color: light-dark(rgb(0 0 0 / 0.92), rgb(255 255 255 / 0.92)); }
  /* [SidebarPlusMark] an × while its menu is open: spring(response 0.2, damping 0.5). */
  .add svg { transition: rotate 0.35s linear(0, 0.205, 0.593, 0.927, 1.115, 1.163, 1.127, 1.063, 1.01, 0.98, 0.973, 0.98, 0.99, 1, 1.003, 1); }
  .add.making { background: var(--hover); }
  .add.making svg { rotate: 45deg; }
  @media (prefers-reduced-motion: reduce) { .add svg { transition: none; } }
</style>
