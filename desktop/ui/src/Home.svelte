<!-- The home page (HomePageView, RiseHomeView) in a card with no page: its places and colours come from the shell (CraCore's DesktopHome). -->
<script lang="ts" module>
  /** How many times it had played in when it last did here. */
  let played = 0;
</script>
<script lang="ts">
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import BarField from "./BarField.svelte";
  import { leading } from "./CommandBar.svelte";
  import RowGlyph from "./RowGlyph.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import { toneIn, type Tone } from "./tone";
  import Favicon from "./Favicon.svelte";
  import { cornerMenu, home, homeMenu, landed, pictureOf, siteMenu, springs, tabsOrFile } from "./home";
  import { order, pieces } from "./mark";
  import HomeLight from "./HomeLight.svelte";
  import HomeBackground from "./HomeBackground.svelte";
  import type { Bar, BarRow, Command, HomeSite, HomeState } from "./host";
  import Icon from "./Icon.svelte";
  import { icons, iconSource } from "./icons.svelte";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { page, bar, covered = false, send, open }: {
    page: HomeState; /** Its own search, while that is open. */ bar?: Bar; /** Something of the interface's is over it. */ covered?: boolean;
    send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number, up?: boolean, end?: boolean) => void;
  } = $props();
  let height = $state(0), width = $state(0);
  /** The search slides as the sidebar comes out beside it, not as the window is resized. */
  let slides = $state(false);
  $effect(() => { void width; slides = false; const soon = setTimeout(() => (slides = true), 200); return () => clearTimeout(soon); });
  let box = $state<HTMLElement>();
  let list = $state<HTMLElement>();

  const rows = $derived(bar?.rows.length ? bar.places * 40 - 4 : 0);
  const tall = $derived(117 + (rows ? rows + 12 : 0));
  const [x, resting, wide] = $derived(page.bar as [number, number, number]);
  /** A short card: the search keeps its whole height on screen. */
  const y = $derived(height && resting + tall > height - 8 ? Math.max(8, height - 8 - tall) : resting);
  const under = $derived(Math.max(resting + 117 + 34 - 26, ...page.sites.filter((s) => s.at).map((s) => s.at![1]! + s.at![3]!)) + 26);
  const foot = $derived(height - (page.ask ? 66 : page.tip ? 58 : 60));

  // What comes in as the page does: at once under Reduce Motion, or on a page seen before.
  // svelte-ignore state_referenced_locally
  let turn = $state(played === page.plays ? 0 : 1);
  // svelte-ignore state_referenced_locally
  played = page.plays;
  $effect(() => { if (played !== (played = page.plays)) turn++; });
  const plays = $derived(turn > 0 && moves());
  const after = $derived(300 + page.sites.length * 35 + 50);

  $effect(() => { list?.children[bar?.selected ?? 0]?.scrollIntoView?.({ block: "nearest" }); });

  /** CommandBarGlyph: what Return runs, before the text. */
  const lead = $derived(bar && (bar.query.trim() || bar.preview !== undefined || bar.scope) ? leading(bar) : { url: undefined, symbol: "magnifyingglass" });
  const accessory = (r: BarRow) => (r.kind === "tab" ? r.trailing : r.detail);

  /** Typed at once after the first key, which the search opens with. */
  let early = "";
  $effect(() => { if (bar) early = ""; });
  function key(event: KeyboardEvent) {
    if (bar || covered || event.defaultPrevented || event.isComposing || event.ctrlKey || event.altKey || event.metaKey) return;
    if ((event.target as HTMLElement).closest?.("input, textarea, button, [role=dialog], [role=menu]")) return;
    if (event.key === "Enter") send(home("search"));
    else if ([...event.key].length === 1 && event.key.trim()) send(home("type", { name: (early += event.key) }));
    else return;
    event.preventDefault();
  }
  /** A click elsewhere takes the keys from the search, which closes. */
  function pressed(event: PointerEvent) {
    if (bar && !covered && !box?.contains(event.target as Node)) send({ do: "barClose" });
  }
  async function choosePicture() {
    const field = Object.assign(document.createElement("input"), { type: "file", accept: "image/*", onchange: async () => {
      const path = field.files?.[0] && (await pictureOf(field.files[0]));
      if (path) send(home("picture", { path }));
    } });
    field.click();
  }
  const menu = (event: MouseEvent) => { event.preventDefault(); if (!page.alone) open(homeMenu(page.menu, choosePicture), event.clientX, event.clientY); };
  function hang(event: MouseEvent, items: MenuItem[], corner = false) {
    const r = (event.currentTarget as HTMLElement).getBoundingClientRect();
    if (corner) open(items, r.right, r.top - 6, true, true); else open(items, r.left, r.bottom + 4);
  }

  // A card dragged along the row [dragTile]: the others open the place it would land in.
  let drag = $state.raw<{ host: string; dx: number; dy: number; order: string[]; down: boolean }>();
  $effect(() => { void page.sites; untrack(() => { if (drag && !drag.down) drag = undefined; }); });
  const cards = $derived(page.sites.filter((s) => s.at));
  const held = (s: HomeSite) => (drag?.host === s.host ? drag : undefined);
  const slot = (s: HomeSite) => (drag ? cards[drag.order.indexOf(s.host)]?.at : undefined) ?? s.at!;
  let dragged = false;
  function grab(event: PointerEvent, site: HomeSite) {
    dragged = false;
    if (event.button !== 0 || (event.target as Element).closest(".remove")) return;
    const node = event.currentTarget as HTMLElement, from = { x: event.clientX, y: event.clientY };
    node.onpointermove = (e) => {
      const dx = e.clientX - from.x, dy = e.clientY - from.y;
      if (!drag && Math.hypot(dx, dy) <= 4) return;
      if (!drag) node.setPointerCapture(event.pointerId);
      dragged = true;
      drag = { host: site.host, dx, dy, order: landed(site.host, site.at![0]! + 42 + dx, cards), down: true };
    };
    node.onpointerup = node.onpointercancel = () => {
      node.onpointermove = node.onpointerup = node.onpointercancel = null;
      if (!drag) return;
      const order = drag.order;
      drag = { ...drag, dx: 0, dy: 0, down: false };
      if (order.join() !== cards.map((s) => s.host).join()) send(home("reorder", { url: [...order, ...page.sites.filter((s) => !s.at).map((s) => s.host)].join() })); else drag = undefined;
    };
  }
  const looks = $state<Record<string, Tone>>({});
  let missing = $state<Record<string, number>>({});
  const vars = Object.entries(springs).map(([name, value]) => `--${name}: ${value}`).join("; ");
</script>

<svelte:window onkeydown={key} onpointerdowncapture={pressed} />
<div class={["home", { light: page.look.light, plays, slides }]} style="{vars}; --after: {after}ms" style:--power={page.look.power} style:--accent={page.look.accent} style:--l="{page.beside?.[0] ?? 0}px" style:--r="{page.beside?.[1] ?? 0}px" role="presentation" bind:clientHeight={height} bind:clientWidth={width} oncontextmenu={menu}>
  {#if page.background}<HomeBackground background={page.background} veil={page.look.veil} {send} />{/if}
  {#if plays && !page.alone}{#key turn}<HomeLight colours={page.look.lights ?? []} dark={!page.look.light} bar={page.bar} />{/key}{/if}
  {#if y >= 74 && !page.alone}
    {#key turn}
      <button class="mark" tabindex="-1" aria-label="Yor" style:left="{x + wide / 2 - 42}px" style:top="{y - 98}px" onclick={() => turn++}>
        <svg width="96" height="96" viewBox="0 0 64 64" aria-hidden="true">
          <!-- The arms come in from their sides, then the foot from under them. Its tones are the space's, the foot the deepest (HomeMark.tones). -->
          {#each order as i (i)}<path d={pieces[i]} fill={page.look.mark[[0, 1, 3][i]!]} style:--from={["0 14px", "-14px -8px", "14px -8px"][i]} style:animation-delay="{[230, 50, 90][i]}ms" />{/each}
        </svg>
      </button>
    {/key}
  {/if}
  {#key turn}
    {#if page.greeting && y - 98 - 16 - (page.space ? 18 : 0) - 31 >= 8}
      <div class="greeting in" style:bottom="{height - (y - 98 - 16)}px" style:--n="0"><strong>{page.greeting}</strong>{#if page.space}<span>{page.space}</span>{/if}</div>
    {/if}
    {#each page.sites as site, i (site.host)}{#if site.at}
      <div class={["site", { back: rows, held: held(site)?.down }]} role="presentation" style:left="{(held(site)?.down ? site.at[0]! : slot(site)[0]!) + (held(site)?.dx ?? 0)}px" style:top="{site.at[1]! + (held(site)?.dy ?? 0)}px" style:animation-delay="{300 + i * 35}ms"
        onpointerdown={(e) => grab(e, site)} oncontextmenu={(e) => { e.preventDefault(); e.stopPropagation(); open(siteMenu(site, page), e.clientX, e.clientY); }}>
        <button class="card" title={site.host} aria-label={site.title} onclick={(e) => { if (!dragged) send(home("site", { url: site.host, on: e.ctrlKey })); }} onauxclick={(e) => { if (e.button === 1) send(home("site", { url: site.host, on: true })); }}>
          <span class="square">
            {#if window.craEngine && missing[site.host] !== (icons.turns[site.host] ?? 0)}<img src={iconSource(site.url, undefined, 64)} alt="" width="28" height="28" draggable="false" class={looks[site.host]} onload={(e) => (looks[site.host] = toneIn(e.currentTarget as HTMLImageElement))} onerror={() => (missing[site.host] = icons.turns[site.host] ?? 0)} />
            {:else}<b>{[...site.title][0]?.toUpperCase() ?? "•"}</b>{/if}
          </span>
          <span class="name">{site.title}</span>
        </button>
        <button class="remove" title={t("Hide")} aria-label={t("Hide %@", site.title)} onclick={() => send(home("removeSite", { url: site.host }))}><Icon name="close" size={9} line={1.6} /></button>
      </div>
    {/if}{/each}
    {#if page.whatsNew && under + 24 <= foot}
      <div class={["note in", { back: rows }]} style:top="{under}px" style:--n="1">
        <svg width="14" height="14" viewBox="0 0 14 14" fill="currentColor" aria-hidden="true"><path d="M5.5 2.5 6.6 6 10 7.2 6.6 8.4 5.5 12 4.4 8.4 1 7.2 4.4 6ZM11 .8l.6 1.7 1.7.6-1.7.6L11 5.4l-.6-1.7-1.7-.6 1.7-.6ZM11 9l.5 1.3 1.3.5-1.3.5L11 12.6l-.5-1.3-1.3-.5 1.3-.5Z" /></svg>
        <span>{page.whatsNew.text}</span><button class="link" onclick={() => send(home("whatsNew"))}>{page.whatsNew.link}</button>
        <button class="shut" aria-label={t("Close")} onclick={() => send(home("dismissWhatsNew"))}><Icon name="close" size={10} line={1.4} /></button>
      </div>
    {/if}
    {#if page.ask}
      <div class="ask in" style:--n="2"><svg width="16" height="16" viewBox="4 1 56 61" fill="currentColor" aria-hidden="true">{#each pieces as d (d)}<path {d} />{/each}</svg>
        <span>{page.ask.text}</span><button class="pill quiet" onclick={() => send(home(page.ask!.otherPress))}>{page.ask.other}</button><button class="pill" onclick={() => send(home(page.ask!.press))}>{page.ask.button}</button>
        <button class="shut" aria-label={t("Close")} onclick={() => send(home(page.ask!.close))}><Icon name="close" size={11} line={1.4} /></button></div>
    {:else if page.tip}
      <div class="tip in" style:--n="2">{#each page.tip.keys as k, i (i)}<kbd>{k}</kbd>{/each}<span>{page.tip.text}</span></div>
    {/if}
    {#if !page.alone}<button class="corner in" style:--n="3" title={t("Customize New Tab")} aria-label={t("Customize New Tab")} onclick={(e) => hang(e, cornerMenu(page, choosePicture), true)}>
      <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" aria-hidden="true"><path d="M3.5 2v5M3.5 11v3M8 2v2M8 8v6M12.5 2v6M12.5 12v2" /><circle cx="3.5" cy="9" r="1.7" /><circle cx="8" cy="6" r="1.7" /><circle cx="12.5" cy="10" r="1.7" /></svg>
    </button>{/if}
  {/key}

  <div class="bar" role="search" aria-label={t("Search or enter address")} bind:this={box} style:left="{x}px" style:top="{y}px" style:width="{wide}px" style:height="{tall}px"
    style:--fieldSelection={bar?.fieldSelection} style:--selection={bar?.scope ? bar.selection : undefined}>
    <div class="field" role="presentation" onclick={() => { if (!bar) send(home("search")); }}>
      <span class="lead">{#if lead.url}<Favicon url={lead.url} />{:else if (lead.symbol ?? "globe") === "magnifyingglass"}<Icon name="search" size={16.5} line={1.4} />{:else}<RowGlyph symbol={lead.symbol} size={14} />{/if}</span>
      {#if bar}
        {#if bar.scope}<span class="scope">{bar.scope}</span>{/if}
        <BarField {bar} placeholder={bar.scope ? bar.placeholder : t("Search or enter address")} {send} />
        {#if bar.hint}<span class="hint">{bar.hint}<kbd>{bar.hintTab}</kbd>{#if bar.hintSpace}{t("or")}<kbd>{bar.hintSpace}</kbd>{/if}</span>{/if}
      {:else}<span class="rest">{t("Search or enter address")}</span>{/if}
    </div>
    {#if bar && rows}
      <div class="rows" id="suggestions" role="listbox" aria-label={t("Suggestions")} bind:this={list} style:height="{rows}px" onscroll={() => send({ do: "barScrolled" })}>
        {#each bar.rows as row, i (row.id)}
          <div class={["row", { selected: i === bar.selected }]} id="suggestion-{i}" role="option" tabindex="-1" aria-selected={i === bar.selected}
            onpointermove={(e) => { if (i !== bar.selected) send({ do: "barHover", n: i, x: e.screenX, y: e.screenY }); }}
            onpointerdown={(e) => e.preventDefault()} onclick={() => send({ do: "barPick", n: i })} onkeydown={() => {}}>
            <span class="glyph">{#if row.url && row.kind !== "search"}<Favicon url={row.url} asks />{:else if row.pill}<Icon name="arrow" />{:else}<RowGlyph symbol={row.kind === "search" ? "magnifyingglass" : row.symbol} />{/if}</span>
            <span class="title">{row.title}{#if row.pill}{" "}{#if row.space}<em class="of"><SpaceIcon icon={row.space} size={11} /></em>{/if}{` ${row.pill}${row.tail ? ` ${row.tail}` : ""}`}{/if}{#if accessory(row)}<i>{` — ${accessory(row)}`}</i>{/if}</span>
            {#if row.trailing && row.kind !== "tab"}<span class="end">{row.trailing}</span>{/if}
            {#if row.deletable}<button class="forget" title={t("Remove from History")} aria-label={t("Remove from History")} onclick={(e) => { e.stopPropagation(); send({ do: "barDelete", n: i }); }}><Icon name="close" size={10} line={1.3} /></button>{/if}
          </div>
        {/each}
      </div>
    {/if}
    <div class="buttons" role="presentation" onpointerdown={(e) => e.preventDefault()}>
      <button class="chip" title={t("Open a tab or file")} onclick={(e) => hang(e, tabsOrFile(page))}>
        <svg width="10" height="10" viewBox="0 0 10 10" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1.5 8.5l7-7M3 1.5h5.5V7" /></svg><span>{t("Open a tab or file")}</span></button>
      <button class="go" disabled={!page.go.on} onclick={() => send({ do: "barReturn", on: false })}>{page.go.title}<svg width="15" height="11" viewBox="0 0 15 11" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M13.5 1v3.5a2 2 0 0 1-2 2H2M4.7 3.7 1.8 6.5l2.9 2.8" /></svg></button>
    </div>
  </div>
</div>

<style>
  .home { --darkGlyph: none; --lightGlyph: none; --k: 255 255 255; position: absolute; inset: 0; overflow: hidden; border-radius: inherit; color-scheme: dark; color: rgb(var(--k)); --box: rgb(25 25 25); --line: rgb(255 255 255 / 0.135); --quiet: rgb(255 255 255 / 0.53); --picked: rgb(255 255 255 / 0.14); user-select: none; }
  .home.light { --lightGlyph: brightness(0) opacity(0.8); --k: 0 0 0; color-scheme: light; --box: #fff; --line: rgb(0 0 0 / 0.17); --quiet: rgb(0 0 0 / 0.4); --picked: rgb(0 0 0 / 0.09); }
  .mark { position: absolute; display: block; }
  .plays .mark path { animation: join var(--swing) backwards, show 0.22s ease-out backwards; }
  .plays .in { animation: rise var(--smooth) calc(var(--after) + var(--n) * 50ms) backwards; }
  .plays .site { animation: land var(--bouncy) backwards; }
  @keyframes join { from { translate: var(--from); } }
  @keyframes show { from { opacity: 0; } }
  @keyframes rise { from { opacity: 0; translate: 0 8px; } }
  @keyframes land { from { opacity: 0; translate: 0 12px; scale: 0.86; } }
  .slides :is(.bar, .mark) { transition: left 0.2s ease-out, width 0.2s ease-out; }
  .greeting { position: absolute; left: calc(24px + var(--l)); right: calc(24px + var(--r)); display: flex; flex-direction: column; gap: 2px; text-align: center; }
  .greeting strong { font-size: 26px; line-height: 31px; font-weight: 600; color: rgb(var(--k) / 0.8); }
  .greeting span { font-size: 13px; line-height: 16px; font-weight: 500; color: rgb(var(--k) / 0.45); }

  .bar { box-sizing: border-box; position: absolute; border: 1px solid var(--line); border-radius: 12px; background: var(--box); box-shadow: 0 6px 20px rgb(0 0 0 / 0.16); }
  .field { position: absolute; inset: -0.5px 17px auto 42px; height: 60px; display: flex; align-items: center; gap: 8px; font: 500 17px/1.3 var(--font); cursor: text; }
  .field::after { content: ""; position: absolute; left: -27px; right: -2px; bottom: 0; height: 1px; background: var(--line); }
  .field > :global(input) { color: rgb(var(--k)); font: inherit; text-overflow: ellipsis; }
  .field > :global(input::placeholder), .rest { color: var(--quiet); opacity: 1; }
  .field > :global(input::selection) { background: var(--fieldSelection); }
  .rest { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; flex: 1; }
  .lead { position: absolute; left: -24.5px; display: grid; place-items: center; width: 18px; height: 18px; color: rgb(var(--k) / 0.5); }
  .scope { flex: none; height: 23px; padding: 0 8.5px; border-radius: 11.5px; font-size: 13px; line-height: 23px; font-weight: 600; color: #fff; background: var(--power); }
  .hint { flex: none; display: flex; align-items: center; gap: 8px; font-size: 13px; font-weight: 600; color: rgb(var(--k) / 0.4); }
  .light .hint { color: rgb(0 0 0 / 0.35); }
  /* [HomeKeycap] */
  kbd { box-sizing: border-box; display: grid; place-items: center; min-width: 19px; height: 19px; padding: 0 5px; border: solid #3d3d3d; border-width: 1px 1px 2.5px; border-radius: 4.5px; font: 700 10px/1 var(--font); color: rgb(255 255 255 / 0.82); background: #6b6b6b; }
  .light kbd { border-color: #c7c7c7; color: rgb(0 0 0 / 0.62); background: #fff; }
  .rows { position: absolute; top: 71.5px; left: 0; right: 0; padding: 0 7.5px; overflow-y: auto; scrollbar-width: none; }
  .row { position: relative; display: flex; align-items: center; gap: 11px; height: 36px; margin-bottom: 4px; padding: 0 13px; border-radius: 8px; font-size: 15px; outline: 0; }
  .row:last-child { margin-bottom: 0; }
  .row:hover { background: rgb(120 125 134 / 0.32); }
  .light .row:hover { background: rgb(15 24 44 / 0.05); }
  .row.selected { background: var(--selection, var(--picked)); }
  .glyph { flex: none; display: grid; place-items: center; width: 16px; height: 16px; color: rgb(var(--k) / 0.5); }
  .title { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .title i { font-style: normal; color: rgb(var(--k) / 0.5); }
  .end { font-size: 12px; color: rgb(var(--k) / 0.35); }
  .forget { display: none; place-items: center; width: 22px; height: 22px; margin-right: -4px; border-radius: 4px; color: rgb(var(--k) / 0.5); }
  .row:is(:hover, .selected) .forget { display: grid; }
  .row:is(:hover, .selected):has(.forget) .end { display: none; }
  .buttons { position: absolute; left: 12.5px; right: 14.5px; bottom: 11.5px; height: 32px; display: flex; justify-content: space-between; gap: 8px; container-type: inline-size; }
  .chip, .go { display: flex; align-items: center; gap: 9px; box-sizing: border-box; height: 32px; padding: 0 11.5px; border: 1px solid transparent; border-radius: 8px; font-size: 13px; font-weight: 500; letter-spacing: -0.1px; white-space: nowrap; }
  .chip { color: rgb(var(--k) / 0.6); border-color: rgb(255 255 255 / 0.15); }
  .light .chip { border-color: rgb(0 0 0 / 0.12); }
  .chip:hover { background: rgb(var(--k) / 0.07); }
  .go { margin-left: auto; color: #000; background: #d5d5d5; }
  .light .go { color: #fff; background: #4c4c4c; }
  .go svg { opacity: 0.6; }
  .go:hover:enabled { background: color-mix(in srgb, #000 10%, #d5d5d5); }
  .light .go:hover:enabled { background: color-mix(in srgb, #fff 10%, #4c4c4c); }
  .go:disabled { color: rgb(255 255 255 / 0.35); background: rgb(255 255 255 / 0.08); }
  .light .go:disabled { color: rgb(0 0 0 / 0.48); background: rgb(0 0 0 / 0.06); }
  .go:disabled svg { opacity: 1; }
  /* [RiseLayout.buttonRow] a narrow bar keeps the arrow alone. */
  @container (max-width: 250px) { .chip span { display: none; } }

  .site { position: absolute; width: 84px; height: 86px; transition: left 0.28s cubic-bezier(0.2, 0.9, 0.25, 1), top 0.32s cubic-bezier(0.2, 0.9, 0.25, 1), opacity var(--smooth), translate var(--smooth); }
  .site.held { z-index: 1; transition: none; }
  .back { opacity: 0; translate: 0 12px; pointer-events: none; }
  .card { display: block; width: 100%; height: 100%; touch-action: none; }
  .square { position: absolute; left: 13px; top: 4px; display: grid; place-items: center; width: 58px; height: 58px; border-radius: 15px; background: rgb(255 255 255 / 0.08); transition: scale var(--release), translate var(--snappy), background var(--snappy), box-shadow var(--snappy); }
  .light .square { background: rgb(0 0 0 / 0.045); }
  .site:is(:hover, .held) .square { translate: 0 -3px; background: rgb(255 255 255 / 0.11); box-shadow: 0 3px 16px rgb(0 0 0 / 0.3); }
  .light .site:is(:hover, .held) .square { background: #fff; box-shadow: 0 3px 16px rgb(0 0 0 / 0.12); }
  .site:not(.held) .card:active .square { scale: 0.94; translate: none; transition-duration: 0.12s; }
  .site.held .square { scale: 1.08; translate: none; box-shadow: 0 3px 16px rgb(0 0 0 / 0.45); }
  .light .site.held .square { box-shadow: 0 3px 16px rgb(0 0 0 / 0.2); }
  .square img { border-radius: 4px; }
  .square img.light { filter: var(--lightGlyph); }
  .square b { font-size: 20px; font-weight: 600; color: rgb(var(--k) / 0.45); }
  .name { position: absolute; left: 0; right: 0; top: 70px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-align: center; font-size: 11.5px; line-height: 14px; font-weight: 500; color: rgb(var(--k) / 0.6); }
  .site:is(:hover, .held) .name { color: rgb(var(--k) / 0.85); }
  .remove { position: absolute; left: 60px; top: 0.5px; display: none; place-items: center; width: 15px; height: 15px; border-radius: 50%; color: var(--box); background: #bfbfbf; }
  .light .remove { background: #595959; }
  .site:not(.held):hover .remove { display: grid; }

  .note, .ask, .tip { position: absolute; left: calc(50% + (var(--l) - var(--r)) / 2); transform: translateX(-50%); display: flex; align-items: center; max-width: calc(100% - 120px - var(--l) - var(--r)); white-space: nowrap; }
  .note { height: 24px; max-width: calc(100% - 48px - var(--l) - var(--r)); font-size: 13px; color: var(--accent); transition: opacity var(--smooth), translate var(--smooth); }
  .note span { margin: 0 6px; color: rgb(var(--k) / 0.6); }
  .link { font-size: 13px; font-weight: 500; color: var(--accent); cursor: pointer; }
  .shut { flex: none; display: grid; place-items: center; width: 16px; height: 16px; margin-left: 10px; color: rgb(var(--k) / 0.35); }
  .ask { bottom: 18px; height: 32px; font-size: 13px; color: rgb(var(--k) / 0.45); }
  .ask span { margin: 0 28px 0 10px; overflow: hidden; text-overflow: ellipsis; color: rgb(var(--k) / 0.6); }
  .ask .shut { width: 20px; height: 20px; margin-left: 12px; color: rgb(var(--k) / 0.45); }
  .pill { flex: none; height: 28px; padding: 0 14px; border-radius: 14px; font-size: 13px; font-weight: 600; color: #000; background: #d5d5d5; }
  .light .pill { color: #fff; background: #4c4c4c; }
  .pill.quiet, .light .pill.quiet { margin-right: 8px; box-shadow: inset 0 0 0 1px rgb(var(--k) / 0.15); font-weight: 400; color: rgb(var(--k) / 0.6); background: none; }
  .light .pill.quiet { box-shadow: inset 0 0 0 1px rgb(var(--k) / 0.12); }
  .pill.quiet:hover { background: rgb(var(--k) / 0.07); }
  .pill:hover { opacity: 0.9; }
  .pill:active { opacity: 0.78; }
  .tip { bottom: 22px; height: 24px; gap: 3px; font-size: 12px; color: rgb(var(--k) / 0.5); }
  .light .tip { color: rgb(0 0 0 / 0.45); }
  .tip span { margin-left: 4px; overflow: hidden; text-overflow: ellipsis; }
  .corner { position: absolute; right: calc(18px + var(--r)); bottom: 18px; display: grid; place-items: center; width: 32px; height: 32px; border: 1px solid rgb(255 255 255 / 0.1); border-radius: 50%; color: rgb(255 255 255 / 0.7); background: rgb(255 255 255 / 0.15); }
  .corner:hover { background: rgb(255 255 255 / 0.19); }
  .corner:active { background: rgb(255 255 255 / 0.24); }
  .light .corner { border-color: rgb(0 0 0 / 0.08); color: rgb(0 0 0 / 0.6); background: rgb(0 0 0 / 0.05); }
  .light .corner:hover { background: rgb(0 0 0 / 0.09); }
  .light .corner:active { background: rgb(0 0 0 / 0.14); }
  @media (prefers-reduced-motion: reduce) { .site, .square, .note, .slides :is(.bar, .mark) { transition: none; } }
  .of { display: inline-block; vertical-align: -2px; font-style: normal; }
</style>
