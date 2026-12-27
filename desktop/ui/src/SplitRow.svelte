<script lang="ts">
  import { t } from "./l10n";
  // SplitRowView: a split's panes side by side in one row, or its own name.
  import Favicon from "./Favicon.svelte";
  import type { Command, Row } from "./host";
  import { hand } from "./hand.svelte";
  import { tip } from "./hangs";
  import CloseMark from "./CloseMark.svelte";
  import { bounce } from "./motion";
  import Rename from "./Rename.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";

  let { row, selected, pinned, renaming, send }: { row: Row; selected?: string; pinned: boolean; renaming?: string; send: (c: Command) => void } = $props();
  const panes = $derived(row.children);
  const open = $derived(panes.some((p) => p.id === selected));
  const named = $derived(row.split!.named || renaming === row.id);
  // SidebarClose.split: an open Today split has an ✕ on every pane, any other one button for all of it.
  const perPane = $derived(open && !pinned && !named);
  const keeps = $derived(pinned && open);
  /** Alt over a pane's ✕ takes it out of the split [SidebarSymbols.separateFromSplit]. */
  let alt = $state(false);
  const keyed = (e: KeyboardEvent | PointerEvent) => { alt = e.altKey; };
</script>

<svelte:window onkeydown={(e) => { if (perPane) keyed(e); }} onkeyup={(e) => { if (perPane) keyed(e); }} onblur={() => (alt = false)} />

<div class={["split", { open }]} role="presentation" onpointermove={keyed}>
  {#if named}
    <button class={["named", { faded: row.faded }]} {@attach tip(() => ({ text: renaming === row.id ? "" : row.title, at: "pointer" }))} aria-current={open ? "page" : undefined} onclick={() => send({ do: "selectTab", id: row.split!.last ?? panes[0]!.id })}>
      {#if row.split!.emoji || row.split!.symbol}<span class="emoji" data-icon="sidebar {row.id}"><SpaceIcon icon={{ emoji: row.split!.emoji ?? "", symbol: row.split!.symbol }} size={13} /></span>{:else}<span class="count" data-icon="sidebar {row.id}">{panes.length}</span>{/if}
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class="title">{row.title}</span>{/if}
    </button>
  {:else}
    {#each panes as pane, i (pane.id)}
      {#if i && !open}<i></i>{/if}
      <div class={["cell", { shared: pane.shared, faded: pane.faded }]} role="presentation" data-icon={i ? undefined : `sidebar ${row.id}`}>
        <button class="open" {@attach tip(() => ({ text: pane.title, at: "pointer" }))} aria-current={pane.id === selected ? "page" : undefined} onclick={() => send({ do: "selectTab", id: pane.id })}
          onauxclick={(e) => { if (e.button === 1) send({ do: "act", id: pane.id, title: "middleClick" }); }}><Favicon url={pane.url} row={pane} /><span class="title">{pane.title}</span></button>
        {#if pane.instead && !pane.shared}<button class="close instead presses" aria-label={`${t("Share this tab instead")}: ${pane.title}`} {@attach tip(() => ({ text: t("Share this tab instead") }))} onclick={() => send({ do: "shareInstead", id: pane.id })}><svg width="16" height="14" viewBox="0 0 16 14" fill="currentColor" aria-hidden="true"><path fill-rule="evenodd" d="M2.500 0h11A2.500 2.500 0 0 1 16 2.500V6h-1.300V2.500c0-.7-.5-1.200-1.200-1.200h-11c-.7 0-1.200.5-1.200 1.200v6c0 .7.500 1.200 1.200 1.200H7V11H2.500A2.500 2.500 0 0 1 0 8.500v-6A2.500 2.500 0 0 1 2.500 0ZM2.500 3.200c0-.4.300-.7.700-.7h9.600c.4 0 .7.300.7.700V6A3 3 0 0 0 9 8.500H3.200a.7.700 0 0 1-.7-.7Z" /><circle cx="11.700" cy="8.300" r="1.900" /><path d="M8 13.300c0-1.500 1.600-2.500 3.700-2.500s3.700 1 3.700 2.500c0 .4-.3.700-.7.700h-6c-.4 0-.7-.3-.7-.7Z" /></svg></button>{/if}
        {#if perPane}<button class="close presses" aria-label={t("Close %@", pane.title)} {@attach tip(() => ({ text: alt ? t("Separate from Split View") : t("Archive this item") }))} onclick={(e) => send(e.altKey ? { do: "act", id: pane.id, title: "separate" } : { do: "closeTab", id: pane.id })}>{#if alt}<svg width="24" height="24" viewBox="-12 -12 24 24" fill="none" stroke="currentColor" aria-hidden="true" data-mark="separate"><path stroke-width="1.500" d="M-7.750-5.500v.050a1.300 1.300 0 0 1 1.300-1.300h12.900a1.300 1.300 0 0 1 1.300 1.300v10.900a1.300 1.300 0 0 1-1.300 1.300h-12.900a1.300 1.300 0 0 1-1.300-1.300v.050M.250-6v12" /><path stroke-width="2" d="M-9-3v5h5M-9 2l5-5" /></svg>{:else}<CloseMark />{/if}</button>{/if}
      </div>
    {/each}
  {/if}
  {#if !perPane}<button class="close row presses" aria-label={keeps ? t("Close and Keep Pinned") : t("Archive %@", row.title)} {@attach tip(() => ({ text: keeps ? t("Close this item") : t("Archive this item"), keys: open ? hand.closeKeys : undefined }))} onclick={(e) => { if (keeps) bounce(e.currentTarget.closest<HTMLElement>(".row")!); send({ do: "act", id: row.id, title: keeps ? "close" : "archive" }); }}><CloseMark minus={keeps} /></button>{/if}
</div>

<style>
  .split { display: flex; align-items: stretch; gap: 4px; flex: 1; min-width: 0; height: 100%; padding: 0 4px; }
  .cell { position: relative; display: flex; align-items: center; flex: 1; min-width: 0; margin: 4px 0; border-radius: 8px; }
  /* [TabSharing] */
  .shared::after { content: ""; position: absolute; inset: 0; border: 2px solid light-dark(#ffcc00, #ffd60a); border-radius: inherit; pointer-events: none; }
  .open .cell { background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .cell .open { display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; height: 100%; padding: 0 6px; }
  i { align-self: center; flex: none; width: 1px; height: var(--favicon); margin: 0 -2.5px; background: var(--separator); }
  .title { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; text-align: left; text-overflow: ellipsis; }
  /* [UnloadedTabFade] The icon and the title, not the ✕. */
  .faded > .open > :global(*), .named.faded > :global(*) { opacity: 0.5; }
  .close { display: none; place-items: center; flex: none; width: 24px; height: 24px; margin-right: 2px; border-radius: 6px; color: var(--rowClose); --hoverFade: 0.1s; }
  .close.row { align-self: center; margin: 0 2px 0 1px; }
  .cell:hover .close, .split:hover .close.row, .close:focus-visible { display: grid; }
  .named { display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; padding-left: 6px; }
  .count, .emoji { display: grid; place-items: center; flex: none; width: var(--favicon); height: var(--favicon); font-size: 14px; }
  .count { border-radius: 3.5px; background: var(--badge); font-size: 10px; font-weight: 700; }
</style>
