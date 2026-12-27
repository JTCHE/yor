<script lang="ts">
  import { t } from "./l10n";
  import BarGlyph, { type BarGlyphName } from "./BarGlyph.svelte";
  import CopyLink from "./CopyLink.svelte";
  import { tip } from "./hangs";
  import AddressEdit from "./AddressEdit.svelte";
  import type { BarItem, Command, PaneState, ShellState, Tile } from "./host";
  import ExtensionIcon from "./ExtensionIcon.svelte";
  import Icon, { type IconName } from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import { appMenu, barMenu, extensionMenu, paneMenu, reloadMenu } from "./menus";
  import { swap } from "./motion";
  import { pinDrag, pressPin } from "./pins";
  import { copies, histories } from "./pages.svelte";
  import Popups from "./Popups.svelte";
  import { layBar } from "./toolbar";

  let { pane, shell, room = 0, past = 0, lead = 0, width, several, icons, send, open, size = 14, keys = shell?.tipKeys }: {
    /** Its arrows' [SF point size]. */ size?: number; keys?: Record<string, string>;
    pane: PaneState; shell?: ShellState; /** What Windows' buttons and the app's menu take of its end; what they leave moves the window. */ room?: number; /** How much of its end is out of the window. */ past?: number; /** And how much of its start, beside a Library on the right. */ lead?: number; width: number; several: boolean; icons: Record<string, Tile>; send: (c: Command) => void;
    open: (items: MenuItem[], x: number, y: number, end?: boolean) => void;
  } = $props();
  const bar = $derived(pane.bar!);
  let hovered = $state(false), copied = $state(0);
  const whose = $derived(pane.id);
  $effect.pre(() => { void whose; copied = 0; });
  const act = (title: string) => send({ do: "paneAct", id: pane.id, title });

  const ruler = document.createElement("canvas").getContext("2d");
  const measure = (text: string) => { if (!ruler) return text.length * 7; ruler.font = `500 13px ${getComputedStyle(document.body).fontFamily}`; return Math.ceil(ruler.measureText(text).width); };
  const shows = (items: BarItem[]) => items.filter((i) => i.kind !== "none" && (hovered || !i.onHover));
  const laid = $derived(layBar(shows(bar.left), shows(bar.right), measure(bar.lead + bar.host + bar.path), width - room - past - lead, several, room));
  const left = $derived(pane.empty ? shows(bar.left) : laid.left);
  const right = $derived(pane.empty ? shows(bar.right) : laid.right);

  // One that hides until it is needed stays while its address is changed.
  $effect(() => { if (pane.floats && editing) { send({ do: "sidebarHold", on: true }); return () => send({ do: "sidebarHold", on: false }); } });

  // Refresh turns to stop half a second into a load.
  let stops = $state(false);
  $effect(() => {
    if (!bar.loading) { stops = false; return; }
    const wait = setTimeout(() => (stops = true), 500);
    return () => clearTimeout(wait);
  });
  const names = { back: t("Go Back"), forward: t("Go Forward"), extension: "", toggleSidebar: t("Show Sidebar"), sites: t("Site Control Center"), translate: t("Translation Options"), reader: "", addSplit: t("Add Split View"), options: t("Split View Options"), close: t("Close this Split Pane"), none: "", reload: "" };
  const glyphs: Partial<Record<BarItem["kind"], IconName>> = { translate: "translate", reader: "reader", none: "more" };
  const drawn: Partial<Record<BarItem["kind"], BarGlyphName>> = { back: "back", forward: "forward", extension: "sites", toggleSidebar: "sidebar", sites: "sites", addSplit: "split", options: "split", close: "close" };
  const commands: Partial<Record<BarItem["kind"], string>> = { back: "goBack", forward: "goForward", reload: "reload", toggleSidebar: "toggleSidebar", addSplit: "addSplitView", close: "closeSplitPane" };
  const name = (i: BarItem) => (i.kind === "reload" ? (stops ? t("Stop") : t("Reload")) : i.kind === "reader" ? (i.on ? t("Hide Reader") : t("Show Reader")) : i.kind === "extension" ? icons[i.id!]?.name ?? t("Extension") : names[i.kind as keyof typeof names]);
  /** The Mac's words, with the shortcut. */
  const says = (i: BarItem) => {
    const text = i.kind === "reload" && !stops ? t("Refresh") : i.kind === "sites" ? t("Extensions") : name(i), key = keys?.[commands[i.kind] ?? ""];
    return key ? `${text} (${key})` : text;
  };
  // The same tab's, as long as it may be.
  let edits = $state(false);
  const editing = $derived(edits && pane.edit !== undefined);
  function edit() {
    if (pane.edit === undefined) return act("editURL");
    if (!pane.focused) act("focus");
    edits = true;
  }
  /** Refresh's right click ([ReloadMenuRows]). */
  function more(i: BarItem, event: MouseEvent) {
    if (i.kind !== "reload" || !shell?.reloadMenu) return;
    event.preventDefault();
    const at = (event.currentTarget as HTMLElement).getBoundingClientRect();
    if (!pane.focused) act("focus");
    open(reloadMenu(shell), at.x, at.bottom + 4);
  }
  /** The rows are the page's of the pane in use. */
  function its(i: BarItem, event: MouseEvent) {
    const tile = i.kind === "extension" && icons[i.id!];
    if (!tile || !pane.focused) return;
    event.preventDefault();
    open(extensionMenu(tile), event.clientX, event.clientY);
  }
  /** Not while the page loads, nor on a Peek's bar, whose page is no tab. */
  function twice(i: BarItem, event: MouseEvent) {
    const copy = i.kind === "reload" && !stops && shell ? copies(event, pane.id) : undefined;
    if (copy) send(copy);
    return !!copy;
  }
  /** A pinned extension takes another's place. */
  const moved = pinDrag((c) => send(c));
  function press(i: BarItem, event: MouseEvent) {
    const at = (event.currentTarget as HTMLElement).getBoundingClientRect();
    if (i.kind === "options") open(paneMenu(pane), at.x, at.bottom + 4);
    else if (i.kind === "back") act("goBack");
    else if (i.kind === "forward") act("goForward");
    else if (i.kind === "reload") { if (!twice(i, event)) act(stops ? "stop" : "reload"); }
    else if (i.kind === "extension") pressPin(event.currentTarget as Element, { do: "paneAct", id: pane.id, title: `extension:${i.id}` }, send);
    else if (i.kind === "addSplit") act("addSplitView");
    else act(i.kind);
  }
</script>

<header data-bar={pane.focused || undefined} class={{ empty: pane.empty }} role="toolbar" tabindex="-1" aria-label={pane.title} onpointerenter={() => (hovered = true)} onpointerleave={() => (hovered = false)}
  style:background-color={bar.fill} style:--barInk={bar.ink} style:--barDim={bar.dim} style:--barHover={bar.hover} style:--urlHover={bar.addressHover ?? bar.hover} style:--rule={bar.rule}>
  <div class="group left" style:left={lead ? `${lead + 2.5}px` : undefined}>
    {#each left as item (item.kind)}
      <button class="nav" data-control {@attach item.kind === "back" || item.kind === "forward" ? histories(item.kind === "forward", pane.id) : undefined} disabled={!item.enabled} aria-label={name(item)} title={says(item)} onclick={(e) => press(item, e)} onauxclick={(e) => twice(item, e)} oncontextmenu={(e) => more(item, e)}>
        {#if item.kind === "reload"}
          {#key stops}<span class="glyph" in:swap out:swap><BarGlyph name={stops ? "close" : "reload"} {size} /></span>{/key}
        {:else}<BarGlyph name={drawn[item.kind]!} size={item.kind === "toggleSidebar" ? 14 : pane.empty ? 15.5 : size} />{/if}
      </button>
    {/each}
  </div>
  {#if pane.empty}
    <button class="placeholder" data-control style:left="calc(50% + {((left.length ? 1 + left.length * 37 : 0) + lead - (room || 5) - past - right.length * 36) / 2}px)" onclick={() => act("editURL")}>{t("Search or Enter URL…")}</button>
  {:else if editing}
    <div class="address editing" data-control style:left="{lead + left.length * 37 + 4}px" style:right="{room + past + right.length * 36 + 8}px"><AddressEdit id={pane.id} url={pane.edit!} ends={() => (edits = false)} {send} /></div>
  {:else}
    <div class="address" role="presentation" data-control style:left="{lead + laid.x}px" style:width="{laid.width}px" oncontextmenu={(e) => { e.preventDefault(); open(barMenu(pane), e.clientX, e.clientY); }}>
      {#if laid.copy}<button class="copy" aria-label={t("Copy URL")} title={t("Copy URL")} onclick={() => { copied++; act("copyURL"); }}><CopyLink n={copied} /></button>{/if}
      <button class={["url", { copy: laid.copy }]} aria-label={t("Address")} {@attach tip(() => ({ text: pane.url ?? "", at: "pointer" }))} onclick={edit}><span>{bar.lead}<b>{bar.host}</b>{bar.path}</span></button>
    </div>
  {/if}
  {#if room}<div class="room" data-drag style:width="{room}px" style:right="{past}px">
    <button data-control aria-label={t("Cra menu")} title={t("Cra menu")} onclick={(e) => { const b = e.currentTarget.getBoundingClientRect(); open(appMenu(shell!), b.right, b.bottom + 4, true); }}><Icon name="more" size={15} line={1.3} /></button>
  </div>{/if}
  <div class="group right" data-pins style:right={room ? `${room + past}px` : undefined}>
    <Popups id={pane.id} {open} />
    {#each right as item (item.kind + (item.id ?? ""))}
      <button class={[item.kind]} data-control data-pin={item.kind === "extension" ? item.id : undefined} {@attach item.kind === "extension" ? moved : undefined} data-bar-sites={(item.kind === "sites" && pane.focused) || undefined} data-translate={item.kind === "translate" ? pane.id : undefined} aria-label={name(item)} title={says(item)} onclick={(e) => press(item, e)} oncontextmenu={(e) => its(item, e)}>
        {#if item.kind === "extension" && icons[item.id!]?.icon}<ExtensionIcon id={item.id!} icon={icons[item.id!]!.icon!} />
        {:else if drawn[item.kind]}<BarGlyph name={drawn[item.kind]!} />
        {:else}<Icon name={glyphs[item.kind]!} size={item.kind === "translate" ? 18 : 17} line={1.3} filled={item.on} />{/if}
      </button>
    {/each}
  </div>
</header>

<style>
  header { position: relative; flex: none; height: var(--toolbarHeight); border-radius: var(--contentCornerRadius) var(--contentCornerRadius) 0 0; color: var(--barDim); transition: background-color 0.18s ease-in-out; box-shadow: inset 0 -1px var(--rule, transparent); user-select: none; }
  header.empty { color: var(--secondary); --barHover: var(--hover); }
  .group { position: absolute; top: 3px; display: flex; }
  .left { left: 2.5px; }
  .empty .left { left: 1px; }
  .right { right: 5px; }
  .room { position: absolute; top: 0; right: 0; height: 100%; }
  .room button { position: absolute; top: 3px; right: calc(var(--captionWidths) + 2px); display: grid; place-items: center; width: 32px; height: 26px; border-radius: 7px; transition: background 0.15s; }
  .group button { position: relative; display: grid; place-items: center; flex: none; width: 32px; height: 26px; border-radius: 7px; transition: background 0.15s; }
  .group .nav { width: 37px; }
  .group button:not(:disabled):hover, .room button:hover, .copy:hover { background: var(--barHover); }
  .url:hover::before { background: var(--urlHover); }
  /* [ToolbarGlyphButton.disabledAlpha] */
  .nav:disabled { opacity: 0.45; }
  .empty .nav:disabled { opacity: 0.4; }
  /* Chrome's own button, 28 px: the extension's icon is the 16 px in its middle, its badge over the foot. */
  .extension > :global(*) { margin: -1px 0; }
  .glyph { position: absolute; display: grid; }
  /* Boxes stand 4 px apart; options and close edge to edge. */
  .right button:not(.close, .options):not(:last-child) { margin-right: 4px; }
  .address { position: absolute; top: 2px; height: 28px; display: flex; color: var(--barDim); font-size: 13px; font-weight: 500; }
  .editing { align-items: center; padding: 0 7px; border-radius: 7px; background: var(--barHover); color: var(--barInk); }
  .copy { position: absolute; left: -4px; top: 2px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 7px; transition: background 0.15s; }
  /* PaneAddressButton.addressFill: 24 high in a button of 28. */
  .url { position: relative; z-index: 0; flex: 1; min-width: 0; height: 28px; padding: 0 7px; border-radius: 7px; overflow: hidden; white-space: nowrap; text-align: left; }
  .url::before { content: ""; position: absolute; z-index: -1; inset: 2px 0; border-radius: 7px; transition: background 0.15s; }
  .url.copy { display: block; width: auto; margin-left: 20px; }
  .url span { display: block; overflow: hidden; text-overflow: ellipsis; }
  b { font-weight: inherit; color: var(--barInk); }
  .placeholder { position: absolute; top: 2px; translate: -50% 0; height: 28px; font-size: 13px; font-weight: 500; color: var(--placeholder); white-space: nowrap; }
</style>
