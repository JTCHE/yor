<!-- [FolderPreviewController] a closed folder's tabs beside it, the last used first, under a field that has the keys. -->
<script lang="ts">
  import { untrack } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import Favicon from "./Favicon.svelte";
  import { cardTop, measures, under } from "./hangs";
  import type { Command, Row, ShellState } from "./host";
  import Icon from "./Icon.svelte";
  import { lookup, t } from "./l10n";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { preview, enabled, off, rows, x, right, height, cover, send, open }: {
    preview: ShellState["folderPreview"]; enabled: boolean; /** Something else is open, or a row is dragged. */ off: boolean; rows: (id: string) => Row | undefined;
    /** The sidebar's edge over the page. */ x: number; /** It is on the right: the card ends there. */ right?: boolean; height: number; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  const { folder: m, folderMs: ms, folderTones: tones } = measures;
  let hovered: Element | undefined, showing: ReturnType<typeof setTimeout> | undefined, closing: ReturnType<typeof setTimeout> | undefined;
  /** Typed in, stepped through or with its menu open: it stays when the pointer leaves. */
  let stays = false, still = false, mid = $state(0), typed = $state(""), chosen = $state(0);
  let list = $state<HTMLElement>();

  function close(keys = true) {
    clearTimeout(showing); clearTimeout(closing);
    stays = false;
    if (preview) send({ do: "folderPreview", title: "close", ...(keys ? {} : { on: false }) });
  }
  const leave = () => { clearTimeout(closing); if (preview && !stays) closing = setTimeout(close, ms.grace); };
  function over(node?: Element) {
    clearTimeout(showing);
    const id = node && under(node, (t) => !!t.folder)?.tip.folder;
    if (id && id === preview?.id) return clearTimeout(closing);
    leave();
    if (!node || !enabled || off) return;
    showing = setTimeout(() => {
      const hit = under(node, (t) => !!t.folder);
      if (!node.isConnected || !hit?.tip.folder || off) return;
      const box = node.getBoundingClientRect();
      clearTimeout(closing);
      [mid, typed, chosen, stays, still] = [box.y + box.height / 2, "", 0, false, false];
      send({ do: "folderPreview", title: "open", id: hit.tip.folder, on: !document.hasFocus() });
    }, ms.show);
  }
  function move(event: PointerEvent) {
    if (event.pointerType === "touch" || (event.target as Element).closest?.(".folderPreview, .menu, .veil")) return;
    const node = event.buttons ? undefined : under(event.target, (t) => !!t.folder)?.node;
    if (node === hovered) return;
    hovered = node;
    over(node);
  }
  $effect(() => { if (off) untrack(() => { still = true; close(false); }); });
  $effect(() => () => { clearTimeout(showing); clearTimeout(closing); });

  type Listed = { id: string; opens: string; age: string; panes: Row[]; titles: string[]; name?: string; tip: string };
  const all = $derived((preview?.tabs ?? []).flatMap(({ id, age, split }): Listed[] => {
    const panes = (split?.panes ?? [id]).flatMap((p) => rows(p) ?? []), title = panes[0]?.title;
    return title === undefined ? [] : [split ? { id, age, panes, opens: split.opens, titles: split.titles, name: split.name, tip: split.tip } : { id, age, panes, opens: id, titles: [title], tip: title }];
  }));
  const shown = $derived.by(() => {
    const words = typed.toLowerCase().split(" ").filter(Boolean);
    // [FolderPreviewEntry.matches]
    return all.filter(({ name, panes }) => { const hay = [name ?? "", ...panes.flatMap((p) => [p.title, p.url ?? ""])].join(" ").toLowerCase(); return words.every((w) => hay.includes(w)); });
  });
  const count = $derived(shown.length + (preview?.adds ? 1 : 0));
  const lit = $derived(Math.max(0, Math.min(chosen, count - 1)));
  const pick = (id: string) => { close(false); send({ do: "selectTab", id }); };
  const add = () => { const id = preview!.id; close(false); send({ do: "act", id, title: "newTabInGroup" }); };
  function key(event: KeyboardEvent) {
    const by = event.key === "ArrowDown" ? 1 : event.key === "ArrowUp" ? -1 : 0;
    if (!by && event.key !== "Enter" && event.key !== "Escape") return;
    event.preventDefault(); event.stopPropagation();
    if (event.key === "Escape") return close();
    if (event.key === "Enter") { const row = shown[lit]; if (row) pick(row.opens); else if (preview!.adds) add(); return; }
    if (!count) return;
    stays = true;
    // [FolderPreviewRows.step] Round from either end.
    chosen = (lit + by + count) % count;
    list?.children[chosen]?.scrollIntoView?.({ block: "nearest" });
  }
  function menu(event: MouseEvent, row: Listed) {
    event.preventDefault(); event.stopPropagation();
    stays = true;
    const act = (title: string): Command => ({ do: "act", id: row.id, title });
    const several = row.panes.length > 1;
    open(several ? [{ title: t("Copy Links"), run: { do: "folderPreview", title: "copyLinks", id: row.id } }, { title: t("Duplicate"), run: { do: "folderPreview", title: "duplicate", id: row.id } }, "line", { title: lookup("Archive action", "Archive"), run: act("archive") }]
      : [{ title: t("Copy Link"), run: act("copyLink") }, { title: t("Open in Split View"), pick: () => close(false), run: act("openInSplit") },
      { title: t("Duplicate"), run: { do: "folderPreview", title: "duplicate", id: row.id } }, "line", { title: lookup("Archive action", "Archive"), run: act("archive") }], event.clientX, event.clientY);
  }
  const focus = (node: HTMLElement) => { node.focus(); };
  const top = $derived(preview ? cardTop(mid, preview.height, height) : 0);
  // From the middle of the edge beside the sidebar.
  const grow = (_: Element) => ({ duration: moves() ? ms.motion : 0, css: (t: number) => `opacity: ${t}; scale: ${m.scale + (1 - m.scale) * t}` });
  const shrink = (_: Element) => () => ({ duration: moves() && !still ? ms.motion : 0, css: (t: number) => `opacity: ${t}; scale: ${m.scale + (1 - m.scale) * t}` });
</script>

<svelte:window onpointermove={move} onpointerdowncapture={(e) => { clearTimeout(showing); if (!(e.target as Element).closest?.(".folderPreview, .menu, .veil")) close(); }} ondragstartcapture={() => close()} onblur={() => close(false)} />
<svelte:document onpointerleave={() => { hovered = undefined; over(); }} />

{#if preview}{#key preview.id}
  <div class={["room", { right }]} style:left={right ? undefined : `${x + m.gap - 24}px`} style:right={right ? `calc(100% - ${x - m.gap + 24}px)` : undefined} style:top="{top - 24}px" {@attach cover(top, x, preview.height)}>
    <div class="folderPreview" role="dialog" tabindex="-1" aria-label={preview.title} in:grow|global out:shrink|global onpointerenter={() => clearTimeout(closing)} onpointerleave={() => { hovered = undefined; leave(); }}
      style:width="{m.width}px" style:height="{preview.height}px" style:border-radius="{m.corner}px" style:background={tones.fill} style:color={tones.title} style:--edge={tones.edge} style:--highlight={tones.highlight} style:--second={tones.secondary} style:--rowOver={tones.row} style:--line={tones.line}>
      <label style:height="{m.search}px" style:padding-left="{m.icon - 8}px"><span class="second"><Icon name="search" size={14} line={1.8} /></span>
        <input placeholder={t("Search %@…", preview.title)} aria-label={t("Search %@…", preview.title)} bind:value={typed} oninput={() => { stays = true; chosen = 0; list?.scrollTo?.(0, 0); }} onkeydown={key} {@attach focus} /></label>
      <div class="list" bind:this={list} style:padding-top="{m.inset}px" style:--pitch="{m.pitch}px" style:--row="{m.row}px" style:--rowCorner="{m.rowCorner}px" style:--side="{m.side}px" style:--text="{m.text}px">
        {#each shown as row, i (row.id)}
          <button class={["tab", { lit: i === lit }]} title={row.tip} onclick={() => pick(row.opens)} oncontextmenu={(e) => menu(e, row)}>{#each row.panes as pane (pane.id)}<i><Favicon url={pane.url} row={pane} /></i>{/each}<span class="words"><span class="titles">{#each row.titles as title, n (n)}{#if n}<u></u>{/if}<b>{title}</b>{/each}</span><small>{row.age}</small></span>{#if row.panes.some((p) => p.unread)}<em></em>{/if}</button>
        {/each}
        {#if preview.adds}<button class={["tab", { lit: lit === shown.length }]} onclick={add}><i class="second"><Icon name="plus" size={14} line={1.8} /></i><span class="words"><b>{t("New Tab")}</b></span></button>{/if}
        {#if !shown.length}<p>{t("No tabs matching that search 🤔")}</p>{/if}
      </div>
    </div>
  </div>
{/key}{/if}

<style>
  .room { position: absolute; z-index: 19; padding: 24px; pointer-events: none; }
  .folderPreview { display: flex; flex-direction: column; box-sizing: border-box; margin: 0; overflow: hidden; outline: 0; transform-origin: 0 50%; pointer-events: auto; box-shadow: inset 0 0 0 0.5px var(--edge), inset 0 0 0 1px var(--highlight), 0 4px 20px rgb(0 0 0 / 0.32); font-size: 13px; }
  .right .folderPreview { transform-origin: 100% 50%; }
  label { display: flex; flex: none; align-items: center; gap: 0; border-bottom: 1px solid var(--line); }
  .second { display: grid; place-items: center; width: 16px; height: 16px; margin-right: 8px; color: var(--second); }
  input { flex: 1; min-width: 0; margin-right: 12px; padding: 0; border: 0; outline: 0; font: inherit; color: inherit; background: none; }
  input::placeholder { color: var(--second); opacity: 1; }
  .list { flex: 1; overflow-y: auto; }
  .tab { display: flex; align-items: center; width: calc(100% - 2 * var(--side)); height: var(--row); margin: 0 var(--side) calc(var(--pitch) - var(--row)); padding: 0 10px 0 8px; border-radius: var(--rowCorner); text-align: left; scroll-margin: var(--side); --iconSide: 16px; }
  .tab.lit, .tab:hover { background: var(--rowOver); }
  .tab i { display: grid; flex: none; place-items: center; width: 16px; height: 16px; margin-right: 8px; font-style: normal; }
  /* iconPitch */
  .tab i + i { margin-left: -4px; }
  /* [FolderPreviewEntry.widths] A short one its own width, the rest an even share; a hairline in the gap. */
  .titles { display: flex; }
  .titles b { flex: 1 1 0; max-width: max-content; }
  .titles u { flex: none; width: 1px; height: 12px; margin: 2px 6px; background: var(--line); }
  .words { display: flex; flex: 1; flex-direction: column; min-width: 0; }
  b { overflow: hidden; font-weight: 400; line-height: 16px; text-overflow: ellipsis; white-space: nowrap; }
  small { font-size: 11px; line-height: 14px; color: var(--second); }
  em { flex: none; width: 6px; height: 6px; margin-left: 8px; border-radius: 50%; background: currentColor; }
  p { width: 192px; margin: 32px auto; text-align: center; color: var(--second); }
</style>
