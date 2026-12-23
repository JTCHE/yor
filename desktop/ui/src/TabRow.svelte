<script lang="ts" module>
  /** The row being dragged, and where it would land. */
  export const drag = $state<{ id?: string; /** The list it comes from. */ from?: string; /** A tab, with a page of its own. */ tab?: Row; /** From another program, or a page. */ outside?: boolean; /** From another window of Cra. */ far?: boolean; /** Its row is dimmed once the pointer carries its picture. */ lifted?: boolean; over?: Spot & { row: string; after: boolean }; combine?: { row: string; leading: boolean } }>({});
  let hold: ReturnType<typeof setTimeout> | undefined, resting: string | undefined;
  export const endDrag = () => { clearTimeout(hold); resting = undefined; drag.id = drag.from = drag.tab = drag.over = drag.combine = drag.outside = drag.far = drag.lifted = undefined; };
  /** The row let go over a list. */
  export function land(event: DragEvent, send: (c: Command) => void) {
    event.preventDefault();
    const { id, over, combine, outside } = drag, data = event.dataTransfer;
    endDrag();
    if (outside) {
      const got = over && data ? dropped(data) : undefined;
      if (over && got) send(got === "files" ? { do: "dropFiles", id: over.list, n: over.index } : { do: "dropLink", id: over.list, n: over.index, ...got });
      return;
    }
    if (id && combine) send({ do: "combine", id, url: combine.row, on: combine.leading });
    else if (id && over && over.row !== id) send({ do: "moveItem", id, url: over.list, n: over.index, ...(copies(event) ? { on: true } : {}) });
  }
  /** Ctrl, as everywhere on Windows and Linux, or Alt as on the Mac: a copy of the tab goes there [SidebarOptionDrop]. */
  const copies = (event: DragEvent) => event.ctrlKey || event.altKey;
  /** A drag over the sidebar that did not begin in it: a row of another window, or something from outside. */
  export function arrives(event: DragEvent, find: (id: string) => Row | undefined) {
    const data = event.dataTransfer;
    if (drag.id || drag.outside) { if (data) data.dropEffect = drag.outside || copies(event) ? "copy" : "move"; return; }
    const id = rowFrom(data);
    if (id) {
      const row = find(id);
      [drag.id, drag.far] = [id, true];
      if (row && !row.folder && !row.split) drag.tab = row;
    } else if (isOutside(data)) drag.outside = true;
  }
  /** It went on without being let go here. */
  export function departs(event: DragEvent) {
    if (!(event.currentTarget as Element).contains(event.relatedTarget as Node | null) && (drag.far || drag.outside)) endDrag();
  }
  /** Over what follows the last row, or the line: the end of that list. */
  export function overEnd(event: DragEvent, list: string, row: string, count: number) {
    if (!drag.id && (!drag.outside || row === "favorites")) return;
    event.preventDefault();
    event.stopPropagation();
    drag.over = { list, index: count, row, after: true };
  }
</script>
<script lang="ts">
  import { t } from "./l10n";
  import { dropped, isOutside, markRow, onMiddle, rowFrom, splitHold, spot, type Spot } from "./drop";
  import AgentFace from "./AgentFace.svelte";
  import { marks as atWork } from "./agentPages.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import Favicon from "./Favicon.svelte";
  import { clickFolder, clickTab, hand } from "./hand.svelte";
  import FolderGlyph from "./FolderGlyph.svelte";
  import type { Command, Row } from "./host";
  import { tip } from "./hangs";
  import CloseMark from "./CloseMark.svelte";
  import Icon from "./Icon.svelte";
  import LiveAccessory from "./LiveAccessory.svelte";
  import { bounce, line, place } from "./motion";
  import Rename from "./Rename.svelte";
  import SoundMark from "./SoundMark.svelte";
  import SplitRow from "./SplitRow.svelte";
  import Self from "./TabRow.svelte";

  let { row, selected, pinned, list, index, renaming, ring, send, menu, depth = 0, live = false, peeked = false, level = 0 }: {
    row: Row; selected?: string; pinned: boolean; list: string; index: number; renaming?: string; ring?: string;
    send: (c: Command) => void; menu: (e: MouseEvent, row: Row, pinned: boolean) => void; depth?: number;
    /** In a live folder, which fills itself: nothing goes in from outside, and its tabs make no split. */ live?: boolean;
    /** In sight under a closed folder. */ peeked?: boolean; /** Cards deep. */ level?: number;
  } = $props();
  /** [SidebarRowView.fillLeading] a row in a folder starts after its indent, so the strip beside it stays empty. */
  const lead = $derived(depth ? `calc(${depth} * var(--indent))` : undefined);
  const mark = $derived(drag.over?.row === row.id && drag.id !== row.id ? (drag.over.into ? "into" : drag.over.after ? "after" : "before") : undefined);

  const picked = $derived(hand.picks.includes(row.id));
  const dim = $derived(drag.lifted && (drag.id === row.id || (picked && hand.picks.includes(drag.id!))));
  const open = $derived(row.id === selected || !!row.split && row.children.some((c) => c.id === selected));
  // SidebarClose.tab: a pinned tab keeps its place while it is open, away from its page or in sight under a closed folder.
  const keeps = $derived(pinned && (open || row.away === true || peeked));
  // TabGroupCards.header.
  const cards = $derived(hand.cards && !row.live);
  const ends = $derived(row.folder && !row.live && (!!row.kind || cards && !pinned));
  const boxed = $derived(hand.cards && row.expanded);
  const look = $derived({ selected: open && (picked || !hand.picks.length), picked: picked && !open, tinted: !row.folder && row.tint });

  // [PinnedIconClick] a pinned tab away from its page: its icon takes it back.
  const away = $derived(pinned && !!row.away && !row.folder && !row.split && renaming !== row.id);
  let onIcon = $state(false), ctrl = $state(false), went = false;
  const over36 = $derived(onIcon && away);
  const under = $derived(over36 ? (ctrl ? t("Separate From Pinned Tab") : t("Back to Pinned URL")) : row.subtitle);
  const sounds = $derived((row.audible || row.muted) && renaming !== row.id);
  const trails = $derived(row.unread && row.id !== selected || atWork.faces.has(row.id));
  function points(event: PointerEvent) {
    if (!away) return;
    onIcon = event.clientX - (event.currentTarget as HTMLElement).getBoundingClientRect().x < 36;
    ctrl = event.ctrlKey;
  }
  $effect(() => {
    if (!over36) return;
    const keys = (e: KeyboardEvent) => (ctrl = e.ctrlKey);
    addEventListener("keydown", keys);
    addEventListener("keyup", keys);
    return () => { removeEventListener("keydown", keys); removeEventListener("keyup", keys); };
  });
  function clicked(event: MouseEvent) {
    if (event.detail >= 2 && went) { went = false; return; }
    went = over36;
    if (!over36) return clickTab(event, row, open, send);
    onIcon = false;
    send({ do: "act", id: row.id, title: event.ctrlKey ? "separatePinned" : "backToPinned" });
  }
  function closes(event: MouseEvent) {
    if (keeps) bounce((event.currentTarget as HTMLElement).closest<HTMLElement>(".row")!);
    send(pinned && !keeps ? { do: "act", id: row.id, title: "archive" } : { do: "closeTab", id: row.id });
  }

  function over(event: DragEvent) {
    if (!drag.id && !drag.outside) return;
    event.stopPropagation();
    if (live && drag.from !== list) return nowhere();
    const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
    const share = (event.clientY - box.y) / box.height, leading = event.clientX < box.x + box.width / 2;
    // A link goes between tabs, or in a folder.
    if (drag.outside && !row.folder && onMiddle(share)) return nowhere();
    event.preventDefault();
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
    const at = spot(list, index, share, row.folder ? row.id : undefined, row.expanded);
    drag.over = at.list === row.id && row.live ? undefined : { ...at, row: row.id, after: share >= 0.5 };
  }
  function nowhere() {
    clearTimeout(hold);
    resting = undefined;
    drag.over = drag.combine = undefined;
  }
  function start(event: DragEvent) {
    drag.id = row.id;
    drag.from = list;
    // After the picture is taken: Chromium draws it from the row as it is when this returns.
    setTimeout(() => { if (drag.id === row.id) drag.lifted = true; });
    if (!row.folder && !row.split) drag.tab = row;
    const data = event.dataTransfer;
    if (!data) return;
    markRow(data, row.id);
    if (row.url) data.setData("text/uri-list", row.url);
    data.effectAllowed = "copyMove";
  }
  /** [TabTearOff] a tab let go where nothing took it: the shell knows whether that is outside its windows. */
  function ended(event: DragEvent) {
    const tab = drag.tab?.id === row.id;
    endDrag();
    // Some Wayland desktops don't say where: it stays.
    if (tab && event.dataTransfer?.dropEffect === "none" && (event.screenX || event.screenY)) send({ do: "tearOff", id: row.id, x: event.screenX, y: event.screenY });
  }
</script>

{#snippet folder()}
  <div transition:place class={["row", "folder", mark, { faded: row.faded, dim, ringed: ring === row.id, picked, cards: hand.cards, coloured: hand.cards && !row.expanded && row.tint && row.tint.id !== "neutral" }]} style:--box={row.tint?.box} style:margin-left={lead} role="presentation" draggable="true" ondragstart={start} ondragend={endDrag}
    ondragover={over} oncontextmenu={(e) => menu(e, row, pinned)}>
    <button class="open" style:color={row.tint?.title} aria-expanded={row.expanded === true} onclick={(e) => clickFolder(e, row, send)}
      {@attach tip(() => ({ text: "", folder: !row.expanded && renaming !== row.id && row.count ? row.id : undefined }))}>
      {#if row.look?.logo?.empty}<svg class="slot" data-icon="sidebar {row.id}" width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.200" stroke-dasharray="2.600 2" stroke-linecap="round" aria-hidden="true"><rect x="2" y="2" width="12" height="12" rx="2.800" /></svg>
      {:else if row.look?.logo}<Favicon url={row.look.logo.url} row={{ ...row.look.logo, id: row.look.logo.id ?? row.id }} of={row.id} />
      {:else if row.kind !== "tabs" || hand.cards}<FolderGlyph {row} />{/if}
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class={["title", { header: row.kind === "tabs" && !hand.cards }]}>{row.title}</span>{#if hand.cards}<span class={["turn", { shut: !row.expanded }]}><Icon name="chevron" size={11} line={1.8} /></span>{/if}{/if}
    </button>
    {#if row.live && renaming !== row.id}<LiveAccessory {row} {send} />
    {:else if ends}{#if row.kind === "tabs"}<button class="close wide" aria-label={hand.cards ? t("Create Group") : t("Create Folder")} onclick={() => send({ do: "act", id: row.id, title: "createFolder" })}><Icon name="folderPlus" /></button>{/if}<button class="close wide" aria-label={t("Close tab group")} {@attach tip(() => ({ text: t("Close tab group") }))} onclick={() => send({ do: "act", id: row.id, title: "closeTabs" })}><CloseMark /></button>
    {:else if !row.expanded && !row.live && !hand.cards && row.peeked?.length}<button class="close sight" aria-label={t("Close This Folder")} {@attach tip(() => ({ text: t("Close This Folder") }))} onclick={() => send({ do: "act", id: row.id, title: "closeInSight" })}><CloseMark minus /></button>
    {:else if !row.expanded && !row.live && !hand.cards && row.count}<span class="tabs">{row.count}</span>{/if}
    {#if mark === "into"}<span class="drop"><b><SpaceIcon icon={{ emoji: "", symbol: "folder" }} size={10} />{t("Move to Folder")}</b></span>{/if}
  </div>
  {#if row.expanded}
    <div in:place={{ as: "open" }} out:place={{ as: "close" }}>
      {#if row.live?.status}<button class={["status", { opens: row.live.status.url }]} style:padding-left="calc(var(--rowLeading) + {depth + 1} * var(--indent) + var(--favicon) + 11px)"
        style:--in="calc({depth + 1} * var(--indent))" tabindex={row.live.status.url ? 0 : -1} onclick={() => { if (row.live?.status?.url) send({ do: "liveFolder", id: row.id, title: "status" }); }}><span>{row.live.status.text}</span></button>{/if}
      {#each row.children as child, i (child.id)}
        <Self row={child} {selected} {pinned} list={row.id} index={i} {renaming} {ring} {send} {menu} depth={row.kind === "tabs" && !hand.cards ? depth : depth + 1} live={!!row.live} level={level + 1} />
      {/each}
    </div>
  {:else}
    <!-- FolderPeek: a closed folder keeps the open tab in sight, one level in. -->
    {#each row.peeked ?? [] as p (p.row.id)}<Self row={p.row} {selected} {pinned} list={p.list} index={p.index} {renaming} {ring} {send} {menu} depth={depth + 1} live={!!row.live} peeked {level} />{/each}
  {/if}
{/snippet}

{#if row.folder}
  <!-- [SidebarFolderCards] -->
  {#if boxed}<div class="card" style:--box={row.tint?.box} style:--boxCorner={level > 1 ? "var(--cardDeepCorner)" : level ? "var(--cardInnerCorner)" : "var(--cardCorner)"} style:--level={level} style:--depth={depth}>{@render folder()}</div>{:else}{@render folder()}{/if}
{:else if drag.combine?.row === row.id && drag.tab}
  <!-- CombineDropPreview: the two side by side, the dragged one in a dashed box. -->
  <div class={["row", "combine", { leading: drag.combine.leading }]} style:margin-left={lead} role="presentation" ondragover={over}>
    {#each [row, drag.tab] as half, i (half.id)}<div class={["half", { dashed: i }]}><Favicon url={(half.split ? half.children[0] : half)?.url} /><span class="title">{half.title}</span></div>{/each}
  </div>
{:else if row.split}
  <div transition:place class={["row", "split", look, { dim, ringed: ring === row.id }, mark]} style:margin-left={lead} role="presentation" draggable="true" ondragstart={start}
    ondragend={endDrag} ondragover={over} oncontextmenu={(e) => menu(e, row, pinned)}>
    {#if look.selected}<i class="lit"></i>{/if}
    <SplitRow {row} {selected} {pinned} {renaming} {send} />
  </div>
{:else}
  <div transition:place class={["row", look, { dim, ringed: ring === row.id, faded: row.faded, shared: row.shared, away, over: over36, trails }, mark, atWork.faces.has(row.id) && atWork.mark && `agent-${atWork.mark}`]} style:--tint={row.folder ? undefined : row.tint?.box} style:margin-left={lead} role="presentation" onpointermove={points} onpointerleave={() => (onIcon = false)} draggable="true" ondragstart={start}
    ondragend={ended} ondragover={over} oncontextmenu={(e) => menu(e, row, pinned)} {@attach tip(() => (row.previews && row.id !== selected && renaming !== row.id ? { text: "", site: row.id } : { text: renaming === row.id ? "" : row.title, at: "pointer", tab: row, pinned }))}>
    {#if look.selected}<i class="lit"></i>{/if}
    {#if away}<i class="region"></i>{/if}
    <!-- [RecordingDot] 7 px where the icon starts, which goes 14 px on. -->
    {#if row.container}<i class="container" style:background={row.container.color}></i>{/if}
    {#if row.recording}<i class="recording" {@attach tip(() => ({ text: t("This tab is using your camera or microphone") }))}></i>{/if}
    <button class="open" style:padding-left={row.recording ? "calc(var(--rowLeading) + 14px)" : undefined} aria-current={row.id === selected ? "page" : undefined} onclick={clicked}
      onauxclick={(e) => { if (e.button === 1) send({ do: "act", id: row.id, title: "middleClick" }); }}>
      {#if over36 && !ctrl && row.home}<Favicon url={row.home} row={{ id: row.id, icon: row.icon, inked: row.inked, profile: row.profile }} />{:else}<Favicon url={row.url} {row} />{/if}
      <!-- [SidebarSlashView] -->
      {#if away}<svg class="slash" width="4" height="15" viewBox="0 0 4 15" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M3 1 1 14" /></svg>{/if}
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class={["lines", { sounds }]}><span class="title">{row.title}</span>{#if under}<small transition:line>{under}</small>{/if}</span>{/if}
    </button>
    {#if sounds}
      <button class="sound" style:left={`calc(var(--rowLeading) + var(--favicon) + ${(row.recording ? 14 : 0) + (away ? 13 : 10) - 3.25}px)`} aria-label={row.muted ? t("Unmute") : t("Mute")} {@attach tip(() => ({ text: row.muted ? t("Unmute Tab") : t("Mute Tab") }))} onclick={() => send({ do: "act", id: row.id, title: "mute" })}><SoundMark muted={row.muted} /></button>
    {/if}
    {#if row.instead && !row.shared && renaming !== row.id}<button class="close instead" aria-label={t("Share this tab instead")} {@attach tip(() => ({ text: t("Share this tab instead") }))} onclick={() => send({ do: "shareInstead", id: row.id })}>
      <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.400" stroke-linejoin="round" aria-hidden="true"><path d="M6 12.500H2.700A1.500 1.500 0 0 1 1.200 11V4.200a1.500 1.500 0 0 1 1.500-1.500h10.600a1.500 1.500 0 0 1 1.500 1.500v2" /><path fill="currentColor" stroke="none" d="M3.200 4.700h7.300v3a3.600 3.600 0 0 0-2.200 2.800H3.200ZM11.700 6.700a1.900 1.900 0 1 1 0 3.800 1.900 1.900 0 0 1 0-3.800ZM8.200 14.300c0-2 1.500-3.100 3.500-3.100s3.500 1.100 3.500 3.100Z" /></svg></button>{/if}
    {#if row.unread && row.id !== selected}<i class="dot"></i>{/if}
    {#if atWork.faces.has(row.id)}<span class="agent" role="img" aria-label={t("Agent working")} {@attach tip(() => ({ text: t("An agent is working in this tab") }))}><AgentFace side={16} eyes="var(--agentEyes)" /></span>{/if}
    <button class="close" aria-label={`${keeps ? t("Close and Keep Pinned") : t("Close")} ${row.title}`} {@attach tip(() => ({ text: keeps ? t("Close and Keep Pinned") : t("Archive this tab"), keys: row.id === selected ? hand.closeKeys : undefined }))} onclick={closes}><CloseMark minus={keeps} /></button>
  </div>
{/if}

<style>
  /* The row is 40 high; its fill stays rowFillInset in from the top and bottom, as SidebarRowViews draws it. */
  .row { position: relative; display: flex; align-items: center; height: var(--rowHeight); margin-bottom: var(--rowSpacing);
         border: solid transparent; border-width: var(--rowFillInset) 0; border-radius: calc(var(--tabFillCorner) + var(--rowFillInset)) / calc(var(--tabFillCorner) + var(--rowFillInset)); background-clip: padding-box;
         transition: scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  /* [SidebarRowPress] */
  .row:active { scale: 0.992; }
  /* [containerBar] 3 wide at the fill's start, half its height. */
  .container { position: absolute; left: 3px; top: 25%; width: 3px; height: 50%; border-radius: 1.5px; pointer-events: none; }
  .row:hover { background-color: var(--hover); }
  .selected, .selected:hover { background-color: var(--selected); }
  /* [SidebarRowShadow] on a light theme the open row is lifted. [SelectedTabLook] a hairline that fades from top to bottom, and a glow round it. */
  .lit { position: absolute; inset: 0; border-radius: var(--tabFillCorner); box-shadow: var(--lit, var(--lift)); pointer-events: none; }
  .lit::before { content: ""; position: absolute; inset: 0; padding: 0.5px; border-radius: inherit; background: linear-gradient(var(--litTop, transparent), var(--litBottom, transparent)); mask: linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0); }
  /* [UnloadedTabFade.opacity] */
  .faded > .open > :global(*) { opacity: 0.5; }
  /* Its own colour, at Dia's strengths [TabRowView.baseFill]. */
  .tinted { background-color: color-mix(in srgb, var(--tint) 20%, transparent); }
  .tinted:hover { background-color: color-mix(in srgb, var(--tint) 32%, transparent); }
  .tinted.selected, .tinted.selected:hover { background-color: color-mix(in srgb, var(--tint) 30%, var(--selected)); }
  .picked, .picked:hover { background-color: var(--picked); }
  .card { --pad: 4px; position: relative; margin: 0 0 6px; padding: var(--pad) var(--pad) 3px; }
  .card::before { content: ""; position: absolute; inset: 0 0 0 calc(min(var(--level), 1) * var(--indent)); border-radius: var(--boxCorner); background: var(--box); box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--boxEdge) 10%, transparent); pointer-events: none; }
  .cards .title { flex: 0 1 auto; padding-right: 16px; font-weight: 600; }
  .cards:hover, .coloured { background-color: var(--box); }
  .card > .cards:hover { background-color: transparent; }
  .turn { display: grid; flex: 1; justify-items: start; margin-left: calc(-10px - var(--tabTitleGap)); opacity: 0.7; }
  .turn.shut > :global(*) { rotate: -90deg; }
  .title.header { font-size: 13px; font-weight: 600; color: var(--sectionTitle); }
  .tabs { display: none; flex: none; margin-right: 8px; font-size: 11px; font-weight: 500; color: var(--tertiary); }
  .row:hover .tabs { display: block; }
  .open { display: flex; align-items: center; gap: var(--tabTitleGap); flex: 1; min-width: 0; height: 100%; padding: 0 21px 0 var(--rowLeading); }
  /* [TabRowTrailing] 21 to the row's end, or 15 to its first button, dot or face. */
  .row:hover > .open, .trails > .open, .row:has(> .close:focus-visible) > .open { padding-right: 15px; }
  .title { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  /* [FolderRowView] */
  .folder > .open { gap: 11px; padding-right: 19px; font-weight: 500; }
  .folder:hover > .open { padding-right: 19px; }
  .folder:hover > .open:not(:last-child) { padding-right: 30px; }
  .lines { display: flex; flex-direction: column; flex: 1; min-width: 0; text-align: left; }
  .lines .title { flex: none; }
  .lines.sounds { margin-left: 25.5px; }
  small { overflow: hidden; text-overflow: ellipsis; flex: none; font-size: 11px; line-height: 14px; font-weight: 400; white-space: nowrap; color: var(--tertiary); }
  /* 4 pt after the icon and 5 before the name; gone while the pointer is on the icon, and on the row unless it is the open one. */
  .slash { flex: none; margin: 0 calc(5px - var(--tabTitleGap)) 0 calc(4px - var(--tabTitleGap)); color: light-dark(rgb(0 0 0 / 0.3), rgb(255 255 255 / 0.3)); }
  .over .slash, .away:not(.selected):hover .slash { visibility: hidden; }
  /* [TabCellView.BackgroundRegion] its icon's square, or the rest of the row. */
  .away:not(.selected, .picked, .tinted):hover { background-color: transparent; }
  .away.tinted:not(.selected, .picked):hover { background-color: color-mix(in srgb, var(--tint) 20%, transparent); }
  .region { position: absolute; inset: 0 0 0 30px; display: none; border-radius: var(--tabFillCorner); background: var(--hover); pointer-events: none; }
  .away:not(.selected, .picked):hover .region, .over .region { display: block; }
  .over .region { right: auto; left: 0; width: 36px; }
  .over.selected .region { border-radius: var(--tabFillCorner) 0 0 var(--tabFillCorner); }
  /* [LiveStatusRowView] three lines of 12 pt at most, 8 over and under. */
  .status { position: relative; display: block; width: 100%; padding: 8px 10px 8px 0; font-size: 12px; line-height: 15px; text-align: left; color: var(--tertiary); cursor: default; }
  .status span { position: relative; display: -webkit-box; overflow: hidden; -webkit-box-orient: vertical; -webkit-line-clamp: 3; line-clamp: 3; }
  .status.opens:hover { color: var(--secondary); }
  .status.opens:hover::before { content: ""; position: absolute; inset: var(--rowFillInset) 0 var(--rowFillInset) var(--in); border-radius: var(--tabFillCorner); background: var(--hover); }
  /* [TabRowView.unreadDot] in the middle of where the close button shows. */
  .dot { flex: none; width: 6px; height: 6px; margin-right: 15px; border-radius: 50%; background: var(--ink); opacity: 0.55; pointer-events: none; }
  .row:hover .dot, .row:hover .agent, .over:hover > .close { display: none; }
  .sound, .close { display: grid; place-items: center; flex: none; width: 24px; height: 24px; margin-right: 6px; border-radius: 7px; color: var(--rowGlyph); transition: background 0.1s; }
  .sound { position: absolute; top: calc(50% - 12px); margin: 0; }
  .close { display: none; color: var(--rowClose); }
  .close.wide { width: 26px; height: 26px; margin-right: 4px; }
  .close.sight { margin-right: 5px; }
  .row:hover > .close, .close:focus-visible { display: grid; }
  .instead { margin-right: 0; }
  /* [TabSharing.ringWidth] */
  .shared::after { content: ""; position: absolute; inset: 0; border: 2px solid light-dark(#ffcc00, #ffd60a); border-radius: var(--tabFillCorner); pointer-events: none; }
  .close:hover, .sound:hover { background: var(--hover); }
  /* SidebarListMetrics: Arc's insertion line, a ring 2 px before the icon and a line that ends 3 px in. */
  .before::before, .after::after { content: ""; position: absolute; z-index: 1; left: calc(var(--rowLeading) - 2px); right: 3px; height: 8px; pointer-events: none; opacity: 0.92;
    background: radial-gradient(circle at 4px 4px, transparent 1.75px, var(--ink) 2.25px, var(--ink) 3.75px, transparent 4.25px) 0 0 / 8px 8px no-repeat, linear-gradient(var(--ink), var(--ink)) 8px 3px / calc(100% - 8px) 2px no-repeat; }
  .before::before { top: calc(-4px - var(--rowSpacing) / 2); }
  .after::after { bottom: calc(-4px - var(--rowSpacing) / 2); }
  .dim > :global(*) { opacity: 0.4; }
  .combine, .combine:hover { gap: 1px; padding: 0; background-color: var(--selected); box-shadow: inset 0 0 0 1.5px color-mix(in srgb, var(--ink) 35%, transparent), 0 2px 6px rgb(0 0 0 / 0.1); border-width: 0; border-radius: 12px; animation: grow 0.34s cubic-bezier(0.34, 1.36, 0.64, 1); }
  .agent { flex: none; display: grid; place-items: center; width: 16px; height: 16px; margin-right: 10px; color: light-dark(#1c1c1f, #fff); --agentEyes: light-dark(#fff, #1c1c1f); }
  .agent-glow { border-radius: 10px; animation: agent 2.4s ease-in-out infinite alternate; }
  @keyframes agent { from { box-shadow: 0 0 0 1px rgb(134 95 239 / 0.6), -3px 0 6px rgb(65 96 255 / 0.45), 3px 0 6px rgb(240 167 117 / 0.45); } to { box-shadow: 0 0 0 1px rgb(134 95 239), -4px 0 12px rgb(65 96 255 / 0.75), 4px 0 12px rgb(240 167 117 / 0.75); } }
  /* Dia's gradient, and its shimmer across. */
  .agent-tint::before { content: ""; position: absolute; inset: 0; border-radius: inherit; pointer-events: none; opacity: 0.32; background: linear-gradient(90deg, transparent 40%, rgb(255 255 255 / 0.7) 50%, transparent 60%) 0 0 / 250% 100%, linear-gradient(90deg, #fff, #fffade, #f0a775, #a869a3, #865fef, #4160ff); animation: shimmer 2.2s ease-in-out infinite; }
  @keyframes shimmer { from { background-position: 120% 0, 0 0; } to { background-position: -20% 0, 0 0; } }
  @media (prefers-reduced-motion: reduce) { .agent-glow, .agent-tint::before { animation: none; } .agent-glow { box-shadow: 0 0 0 1px rgb(134 95 239 / 0.8), 0 0 9px rgb(134 95 239 / 0.6); } }
  .recording { position: absolute; z-index: 1; left: var(--rowLeading); top: calc(50% - 3.5px); width: 7px; height: 7px; border-radius: 50%; background: var(--red); --red: light-dark(#ff3b30, #ff453a); animation: record 0.75s ease-in-out infinite alternate; }
  @keyframes record { to { background: color-mix(in srgb, #fff 35%, var(--red)); } }
  @media (prefers-reduced-motion: reduce) { .recording { animation: none; } }
  .combine.leading { flex-direction: row-reverse; }
  .half { position: relative; display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; height: 100%; padding: 0 14px 0 10px; animation: open 0.34s cubic-bezier(0.34, 1.36, 0.64, 1); }
  .dashed::before { content: ""; position: absolute; inset: 4px; border: 1.25px dashed color-mix(in srgb, var(--ink) 45%, transparent); border-radius: 9px; background: var(--hover); z-index: -1; }
  @keyframes grow { from { scale: 0.97; } }
  @keyframes open { from { flex-grow: 0.001; opacity: 0; } }
  /* DropBadgeView: what a folder does with the row over it. */
  .drop { position: absolute; inset: 0; box-sizing: border-box; border: 1.5px solid color-mix(in srgb, var(--ink) 30%, transparent); border-radius: inherit; pointer-events: none; }
  .drop b { position: absolute; right: 6.5px; top: calc(50% - 11px); display: flex; align-items: center; gap: 4px; height: 22px; padding: 0 8px; border-radius: 11px; background: light-dark(rgb(255 255 255 / 0.9), rgb(255 255 255 / 0.14)); box-shadow: 0 1px 2px rgb(0 0 0 / 0.08); font-size: 11px; font-weight: 600; white-space: nowrap; }
</style>
