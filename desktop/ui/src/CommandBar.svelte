<script lang="ts" module>
  /** CommandBarGlyph: what Return runs is before the text, the row the arrows are on, or the first. */
  export const leading = (bar: Bar): { url?: string; symbol?: string } => {
    if (bar.leadURL) return { url: bar.leadURL };
    const row = bar.lead ? undefined : bar.rows[bar.preview === undefined ? 0 : bar.selected];
    return !row ? { symbol: "magnifyingglass" } : row.url && row.kind !== "search" ? { url: row.url } : { symbol: row.symbol };
  };
</script>
<script lang="ts">
  import { halves, t } from "./l10n";
  import look from "./address.json";
  import BarField from "./BarField.svelte";
  import { overPane } from "./barPlace";
  import DevGlyph, { type DevGlyphName } from "./DevGlyph.svelte";
  import Favicon from "./Favicon.svelte";
  import { moves } from "./motion";
  import type { Bar, Command } from "./host";
  import Icon from "./Icon.svelte";
  import RowGlyph from "./RowGlyph.svelte";
  import { appear, vanish } from "./sheets";
  import SpaceIcon from "./SpaceIcon.svelte";

  let { bar, dark = false, little, send }: { bar: Bar; /** IncognitoLook.commandBarDark. */ dark?: boolean; /** A Little Window's, or its card. */ little?: "card" | "window"; send: (c: Command) => void } = $props();
  /** Where an address's own panel goes: over the field pressed, as wide as its text; or over the toolbar, and as wide. */
  let at = $state<{ left: number; top: number; width: number; field: number; text?: number; /** The developer bar's, whose glyph and address stay where they were. */ developer?: DevGlyphName }>();
  const hang = (node: HTMLElement): void => {
    const from = bar.over && document.querySelector(bar.over === "toolbar" ? "[data-bar]" : "[data-address]"), anchor = from?.getBoundingClientRect();
    if (!from || !anchor) return;
    // It is typed after the toolbar's buttons, where the address starts.
    const site = from.querySelector<HTMLElement>("[data-glyph]");
    if (bar.over === "toolbar" && site) return void (at = { left: anchor.x, top: anchor.y, width: anchor.width, field: anchor.height, text: site.getBoundingClientRect().x - anchor.x + 1, developer: site.dataset.glyph as DevGlyphName });
    if (bar.over === "toolbar") return void (at = { left: anchor.x, top: anchor.y, width: anchor.width, field: anchor.height, text: (from.querySelector(".left")?.getBoundingClientRect().right ?? anchor.x) - anchor.x });
    const s = look.sidebar, ruler = document.createElement("canvas").getContext("2d");
    if (ruler) ruler.font = `500 ${s.size}px ${getComputedStyle(node).fontFamily}`;
    const text = Math.ceil(ruler?.measureText(bar.push.text).width ?? bar.push.text.length * 7);
    at = { left: anchor.x, top: anchor.y, width: Math.max(0, Math.min(Math.min(Math.max(text, s.fieldMin), s.fieldMax) + s.chrome, innerWidth - anchor.x - s.margin)), field: s.input };
  };
  const lead = $derived(leading(bar)), kind = $derived(little === "card" ? "window" : (bar as Bar | undefined /* As it goes. */)?.over ? "address" : "bar");
  const lit = $derived(bar.card && Object.entries(bar.card).map(([k, v]) => `--lit${k[0]!.toUpperCase()}${k.slice(1)}: ${v}`).join("; "));
  let veil = $state<HTMLElement>();
  const panel = $derived(look[bar.over ?? "sidebar"]);
  let list = $state<HTMLElement>(), panelBox = $state<HTMLElement>(), wide = $state(0), tall = $state(0);
  /** Over the pane of a split whose address it is. */
  let paned = $state<{ left: number; top: number }>();
  $effect(() => {
    const pane = bar.pane && document.querySelector(`[data-pane="${bar.pane}"]`)?.getBoundingClientRect();
    paned = pane && panelBox ? overPane(pane, { width: wide, height: tall }, panelBox.offsetWidth) : undefined;
  });
  const left = $derived(at?.left ?? paned?.left), top = $derived(at?.top ?? paned?.top);
  // [CommandBarView.scopeChanged] Into a scope and out of it the bar dips, and a site's colour washes over it.
  const more = halves("Learn more about your data on Cra %@.");
  let turns = $state(0), wash = $state.raw<{ color: string }>();
  let was = !!(() => bar)().scope;
  $effect(() => {
    if (!!bar.scope === was) return;
    was = !!bar.scope;
    if (!moves()) return;
    turns += 1;
    wash = bar.scopeLook?.highlight ? { color: bar.scopeLook.highlight } : undefined;
    if (!wash) return;
    const over = setTimeout(() => (wash = undefined), 1300);
    return () => clearTimeout(over);
  });
  $effect(() => { list?.children[bar.selected]?.scrollIntoView?.({ block: "nearest" }); });
</script>

<!-- A page without an icon has the glyph of its kind, not a square [CommandBarRowView, addressImage]. -->
{#snippet globe()}<RowGlyph symbol="globe" size={14} />{/snippet}
<svelte:window bind:innerWidth={wide} bind:innerHeight={tall} />
<div class="veil" role="presentation" bind:this={veil} onpointerdown={(e) => { if (e.target === e.currentTarget) send({ do: "barClose" }); }}>
  {#if wash}{#key wash}<i class={["glow", little, at && `at ${bar.over}`, { paned }]} style:left={left === undefined ? undefined : `${left}px`} style:top={top === undefined ? undefined : `${top}px`} style:width={at && `${at.width}px`} style:height="{panelBox?.offsetHeight ?? 0}px" style:--wash={wash.color}></i>{/key}{/if}
  <div class={["bar", little, at && `at ${bar.over}`, { paned, lit: bar.card, developer: at?.developer, dips: turns % 2 === 1, again: turns > 0 && turns % 2 === 0 }]} bind:this={panelBox} {@attach hang} in:appear={kind} out:vanish={kind} onoutrostart={() => veil?.style.setProperty("pointer-events", "none")} onintrostart={() => veil?.style.removeProperty("pointer-events")} role="dialog" aria-label={t("Command Bar")} style:color-scheme={bar.card ? "light" : dark ? "dark" : undefined} style={lit} style:--selection={bar.selection} style:--fieldSelection={bar.fieldSelection} style:--places={bar.places} style:background-color={bar.scopeLook?.fill} style:--pill={bar.scopeLook?.pill}
    style:left={left === undefined ? undefined : `${left}px`} style:top={top === undefined ? undefined : `${top}px`} style:width={at && `${at.width}px`} style:--field={at && `${at.field}px`} style:--text={at?.text !== undefined ? `${at.text}px` : undefined} style:--rowsTop="{panel.top}px" style:--rowsEnd="{panel.bottom}px" style:--round="{panel.corner}px">
    {#if wash}{#key wash}<i class="wash" style:--wash={wash.color}></i>{/key}{/if}
    <div class="field">
      <span class={["lead", at?.developer]}>{#if at?.developer}<DevGlyph name={at.developer} size={14} />{:else if lead.url}<Favicon url={lead.url} ink={bar.card?.glyph} blank={globe} />{:else if (lead.symbol ?? "globe") === "magnifyingglass"}<Icon name="search" size={16.5} line={1.4} />{:else}<RowGlyph symbol={lead.symbol} size={14} />{/if}</span>
      {#if bar.scope}<span class="scope">{bar.scope}</span>{/if}
      <BarField {bar} {send} />
      {#if bar.hint}<span class="hint">{bar.hint}<kbd>{bar.hintTab}</kbd>{#if bar.hintSpace}{t("or")}<kbd>{bar.hintSpace}</kbd>{/if}</span>{/if}
      {#if bar.notice?.badge}<button class="info" style:background={bar.notice.badge} aria-label={t("Search suggestions")} onclick={() => send({ do: "barNotice", title: "show" })}><svg width="15" height="15" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.300" stroke-linecap="round" aria-hidden="true"><circle cx="8" cy="8" r="6.700" /><path d="M8 7.200v3.700M8 4.900v.01" stroke-width="1.700" /></svg></button>{/if}
      {#if little}<button class="shut" aria-label={t("Close")} onclick={() => send({ do: "barClose" })}><Icon name="close" size={14} line={1.8} /></button>{/if}
    </div>
    {#if bar.rows.length}
      <div class="rows" id="suggestions" role="listbox" aria-label={t("Suggestions")} bind:this={list} onscroll={() => send({ do: "barScrolled" })}>
        {#each bar.rows as row, i (row.id)}
          <div class={["row", { selected: i === bar.selected }]} id="suggestion-{i}" role="option" tabindex="-1" aria-selected={i === bar.selected}
            onpointermove={(e) => { if (i !== bar.selected) send({ do: "barHover", n: i, x: e.screenX, y: e.screenY }); }}
            onpointerdown={(e) => e.preventDefault()} onclick={() => send({ do: "barPick", n: i })} onkeydown={() => {}}>
            <span class={["tile", { command: row.kind === "command", framed: row.kind === "command" || row.pill }]}>
              {#if row.pill}<Icon name="arrow" />{:else if row.icon}<img src="data:image/png;base64,{row.icon}" alt="" width="28" height="28" />{:else if row.url && row.kind !== "search"}<Favicon url={row.url} asks ink={i === bar.selected ? "currentColor" : bar.card?.glyph} blank={globe} />{:else}<RowGlyph symbol={row.symbol} />{/if}
            </span>
            {#if row.title}<span class="title">{row.title}{#if row.detail}<i>{` — ${row.detail}`}</i>{/if}</span>{/if}
            {#if row.pill}<span class="pill">{#if row.space}<SpaceIcon icon={row.space} size={11} />{/if}{row.pill}</span>{/if}
            {#if row.tail}<span class="title">{row.tail}</span>{/if}
            <span class="space"></span>
            {#if row.trailing}<span class="end">{#if row.space && !row.pill}<SpaceIcon icon={row.space} size={13} />{/if}{row.trailing}</span>{/if}
            {#if row.arrow}<span class="tile framed go"><Icon name="arrow" /></span>{/if}
            {#if row.deletable && i === bar.selected}
              <button class="tile" aria-label={t("Delete suggestion")} onclick={(e) => { e.stopPropagation(); send({ do: "barDelete", n: i }); }}><Icon name="close" size={14} line={1.7} /></button>
            {/if}
          </div>
        {/each}
      </div>
    {/if}
    {#if bar.notice?.fill}<div class="notice" role="group" aria-label={t("We talk to your search engine to help us suggest results.")} style:--button={bar.notice.fill} style:--rim={bar.notice.outline}>
      <svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" aria-hidden="true"><circle cx="8" cy="8" r="6.900" /><path d="M8 7.200v3.800M8 4.800v.01" stroke-width="1.500" /></svg>
      <p><strong>{t("We talk to your search engine to help us suggest results.")}</strong><small>{more[0]}<button role="link" onclick={() => send({ do: "barNotice", title: "learnMore" })}>{t("here")}</button>{more[1]}</small></p>
      <button class="does" onclick={() => send({ do: "barNotice", title: "settings" })}>{t("Search Settings…")}</button>
      <button class="does" onclick={() => send({ do: "barNotice", title: "dismiss" })}>{t("Dismiss")}</button>
    </div>{/if}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  /* CommandBarView: the top is 168.5 pt over the window's middle; dark (26,26,26) at 0.85, light white at 0.94. */
  .bar { --darkGlyph: none; --lightGlyph: none; position: absolute; left: 50%; top: max(20px, calc(50% - 168.5px)); width: min(var(--commandBarWidth), 100vw - 80px); translate: -50% 0; border-radius: 12px; overflow: hidden;
         color: light-dark(rgb(0 0 0 / 0.85), #d6d6d6); --dim: light-dark(rgb(0 0 0 / 0.4), #757575); --faint: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.05));
         background: light-dark(rgb(255 255 255 / 0.94), rgb(26 26 26 / 0.85)); backdrop-filter: blur(30px); box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.18)); }
  /* An address's: [SidebarAddressPanel], and across the page under its bar [DeveloperBarPanel]. A panel of the system's, with its shadow [hasShadow], not the bar's own. */
  .bar.paned, .glow.paned { translate: none; }
  .bar.at { translate: none; border-radius: var(--round); box-shadow: 0 5px 14px rgb(0 0 0 / 0.22), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.18)); }
  .bar.toolbar { border-radius: var(--contentCornerRadius) var(--contentCornerRadius) var(--round) var(--round); }
  .field { display: flex; align-items: center; gap: 10px; height: var(--barFieldHeight); padding: 0 22px 0 52px; }
  .lead { position: absolute; left: 21px; display: grid; place-items: center; width: 22px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); }
  .field > :global(input) { color: light-dark(#000, #fff); font: 500 var(--commandFieldSize)/1.4 var(--font); }
  .field > :global(input::placeholder) { color: rgb(163 163 163); opacity: 1; }
  .field > :global(input::selection) { background: var(--fieldSelection); }
  .at .field { height: var(--field); }
  .at .field > :global(input) { font-size: 13px; }
  .at .lead > :global(svg) { width: 14px; height: 14px; }
  .bar.toolbar .lead { left: calc(var(--text) + 4px); }
  .bar.developer .field > :global(input) { font-family: Inconsolata, monospace; }
  .bar.developer .lead { left: calc(var(--text) + 2px); }
  .bar .lead.insecure { color: rgb(211 97 77); }
  .bar.toolbar .field { padding: 0 14px 0 calc(var(--text) + 32px); }
  .scope { flex: none; margin-right: 1px; padding: 0 10.5px; height: 23px; border-radius: 11.5px; font: 600 13px/23px var(--font); color: #fff; background: var(--pill); box-shadow: 0 0 16px color-mix(in srgb, var(--pill) 30%, transparent); white-space: nowrap; }
  /* A spring toward 0.95 cut off after 0.1 s and played back [bounceAnimation]. */
  .dips { animation: dip 0.2s; }
  .again { animation: dipAgain 0.2s; }
  @keyframes dip { 50% { scale: 0.988; } }
  @keyframes dipAgain { 50% { scale: 0.988; } }
  /* [showSplash] Inside at once, gone after a second [innerSplashCurve]; round the bar it blurs and fades. */
  .wash { position: absolute; inset: 0; z-index: -1; background: var(--wash); opacity: 0; animation: wash 1s linear; }
  @keyframes wash { 0%, 17% { opacity: 0.42; } 21% { opacity: 0.374; } 27% { opacity: 0.281; } 33% { opacity: 0.218; } 39% { opacity: 0.151; } 45% { opacity: 0.126; } 57% { opacity: 0.078; } 69% { opacity: 0.045; } 87% { opacity: 0.025; } 100% { opacity: 0; } }
  .glow { position: absolute; left: 50%; top: max(20px, calc(50% - 168.5px)); width: min(var(--commandBarWidth), 100vw - 80px); translate: -50% 0; border-radius: 12px; background: var(--wash); animation: glow 1.2s ease-out forwards; pointer-events: none; }
  .glow.at { translate: none; }
  .glow.window { top: 33.333vh; width: min(500px, 100vw - 40px); }
  .glow.card { display: none; }
  @keyframes glow { from { filter: blur(0); opacity: 1; } to { filter: blur(150px); opacity: 0; } }
  .pill { display: flex; align-items: center; gap: 5px; padding: 0 9px; border-radius: 4px; height: 24px; line-height: 24px; background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.13)); white-space: nowrap; }
  .hint { display: flex; align-items: center; gap: 10px; color: light-dark(rgb(0 0 0 / 0.33), rgb(255 255 255 / 0.33)); font-size: 13px; font-weight: 600; white-space: nowrap; }
  kbd { height: 23px; padding: 0 4px; border-radius: 6px; color: light-dark(rgb(0 0 0 / 0.67), rgb(255 255 255 / 0.67)); background: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.04)); font: 600 13px/23px var(--font); }
  .rows { height: calc(var(--places) * var(--barRowHeight) + (var(--places) - 1) * var(--barRowGap) + 18px); overflow-y: auto; scrollbar-width: none; padding: 8px 10px; position: relative; }
  .at .rows { height: calc(var(--places) * var(--barRowHeight) + (var(--places) - 1) * var(--barRowGap) + var(--rowsTop) + var(--rowsEnd)); padding: var(--rowsTop) 10px var(--rowsEnd); }
  .bar.sidebar .row { font-size: 13px; font-weight: 600; }
  .bar.sidebar .title i { display: none; }
  .rows::before { content: ""; position: absolute; left: 16px; right: 16px; top: 0; height: 1px; background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  /* [SidebarAddressPanel] has no line under its field. */
  .at .rows::before { display: none; }
  .row { display: flex; align-items: center; height: var(--barRowHeight); margin-bottom: var(--barRowGap); padding: 0 12px 0 10px; gap: 8px; border-radius: 6px; font-size: var(--barTitleSize); font-weight: 500; outline: 0; }
  .tile { display: grid; place-items: center; flex: none; width: 24px; height: 24px; border-radius: 4px; }
  .framed { background: var(--faint); }
  .title { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  i { font-style: normal; font-weight: 400; color: var(--dim); }
  .space { flex: 1; }
  .end { display: flex; align-items: center; gap: 6px; color: var(--dim); white-space: nowrap; font-size: 13px; font-weight: 500; }
  .go { margin-left: 2px; }
  .selected { background: var(--selection); color: #fff; --dim: rgb(255 255 255 / 0.85); }
  .selected .tile:not(.command):has(> :global(:is(img, i))), .selected .go, .selected .framed:not(.command) { background: #fff; color: rgb(from var(--selection) r g b / 1); }
  .selected .end { color: #fff; }
  /* [LittleCard] A Little Window's: its top a third of the way down; and the card's, which is the window. */
  .window { top: 33.333vh; width: min(500px, 100vw - 40px); max-height: calc(66.667vh - 1px); display: flex; flex-direction: column; }
  .card { left: 1px; right: 1px; top: 1px; width: auto; max-height: calc(100vh - 2px); display: flex; flex-direction: column; translate: none; border-radius: 0 0 9px 9px; background: #15141c; backdrop-filter: none; box-shadow: 0 0 0 1px #4b4a50; }
  .window .field, .card .field { flex: none; padding-right: 21px; }
  .card .field { padding-right: 21.5px; }
  .window .rows, .card .rows { min-height: 0; }
  .card .rows::before { left: 12px; right: 12px; background: #2c2b32; }
  .shut { flex: none; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; color: var(--dim); background: var(--faint); }
  .card .shut { color: #9c9a9e; background: #28262d; }
  /* SearchSuggestionsNotice: a 24 px disc, and a black strip in the last row's place, 60 px to the bar's edge. */
  .info { flex: none; display: grid; place-items: center; width: 24px; height: 24px; margin-right: -1px; border-radius: 12px; color: light-dark(rgb(0 0 0 / 0.47), rgb(255 255 255 / 0.55)); }
  .rows:has(+ .notice) { height: calc((var(--places) - 1) * (var(--barRowHeight) + var(--barRowGap)) + 8px); padding-bottom: 0; }
  .notice { display: flex; align-items: center; gap: 10px; box-sizing: border-box; height: 60px; padding: 0 10px 0 17.500px; color: rgb(115 115 115); background: #000; }
  .notice > svg { flex: none; margin-right: 6px; }
  .notice p { flex: 1; min-width: 0; margin: 0; }
  .notice strong, .notice small { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .notice strong { font-size: 13px; line-height: 16px; color: rgb(237 237 237); }
  .notice small { margin-top: 1px; font-size: 12px; line-height: 15px; color: rgb(126 126 126); }
  .notice small button { display: inline; text-decoration: underline; font: inherit; color: inherit; }
  .does { flex: none; height: 37px; padding: 0 12px; border: 1px solid var(--rim); border-radius: 5px; background: var(--button); color: rgb(235 235 239); font-size: 13px; font-weight: 500; }
  /* A command's keeps its faint fill, white on the row's colour. */
  .selected .command { background: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.05)); }
  button.tile { color: rgb(255 255 255 / 0.6); transition: background 0.1s; }
  button.tile:hover { background: rgb(255 255 255 / 0.2); color: #fff; }
  /* [LittleCard.LightTones] The card opened in Light: a Little Window's light colours, and an ink that reads on them. */
  .lit { --dim: var(--litSecondary); background: var(--litBar); box-shadow: 0 0 0 1px var(--litBorder); }
  .lit .rows::before { background: var(--litBorder); }
  .lit .shut { color: var(--litSecondary); background: var(--litClose); }
  .lit .field > :global(input::placeholder), .lit .hint { color: var(--litSecondary); }
  .lit .field > :global(input::selection) { color: var(--litSelected); }
  .lit .scope, .lit .selected .end { color: var(--litSelected); }
  .lit .selected { color: var(--litSelected); --dim: rgb(from var(--litSelected) r g b / 0.85); }
  .lit .selected .tile:not(.command):has(> :global(:is(img, i))), .lit .selected .go, .lit .selected .framed:not(.command) { color: var(--litGlyph); }
  .lit button.tile { color: rgb(from var(--litSelected) r g b / 0.6); }
  .lit button.tile:hover { background: rgb(from var(--litSelected) r g b / 0.2); color: var(--litSelected); }
</style>
