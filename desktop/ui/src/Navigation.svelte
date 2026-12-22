<!-- Back, Forward and Reload: at the sidebar's top, and at the window's while the sidebar is hidden and no page's bar has them. -->
<script lang="ts">
  import Icon from "./Icon.svelte";
  import { t } from "./l10n";
  import type { Command } from "./host";
  import { histories } from "./pages.svelte";
  let { back, forward, send, keys, toggle = false }: { /** The commands' keys. */ keys?: Record<string, string>; back?: boolean; forward?: boolean; send: (c: Command) => void; /** With the button that shows the sidebar before them. */ toggle?: boolean } = $props();
  const says = (name: string, id: string) => (keys?.[id] ? `${name} (${keys[id]})` : name);
  const perform = (title: string) => send({ do: "perform", title });
</script>

<div class={["nav", { top: toggle }]} data-control>
  {#if toggle}<button aria-label={t("Show Sidebar")} title={says(t("Show Sidebar"), "toggleSidebar")} onclick={() => perform("toggleSidebar")}><Icon name="sidebar" /></button>{/if}
  <button aria-label={t("Back")} title={says(t("Back"), "goBack")} disabled={!back} {@attach histories(false)} onclick={() => perform("goBack")}><Icon name="back" /></button>
  <button aria-label={t("Forward")} title={says(t("Forward"), "goForward")} disabled={!forward} {@attach histories(true)} onclick={() => perform("goForward")}><Icon name="forward" /></button>
  <button aria-label={t("Reload")} title={says(t("Reload"), "reload")} onclick={() => perform("reload")}><Icon name="reload" /></button>
</div>

<style>
  .nav { display: flex; gap: 2px; }
  button { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; color: var(--secondary); transition: background 0.15s; }
  button:hover { background: var(--hover); }
  button:disabled { opacity: 0.35; background: none; }
  /* In the strip over the page, which is as high as Windows' buttons at its other end. */
  .top { position: absolute; z-index: 1; left: 6px; top: 2px; }
  .top button { height: 28px; }
</style>
