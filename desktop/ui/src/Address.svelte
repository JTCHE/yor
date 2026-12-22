<!-- The address field of the sidebar, and of the row over the window (WindowRow.svelte). -->
<script lang="ts">
  import { shownAddress } from "./address";
  import BoostSparks from "./BoostSparks.svelte";
  import type { Command, Row, ShellState } from "./host";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import Popups from "./Popups.svelte";
  let { shell, tab, send, open }: { shell: ShellState; tab?: Row; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const perform = (title: string) => send({ do: "perform", title });
</script>

<button class={["address", { empty: !tab?.url || shell.ring, asking: shell.permission || shell.siteControls }]} onclick={() => perform(tab?.url ? "editURL" : "newTab")}>
  {#if !tab?.url || shell.ring}<Icon name="search" size={14} line={1.4} />{/if}<span>{tab?.url && !shell.ring ? shownAddress(tab.url) : "Search..."}</span>
  {#if tab?.url && !shell.ring}
    <Popups id={shell.peek?.id ?? tab.id} {open} />
    <span class="link" role="button" tabindex="-1" aria-label="Copy Link" title="Copy Link" onkeydown={() => {}}
      onclick={(e) => { e.stopPropagation(); perform("copyURL"); }}><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" aria-hidden="true"><path d="M6.800 9.200a2.600 2.600 0 0 0 3.700 0l2-2a2.600 2.600 0 0 0-3.700-3.700l-.7.7M9.200 6.800a2.600 2.600 0 0 0-3.700 0l-2 2a2.600 2.600 0 0 0 3.700 3.700l.7-.7" /></svg></span>
    {#if !shell.row}<span class="sites" data-sites role="button" tabindex="-1" aria-label="Site Control Center" title="Site Control Center" onkeydown={() => {}}
      onclick={(e) => { e.stopPropagation(); send({ do: "siteControls", on: true }); }}>{#if shell.boosted}<BoostSparks button />{:else}<Icon name="sites" />{/if}</span>{/if}
  {/if}
</button>

<style>
  .address { display: flex; align-items: center; gap: 9px; flex: none; height: var(--addressHeight); margin: 2px 8px 8px; padding: 0 4px 0 13px; border-radius: 12px; background: var(--pill); color: var(--address);
             font-size: 13px; transition: background 0.15s; overflow: hidden; }
  .address:hover { background: var(--pillHover); }
  .address.empty { padding-left: 11px; color: var(--placeholder); font-weight: 500; }
  .address > span:first-of-type { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; mask-image: linear-gradient(to left, transparent, #000 16px); }
  .link, .sites { display: none; place-items: center; width: 28px; height: 28px; border-radius: 8px; color: var(--secondary); }
  :global(aside:hover) .link, :global(aside:hover) .sites, .address:hover .link, .asking .link, .asking .sites { display: grid; }
  .link:hover, .sites:hover { background: var(--hover); }
</style>
