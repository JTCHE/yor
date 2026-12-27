<!-- The Library in the sidebar's place (LibraryView.swift, LibraryFilterPanel.swift; their measures). -->
<script lang="ts">
  import { t } from "./l10n";
  import { tip } from "./hangs";
  import DownloadBadge from "./DownloadBadge.svelte";
  import Favicon from "./Favicon.svelte";
  import BoostList from "./BoostList.svelte";
  import type { Command, LibraryAct, LibraryPage, LibraryRow, LibraryState, ShellState } from "./host";
  import EaselGrid from "./EaselGrid.svelte";
  import BarGlyph from "./BarGlyph.svelte";
  import Icon from "./Icon.svelte";
  import { column, rail } from "./library";
  import Media from "./Media.svelte";
  import { foldersMenu, icon } from "./media";
  import { takesFile } from "./fileDrag";
  import { downloadMenu, type MenuItem } from "./menus";
  import { moves } from "./motion";
  import RailIcon from "./RailIcon.svelte";
  import ScrollEdge from "./ScrollEdge.svelte";
  import SpaceCards from "./SpaceCards.svelte";

  let { library, shell, dark, lines, inside, width, x, right, capped, landed = true, send, open, show }: {
    library: LibraryState; shell: ShellState; dark: boolean; lines: string; inside: string; width: number; x: number; /** From the window's right edge. */ right?: boolean; /** Under Windows' buttons. */ capped?: boolean; /** No fingers have it any more. */ landed?: boolean; send: (c: Command) => void;
    open: (items: MenuItem[], x: number, y: number, up?: boolean) => void; show: (path: string, from: DOMRect) => void;
  } = $props();
  const act = (title: LibraryAct, more: { id?: string; url?: string; on?: boolean } = {}) => send({ do: "library", title, ...more });
  let height = $state(800);
  const col = $derived(column(library.pages.length, height));
  /** [LibraryRailButton.transitionLabel] As the names go or come back the icon eases to its new place; a live resize moves it at once. */
  function eased(node: HTMLElement) {
    let had: boolean | undefined;
    $effect(() => {
      const has = col.labels, by = (rail.tile.gap + rail.tile.line) / 2;
      if (had !== undefined && had !== has && moves()) node.animate([{ translate: `0 ${has ? by : -by}px` }, { translate: "0 0" }], { duration: has ? 140 : 100, easing: "ease-in-out", composite: "add" });
      had = has;
    });
  }
  /** [LibraryView.focusSearch] as it comes in, or once a swipe lands. The page may have the keys: they are asked for. */
  let search = $state<HTMLInputElement>(), list = $state<HTMLElement>();
  $effect(() => {
    if (!landed || !search) return;
    search.focus({ preventScroll: true });
    if (!document.hasFocus()) send({ do: "takeKeys" });
  });
  /** Files the system has no icon for. */
  const bare = $state<Record<string, boolean>>({});

  function railMenu(event: MouseEvent, page: LibraryPage) {
    event.preventDefault();
    const items: MenuItem[] = page === "media" ? (library.media ? foldersMenu(library.media) : []) : page === "downloads" ? [{ title: t("Open Downloads Folder"), run: { do: "library", title: "openFolder" } }]
      : page === "archive" ? [{ title: t("Clear Archive"), off: !library.canClear, run: { do: "perform", title: "clearArchive" } }] : [];
    if (items.length) open(items, event.clientX, event.clientY);
  }
  function rowMenu(event: MouseEvent, row: LibraryRow) {
    event.preventDefault();
    open(row.download ? downloadMenu(row.download) : [
      { title: t("Restore"), run: { do: "library", title: "restore", id: row.id } }, { title: t("Copy Link"), run: { do: "library", title: "copyLink", id: row.id } }, "line",
      { title: t("Remove from Archive"), run: { do: "library", title: "remove", id: row.id } },
    ], event.clientX, event.clientY);
  }
  /** A click on a row: an archived tab's page is previewed, a downloaded picture grows out of it, another file opens. */
  function pick(event: MouseEvent, row: LibraryRow) {
    const path = row.download?.path;
    if (!row.download) act("preview", { id: row.id });
    else if (path && library.pictures?.some((f) => f.path === path)) show(path, (event.currentTarget as HTMLElement).querySelector(".art")!.getBoundingClientRect());
    else if (path) send({ do: "downloadAct", title: "open", url: row.id });
  }
  /** The last days asked past, so that a scroll asks once. */
  let asked: unknown;
  const rows = $derived(library.page === "media" ? library.media : library.days);
  function scrolled(event: Event) {
    const list = event.currentTarget as HTMLElement;
    if (!library.more || asked === rows || list.scrollTop + list.clientHeight < list.scrollHeight - 600) return;
    asked = rows;
    act("more");
  }
</script>

<aside data-pages class={{ dark, capped }} aria-label={t("Library")} style:width="{width}px" style:left={right ? undefined : `${x}px`} style:right={right ? `${x}px` : undefined} bind:clientHeight={height}>
  <div class="rail" data-drag role="tablist" aria-label={t("Library pages")}>
    {#each library.pages as page, i (page.id)}
      <button class="tile" role="tab" data-control aria-label={page.title} aria-selected={library.page === page.id} {@attach tip(() => ({ text: col.labels ? "" : page.title }))} style:top="{col.top + i * col.slot}px" style:height="{col.tile}px"
        onclick={() => act("show", { url: page.id })} oncontextmenu={(e) => railMenu(e, page.id)}>
        <span class="icon" style:top="{col.icon}px" {@attach eased}><RailIcon name={page.id} selected={library.page === page.id} {lines} {inside} /></span>
        <b class={{ gone: !col.labels }} style:top="{col.label - 0.5}px">{page.title}</b>
      </button>
    {/each}
    <button class="back" data-control aria-label={t("Exit the Library")} {@attach tip(() => ({ text: t("Exit the Library"), keys: t("Esc") }))} onclick={() => act("leave")}><BarGlyph name="back" size={16} /></button>
    <button class="back gift" data-control aria-label={t("Share Cra with a friend")} {@attach tip(() => ({ text: t("Share Cra with a friend") }))} onclick={() => send({ do: "shareCra", title: "open" })}><Icon name="gift" line={1.5} /></button>
  </div>
  <div class="page">
    {#if library.page === "spaces"}<SpaceCards {shell} {send} {open} />
    {:else}
      {#if library.filter}
        <div class="panel" data-control>
          <h2>{library.filter.title}<button onclick={() => act("filter", { on: false })}>{t("Done")}</button></h2>
          {#each library.filter.questions as question (question.title)}
            <h3>{question.title}</h3>
            <div class="chips">{#each question.chips as chip (chip.id)}<button class={{ on: chip.on }} aria-pressed={chip.on} onclick={() => act("chip", { url: chip.id })}>{chip.label}</button>{/each}</div>
          {/each}
        </div>
      {:else}
        <div class="head" data-control>
          {#key library.page}<label class="search"><Icon name="search" size={19} line={1.6} /><input bind:this={search} placeholder={library.prompt} aria-label={library.prompt} value={library.query} spellcheck="false"
            oninput={(e) => act("search", { url: e.currentTarget.value })} /></label>{/key}
          {#if library.hasFilter}<button class={["filter", { on: library.filterActive }]} onclick={() => act("filter", { on: true })}><Icon name="filter" size={14} line={1.4} />{t("Filter")}</button>{/if}
        </div>
      {/if}
      {#if library.page === "media" && library.media}{#key library.page}<Media {library} media={library.media} {dark} {send} {open} {show} {scrolled} />{/key}
      {:else}
      {#if library.page === "easels" && library.easels}<EaselGrid easels={library.easels} {dark} {send} {open} />
      {:else if library.page === "boosts"}<BoostList boosts={library.boosts ?? []} {dark} {send} {open} />
      {:else}<div class="list" bind:this={list} onscroll={scrolled}>
        {#each library.days as day (day.day)}
          <h4>{day.day}</h4>
          {#each day.rows as row (row.id)}
            {const file = $derived(row.download)}
            <div class="row" role="presentation" title={row.tip ?? row.url} oncontextmenu={(e) => rowMenu(e, row)}>
              <button class="open" aria-label={row.title} draggable={!!file?.path} ondragstart={(e) => takesFile(e, e.currentTarget.querySelector(".art"), 6, send, file?.path ? { do: "downloadAct", title: "drag", url: row.id } : undefined)} onclick={(e) => pick(e, row)}>
                <span data-media={file?.path} class={["art", { none: file && file.picture !== "badge" && (!file.path || bare[file.path]) }]}>
                  {#if !file}<Favicon url={row.url} />
                  {:else if file.picture === "badge"}<DownloadBadge progress={file.progress ?? 0} />
                  {:else if file.path && !bare[file.path]}<img src={icon(file)} alt="" draggable="false" onerror={() => (bare[file.path!] = true)} />{/if}
                </span>
                <span class="title">{row.title}</span><span class="detail">{row.detail}</span>
              </button>
              {#if file}<button class="act" aria-label={t("More")} onclick={(e) => rowMenu(e, row)}><Icon name="more" /></button>
              {:else}
                <button class="act bin" aria-label={t("Delete")} onclick={() => act("remove", { id: row.id })}><Icon name="trash" /></button>
                <button class="act" aria-label={t("Restore")} onclick={() => act("restore", { id: row.id })}><Icon name="undo" /></button>
              {/if}
            </div>
          {/each}
        {/each}
      </div><ScrollEdge {list} {dark} told={library.days} />{/if}
      {#if library.empty}{#key library.page}
        <div class="empty"><Icon name={library.page === "archive" ? "archive" : library.page === "easels" ? "scribble" : library.page === "boosts" ? "brush" : "downCircle"} size={56} line={2.6} /><strong>{library.empty.title}</strong>{#if library.empty.detail}<p>{library.empty.detail}</p>{/if}</div>
      {/key}{/if}
      {/if}
    {/if}
  </div>
</aside>

<style>
  aside { --i: 0 0 0; --active: 0.68; --over: #fff; position: absolute; top: 0; bottom: 0; z-index: 1; display: flex; }
  /* Windows' buttons are over its top. */
  .capped .page { padding-top: var(--captionHeight); }
  .dark { --i: 255 255 255; --active: 0.85; --over: #000; }
  .rail { position: relative; flex: none; width: 113px; border-right: 1px solid rgb(var(--i) / 0.09); background: linear-gradient(to right, rgb(var(--i) / 0.02), rgb(var(--i) / 0.045)); }
  .tile { position: absolute; left: 7.5px; width: 97px; }
  /* [LibraryRailTile.look] shares of an ink at 85 %; the wash alone draws in while pressed. */
  .tile::before { content: ""; position: absolute; inset: 0; border-radius: 12px; transition: inset 0.18s cubic-bezier(0.3, 1.3, 0.6, 1); }
  .tile:active::before { inset: 2px; }
  .tile:hover::before { background: rgb(var(--i) / 0.0425); }
  .tile[aria-selected="true"]::before { background: rgb(var(--i) / 0.085); }
  .icon { position: absolute; left: 30.5px; }
  .tile b { position: absolute; left: 0; right: 0; font-size: 11px; line-height: 14px; font-weight: 700; text-align: center; color: rgb(var(--i) / 0.595); transition: opacity 0.14s ease-in-out; }
  .tile b.gone { opacity: 0; transition-duration: 0.1s; }
  .tile[aria-selected="true"] b { color: rgb(var(--i) / 0.85); }
  .back { position: absolute; left: 8px; bottom: 8px; display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; color: var(--secondary); transition: background 0.15s; }
  .gift { left: auto; right: 8px; }
  .back:hover { background: var(--hover); }
  .page { position: relative; display: flex; flex-direction: column; flex: 1; min-width: 0; }
  .head { display: flex; gap: 3px; flex: none; height: 36px; margin: 10px 8px 0 7px; }
  .search { display: flex; align-items: center; gap: 12px; flex: 1; min-width: 0; padding: 0 12px 0 13px; border-radius: 12px; background: rgb(var(--i) / 0.08); color: rgb(var(--i) / 0.5); }
  .search :global(svg) { flex: none; }
  .search input { flex: 1; min-width: 0; padding: 0; border: 0; outline: 0; background: none; color: var(--ink); font: 500 14px/1.2 var(--font); user-select: text; }
  .search input::placeholder { color: rgb(var(--i) / 0.5); opacity: 1; }
  .filter { display: flex; align-items: center; gap: 4px; flex: none; width: 73px; padding-left: 9px; border-radius: 12px; font-size: 14px; font-weight: 500; background: rgb(var(--i) / 0.08); color: rgb(var(--i) / 0.7); }
  .filter.on { background: rgb(var(--i) / var(--active)); color: var(--over); }
  .panel { flex: none; padding: 10px 8px 8px 12px; }
  h2 { display: flex; align-items: center; justify-content: space-between; height: 36px; margin: 0; font-size: 15px; font-weight: 600; color: rgb(var(--i) / 0.78); }
  h2 button { width: 59px; height: 36px; border-radius: 12px; font-size: 14px; font-weight: 500; text-align: center; background: rgb(var(--i) / 0.06); }
  h3 { margin: 16px 0 7px; font-size: 12.5px; font-weight: 600; color: rgb(var(--i) / 0.55); }
  .chips { display: flex; flex-wrap: wrap; gap: 6px; }
  .chips button { height: 33px; padding: 0 12px; border-radius: 10px; font-size: 14px; background: rgb(var(--i) / 0.05); color: rgb(var(--i) / 0.7); }
  .chips .on { font-weight: 600; background: rgb(var(--i) / var(--active)); color: var(--over); }
  .list { flex: 1; min-height: 0; margin-top: 10px; padding-bottom: 12px; overflow-y: auto; scrollbar-width: none; }
  h4 { height: 27px; margin: 0; padding: 8px 11px 0; font-size: 12px; line-height: 15px; font-weight: 600; color: rgb(var(--i) / 0.6); }
  .row { position: relative; height: 56px; margin: 0 9px 0 7px; border-radius: 12px; }
  .row:hover { background: var(--hover); }
  .open { display: grid; grid-template: 17px 15px / 1fr; align-content: center; gap: 2px; width: 100%; height: 100%; padding: 0 18px 0 44px; }
  .row:hover .open { padding-right: 82px; }
  .row:not(:has(.bin)):hover .open { padding-right: 52px; }
  .art { position: absolute; left: 10px; top: 16px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; color: var(--ink); }
  .art.none { background: rgb(var(--i) / 0.04); }
  .art img { width: 24px; height: 24px; object-fit: cover; border-radius: 6px; }
  .title, .detail { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .title { font-size: 14px; line-height: 17px; color: rgb(var(--i) / 0.82); }
  .detail { font-size: 12px; line-height: 15px; color: rgb(var(--i) / 0.55); }
  .act { position: absolute; right: 12px; top: 12px; display: none; place-items: center; width: 32px; height: 32px; border-radius: 8px; color: rgb(var(--i) / 0.6); transition: background 0.15s; }
  .bin { right: 46px; }
  .row:hover .act, .act:focus-visible { display: grid; }
  .act:hover { background: rgb(var(--i) / 0.13); color: rgb(var(--i) / 0.92); }
  /* Its glyph starts 39 px over the Library's middle. */
  .empty { position: absolute; left: 16px; right: 16px; top: calc(50% - 39px); display: flex; flex-direction: column; align-items: center; pointer-events: none; color: rgb(var(--i) / 0.25);
    animation: rise 0.36s linear(0, 0.109 8%, 0.339 16%, 0.587 24%, 0.796 32%, 0.943 40%, 1.044 50%, 1.076 60%, 1.068 70%, 1.046 80%, 1.023 90%, 1.007), show 0.14s cubic-bezier(0.33, 0, 0.3, 1); }
  .empty strong { margin-top: 12px; font-size: 17px; line-height: 21px; font-weight: 600; color: rgb(var(--i) / 0.9); }
  .empty p { max-width: 248px; margin: 7px 0 0; font-size: 14px; line-height: 17px; text-align: center; color: rgb(var(--i) / 0.7); }
  @keyframes rise { from { transform: translateY(18px); } }
  @keyframes show { from { opacity: 0; } }
  @media (prefers-reduced-motion: reduce) { .empty { animation: none; } }
</style>
