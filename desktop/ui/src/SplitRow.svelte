<script lang="ts">
  import { t } from "./l10n";
  // SplitRowView: a split's panes side by side in one row, or its own name.
  import Favicon from "./Favicon.svelte";
  import type { Command, Row } from "./host";
  import { hand } from "./hand.svelte";
  import { tip } from "./hangs";
  import Icon from "./Icon.svelte";
  import Rename from "./Rename.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";

  let { row, selected, pinned, depth, renaming, send }: { row: Row; selected?: string; pinned: boolean; depth: number; renaming?: string; send: (c: Command) => void } = $props();
  const panes = $derived(row.children);
  const open = $derived(panes.some((p) => p.id === selected));
  const named = $derived(row.split!.named || renaming === row.id);
  // SidebarClose.split: an open Today split has an ✕ on every pane, any other one button for all of it.
  const perPane = $derived(open && !pinned && !named);
  const keeps = $derived(pinned && open);
</script>

<div class={["split", { open }]} style:margin-left="calc({depth} * var(--indent))">
  {#if named}
    <button class="named" {@attach tip(() => ({ text: renaming === row.id ? "" : row.title, at: "pointer" }))} aria-current={open ? "page" : undefined} onclick={() => send({ do: "selectTab", id: row.split!.last ?? panes[0]!.id })}>
      {#if row.split!.emoji || row.split!.symbol}<span class="emoji" data-icon="sidebar {row.id}"><SpaceIcon icon={{ emoji: row.split!.emoji ?? "", symbol: row.split!.symbol }} size={13} /></span>{:else}<span class="count" data-icon="sidebar {row.id}">{panes.length}</span>{/if}
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class="title">{row.title}</span>{/if}
    </button>
  {:else}
    {#each panes as pane, i (pane.id)}
      {#if i && !open}<i></i>{/if}
      <div class="cell" role="presentation" data-icon={i ? undefined : `sidebar ${row.id}`}>
        <button class="open" {@attach tip(() => ({ text: pane.title, at: "pointer" }))} aria-current={pane.id === selected ? "page" : undefined} onclick={() => send({ do: "selectTab", id: pane.id })}
          onauxclick={(e) => { if (e.button === 1) send({ do: "act", id: pane.id, title: "middleClick" }); }}><Favicon url={pane.url} row={pane} /><span class="title">{pane.title}</span></button>
        {#if perPane}<button class="close" aria-label={t("Close %@", pane.title)} {@attach tip(() => ({ text: t("Archive this item") }))} onclick={(e) => send(e.altKey ? { do: "act", id: pane.id, title: "separate" } : { do: "closeTab", id: pane.id })}><Icon name="close" size={14} line={1.6} /></button>{/if}
      </div>
    {/each}
  {/if}
  {#if !perPane}<button class="close row" aria-label={keeps ? t("Close and Keep Pinned") : t("Archive %@", row.title)} {@attach tip(() => ({ text: keeps ? t("Close this item") : t("Archive this item"), keys: open ? hand.closeKeys : undefined }))} onclick={() => send({ do: "act", id: row.id, title: keeps ? "close" : "archive" })}><Icon name={keeps ? "minus" : "close"} size={14} line={1.6} /></button>{/if}
</div>

<style>
  .split { display: flex; align-items: stretch; gap: 4px; flex: 1; min-width: 0; height: 100%; padding: 0 4px; }
  .cell { position: relative; display: flex; align-items: center; flex: 1; min-width: 0; margin: 4px 0; border-radius: 8px; }
  .open .cell { background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .cell .open { display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; height: 100%; padding: 0 6px; }
  i { align-self: center; flex: none; width: 1px; height: var(--favicon); margin: 0 -2.5px; background: var(--separator); }
  .title { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; text-align: left; mask-image: linear-gradient(to left, transparent, #000 16px); }
  .close { display: none; place-items: center; flex: none; width: 24px; height: 24px; margin-right: 2px; border-radius: 6px; color: var(--rowClose); }
  .close.row { align-self: center; margin: 0 2px 0 1px; }
  .cell:hover .close, .split:hover .close.row, .close:focus-visible { display: grid; }
  .close:hover { background: var(--hover); }
  .named { display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; padding-left: 6px; }
  .count, .emoji { display: grid; place-items: center; flex: none; width: var(--favicon); height: var(--favicon); font-size: 14px; }
  .count { border-radius: 3.5px; background: var(--badge); font-size: 10px; font-weight: 700; }
</style>
