<!-- Back, Forward and Reload: at the sidebar's top, and at the window's while the sidebar is hidden and no page's bar has them. -->
<script lang="ts">
  import BarGlyph from "./BarGlyph.svelte";
  import { t } from "./l10n";
  import type { Command } from "./host";
  import { histories } from "./pages.svelte";
  let { back, forward, send, keys, toggle = false }: { /** The commands' keys. */ keys?: Record<string, string>; back?: boolean; forward?: boolean; send: (c: Command) => void; /** With the button that shows the sidebar before them. */ toggle?: boolean } = $props();
  const says = (name: string, id: string) => (keys?.[id] ? `${name} (${keys[id]})` : name);
  const perform = (title: string) => send({ do: "perform", title });
</script>

<div class={["nav", { top: toggle }]} data-control>
  {#if toggle}<button class="presses" aria-label={t("Show Sidebar")} title={says(t("Show Sidebar"), "toggleSidebar")} onclick={() => perform("toggleSidebar")}><BarGlyph name="sidebar" /></button>{/if}
  <button class="presses back" aria-label={t("Back")} title={says(t("Go Back"), "goBack")} disabled={!back} {@attach histories(false)} onclick={() => perform("goBack")}><BarGlyph name="back" size={15.5} /></button>
  <button class="presses forward" aria-label={t("Forward")} title={says(t("Go Forward"), "goForward")} disabled={!forward} {@attach histories(true)} onclick={() => perform("goForward")}><BarGlyph name="forward" size={15.5} /></button>
  <button class="presses" aria-label={t("Reload")} title={says(t("Refresh"), "reload")} onclick={() => perform("reload")}><BarGlyph name="reload" size={14.75} /></button>
</div>

<style>
  .nav { display: flex; gap: 2px; }
  button { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; }
  button:not(:active) { color: var(--secondary); }
  button:disabled { opacity: 0.35; }
  /* In the strip over the page, which is as high as Windows' buttons at its other end. */
  .top { position: absolute; z-index: 1; left: 6px; top: 2px; }
  .top button { height: 28px; }
</style>
