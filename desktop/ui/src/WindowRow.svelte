<!-- The toolbar on Windows: one row over the whole window, on its ground. The sidebar's own row and address field, the pinned
     extensions and the site controls, up to the window's buttons (WindowButtons.svelte), which are as high as it is. -->
<script lang="ts">
  import Address from "./Address.svelte";
  import BoostSparks from "./BoostSparks.svelte";
  import type { Command, Row, ShellState } from "./host";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import { histories } from "./pages.svelte";
  let { shell, tab, width, send, open }: { shell: ShellState; tab?: Row; width: number; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const perform = (title: string) => send({ do: "perform", title });
  /** As many as leave the address its room. */
  const pins = $derived(tab?.url ? (shell.rowPins ?? []).slice(0, Math.max(0, Math.floor((width - 640) / 34))) : []);
</script>

<header class="toolbar" data-drag role="toolbar" tabindex="-1" aria-label="Toolbar">
  <div class="group" data-control>
    <button aria-label={shell.sidebar ? "Hide Sidebar" : "Show Sidebar"} onclick={() => perform("toggleSidebar")}><Icon name="sidebar" /></button>
    <button aria-label="Back" disabled={!shell.back} {@attach histories(false)} onclick={() => perform("goBack")}><Icon name="back" /></button>
    <button aria-label="Forward" disabled={!shell.forward} {@attach histories(true)} onclick={() => perform("goForward")}><Icon name="forward" /></button>
    <button aria-label="Reload" onclick={() => perform("reload")}><Icon name="reload" /></button>
  </div>
  <div class="field" data-control><Address {shell} {tab} {send} {open} /></div>
  {#if tab?.url}
    <div class="group" data-control>
      {#each pins as pin (pin.id)}
        <button aria-label={pin.name} title={pin.name} onclick={() => send({ do: "paneAct", id: tab.id, title: `extension:${pin.id}` })}>
          {#if pin.icon}<img src="data:image/png;base64,{pin.icon}" alt="" width="16" height="16" />{:else}<Icon name="puzzle" />{/if}</button>
      {/each}
      <button data-bar-sites class={{ asking: shell.permission || shell.siteControls }} aria-label="Site Control Center" title="Site Control Center" onclick={() => send({ do: "siteControls", on: true })}>
        {#if shell.boosted}<BoostSparks button />{:else}<Icon name="sites" />{/if}</button>
    </div>
  {/if}
</header>

<style>
  .toolbar { position: absolute; z-index: 1; inset: 0 0 auto; box-sizing: border-box; display: flex; align-items: center; height: var(--pageTop); padding: 0 calc(3 * var(--captionWidth) + 4px) 0 6px; }
  .group { display: flex; flex: none; gap: 2px; }
  .group button { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; color: var(--secondary); transition: background 0.15s; }
  .group button:disabled { opacity: 0.35; background: none; }
  .group button:not(:disabled):hover, .asking { background: var(--hover); }
  /* The ground left free on both sides of the field moves the window. */
  .field { flex: 1; min-width: 0; margin: 0 clamp(12px, 7vw, 140px); }
  .field > :global(.address) { width: 100%; margin: 0; }
</style>
