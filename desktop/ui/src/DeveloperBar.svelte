<!-- Arc's developer bar over a Developer Mode site (PaneToolbarView's `developer`, GitHub #42): 40 px of the space's colour under
     faint stripes, the glyph of the connection, the whole address, edited where it is, and the page's tools. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { BarItem, Command, PaneState, ShellState, Tile } from "./host";
  import DevGlyph, { type DevGlyphName } from "./DevGlyph.svelte";
  import ExtensionIcon from "./ExtensionIcon.svelte";
  import Icon from "./Icon.svelte";
  import { appMenu, barMenu, extensionMenu, paneMenu, type MenuItem } from "./menus";
  import Popups from "./Popups.svelte";
  import { developerTools } from "./toolbar";

  let { pane, shell, room = 0, past = 0, width, several, icons, send, open }: {
    pane: PaneState; shell?: ShellState; room?: number; past?: number; width: number; several: boolean; icons: Record<string, Tile>; send: (c: Command) => void;
    open: (items: MenuItem[], x: number, y: number, end?: boolean) => void;
  } = $props();
  const bar = $derived(pane.bar!), developer = $derived(bar.developer!);
  let hovered = $state(false);
  const act = (title: string) => send({ do: "paneAct", id: pane.id, title });
  const shows = (items: BarItem[]) => items.filter((i) => i.kind !== "none" && (hovered || !i.onHover));
  const laid = $derived(developerTools(shows(bar.right), width - room - past, several));
  const names: Partial<Record<BarItem["kind"], string>> = { toggleSidebar: t("Show Sidebar"), copyURL: t("Copy URL"), capturePortrait: t("Capture in Portrait Mode"), capturePage: t("Capture a portion of this page"),
    jsConsole: t("Toggle Console"), networkPanel: t("Toggle Network Panel"), inspectElement: t("Inspect Element"), extensions: t("Extensions"), addSplit: t("Add Split View"), options: t("Split View Options"), close: t("Close this Split Pane") };
  const name = (i: BarItem) => (i.kind === "extension" ? icons[i.id!]?.name ?? t("Extension") : i.kind === "reader" ? (i.on ? t("Hide Reader") : t("Show Reader")) : names[i.kind]!);
  function press(i: BarItem, event: MouseEvent) {
    const at = (event.currentTarget as HTMLElement).getBoundingClientRect();
    if (i.kind === "options") open(paneMenu(pane), at.x, at.bottom + 4);
    else act(i.kind === "extension" ? `extension:${i.id}` : i.kind === "addSplit" ? "addSplitView" : i.kind);
  }
  function its(i: BarItem, event: MouseEvent) {
    const tile = i.kind === "extension" && icons[i.id!];
    if (!tile || !pane.focused) return;
    event.preventDefault();
    open(extensionMenu(tile), event.clientX, event.clientY);
  }

  // The address [DeveloperAddressEdit]: the caret goes where the click lands; its first change drops the suggestions, whose field
  // goes on from there; Return goes there, Escape puts the address back.
  let edits = $state<{ from: string; caret: number }>();
  const advance = 6.5;
  function edit(event: MouseEvent) {
    if (!pane.focused) act("focus");
    const from = developer.typed ? developer.address : pane.edit ?? developer.address, at = (event.currentTarget as HTMLElement).getBoundingClientRect();
    edits = { from, caret: event.detail ? Math.max(0, Math.min(from.length, Math.round((event.clientX - at.x) / advance))) : from.length };
  }
  const take = (node: HTMLInputElement): void => { node.value = edits!.from; node.focus(); node.setSelectionRange(edits!.caret, edits!.caret); };
  const typed = (e: Event & { currentTarget: HTMLInputElement }) => { if (e.currentTarget.value !== edits!.from) act(`typed:${e.currentTarget.selectionStart ?? e.currentTarget.value.length}:${e.currentTarget.value}`); };
  function key(event: KeyboardEvent & { currentTarget: HTMLInputElement }) {
    if (event.isComposing || (event.key !== "Enter" && event.key !== "Escape")) return;
    event.preventDefault();
    event.stopPropagation();
    send({ do: "address", id: pane.id, title: event.key === "Enter" ? event.currentTarget.value : "" });
    edits = undefined;
  }
</script>

{#snippet button(item: BarItem)}
  {#if item.kind === "divider"}<i class="rule"></i>
  {:else}<button class={["tool", item.kind]} data-control data-bar-extensions={(item.kind === "extensions" && pane.focused) || undefined} aria-label={name(item)} title={item.kind === "extension" ? undefined : name(item)} onclick={(e) => press(item, e)} oncontextmenu={(e) => its(item, e)}>
    {#if item.kind === "extension"}{#if icons[item.id!]?.icon}<ExtensionIcon id={item.id!} icon={icons[item.id!]!.icon!} />{:else}<DevGlyph name="extensions" />{/if}
    {:else if item.kind === "addSplit" || item.kind === "options" || item.kind === "close" || item.kind === "reader"}<Icon name={item.kind} size={14} line={1.3} filled={item.on} />
    {:else if item.kind === "toggleSidebar"}<Icon name="sidebar" size={15.5} line={1.4} />
    {:else}<DevGlyph name={item.kind as DevGlyphName} />{/if}
  </button>{/if}
{/snippet}

<header data-bar={pane.focused || undefined} class={{ editing: edits }} role="toolbar" tabindex="-1" aria-label={pane.title} onpointerenter={() => (hovered = true)} onpointerleave={() => (hovered = false)}
  style:--fill={bar.fill} style:--barInk={bar.ink} style:--barDim={bar.dim} style:--barHover={bar.hover} style:--bottom={bar.rule} style:--divider={developer.divider} style:--selected={developer.selection} style:padding-right="{room + past + (room ? 0 : 5.5)}px">
  {#each shows(bar.left) as item (item.kind)}{@render button(item)}{/each}
  <button class={["site", developer.glyph]} data-control data-glyph={developer.glyph} data-bar-sites={pane.focused || undefined} aria-label={t("Site Control Center")} onclick={() => act("sites")}><DevGlyph name={developer.glyph} size={14} /></button>
  {#if edits}<input data-control {@attach take} oninput={typed} onkeydown={key} onblur={() => (edits = undefined)} aria-label={t("Edit address")} spellcheck="false" autocomplete="off" />
  {:else}<button class="url" data-control aria-label={t("Address")} onclick={edit} oncontextmenu={(e) => { e.preventDefault(); open(barMenu(pane), e.clientX, e.clientY); }}><span>{developer.address}</span></button>{/if}
  {#each laid.tools as item, i (i)}{@render button(item)}{/each}
  {#if laid.rest.length}<i class="rule end"></i>{/if}
  <Popups id={pane.id} {open} />
  {#each laid.rest as item (item.kind + (item.id ?? ""))}{@render button(item)}{/each}
  {#if room}<div class="room" data-drag style:width="{room}px" style:right="{past}px">
    <button data-control aria-label={t("Cra menu")} title={t("Cra menu")} onclick={(e) => { const b = e.currentTarget.getBoundingClientRect(); open(appMenu(shell!), b.right, b.bottom + 4, true); }}><Icon name="more" size={15} line={1.3} /></button>
  </div>{/if}
</header>

<style>
  @font-face { font-family: Inconsolata; font-weight: 500; src: url("../../../resources/fonts/Inconsolata-Medium.ttf"); }
  /* DeveloperStripesView: white 2 % bands at 45°, 21 px along the bar every 45, the first 14.5 px in at its top. */
  header { position: relative; display: flex; align-items: center; box-sizing: border-box; height: 40px; padding-left: 8px; border-radius: var(--contentCornerRadius) var(--contentCornerRadius) 0 0; color: var(--barDim); user-select: none; box-shadow: inset 0 -1px var(--bottom);
           background: repeating-linear-gradient(45deg, transparent 0 6.718px, rgb(255 255 255 / 0.02) 6.718px 21.567px, transparent 21.567px 31.82px) var(--fill); }
  .editing::before { content: ""; position: absolute; inset: 0; border-radius: inherit; background: rgb(255 255 255 / 0.09); pointer-events: none; }
  .tool, .site, .room button { display: grid; place-items: center; flex: none; width: 28px; height: 28px; border-radius: 6px; transition: background 0.15s; }
  .toggleSidebar { width: 37px; margin-left: -5.5px; }
  .site { border-radius: 5px; margin-right: 5px; }
  .site.insecure { color: rgb(211 97 77); }
  .tool:hover, .site:hover, .room button:hover { background: var(--barHover); }
  .url, input { flex: 1; min-width: 0; height: 28px; margin-right: 7px; padding: 2px 0 0; text-align: left; white-space: nowrap; color: var(--barInk); font: 500 13px Inconsolata, monospace; }
  .url span { display: block; overflow: hidden; text-overflow: ellipsis; }
  input { border: 0; outline: 0; background: none; user-select: text; }
  input::selection { background: var(--selected); }
  .rule { flex: none; width: 1px; height: 20px; margin: 0 8px; background: var(--divider); }
  .copyURL + .rule { margin: 0 13.5px; }
  .rule.end { margin: 0 7.5px; }
  .extension > :global(*) { margin: -1px 0; }
  .room { position: absolute; top: 0; height: 100%; }
  .room button { position: absolute; top: 6px; right: calc(var(--captionWidths) + 2px); }
</style>
