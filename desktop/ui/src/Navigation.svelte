<!-- Back, Forward and Reload: at the sidebar's top, and at the window's while the sidebar is hidden and no page's bar has them. -->
<script lang="ts">
  import BarGlyph from "./BarGlyph.svelte";
  import { t } from "./l10n";
  import type { Command } from "./host";
  import { swap } from "./motion";
  import { copies, histories } from "./pages.svelte";
  let { back, forward, loading = false, send, keys, toggle = false, more, opened = false }: { /** The commands' keys. */ keys?: Record<string, string>; back?: boolean; forward?: boolean; loading?: boolean; send: (c: Command) => void; /** With the button that shows the sidebar before them. */ toggle?: boolean; /** A narrow sidebar's: ••• in Reload's place opens what has no room there. */ more?: (middle: number, bottom: number) => void; /** It is open. */ opened?: boolean } = $props();
  const says = (name: string, id: string) => (keys?.[id] ? `${name} (${keys[id]})` : name);
  const perform = (title: string) => send({ do: "perform", title });
  // [RefreshButton.stopDelay] ↻ turns to ✕ half a second into a load.
  let stops = $state(false);
  $effect(() => {
    if (!loading) { stops = false; return; }
    const wait = setTimeout(() => (stops = true), 500);
    return () => clearTimeout(wait);
  });
</script>

<div class={["nav", { top: toggle, narrow: more }]} data-control>
  {#if toggle}<button class="presses" aria-label={t("Show Sidebar")} title={says(t("Show Sidebar"), "toggleSidebar")} onclick={() => perform("toggleSidebar")}><BarGlyph name="sidebar" /></button>{/if}
  <button class="presses back" aria-label={t("Back")} title={says(t("Go Back"), "goBack")} disabled={!back} {@attach histories(false)} onclick={() => perform("goBack")}><BarGlyph name="back" size={more ? 13.5 : 15.5} /></button>
  <button class="presses forward" aria-label={t("Forward")} title={says(t("Go Forward"), "goForward")} disabled={!forward} {@attach histories(true)} onclick={() => perform("goForward")}><BarGlyph name="forward" size={more ? 13.5 : 15.5} /></button>
  {#if more}<button class="presses" aria-label={t("More options")} title={t("More options")} aria-haspopup="menu" aria-expanded={opened} onclick={(e) => { const b = e.currentTarget.getBoundingClientRect(); more(b.x + b.width / 2, b.bottom); }}>{#if opened}<BarGlyph name="close" size={13.5} />{:else}<svg width="16" height="16" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><circle cx="2.800" cy="8" r="1.450" /><circle cx="8" cy="8" r="1.450" /><circle cx="13.200" cy="8" r="1.450" /></svg>{/if}</button>
  {:else}<button class={["presses", { turns: !stops }]} aria-label={stops ? t("Stop") : t("Reload")} title={stops ? t("Stop") : says(t("Refresh"), "reload")} onclick={(e) => send(copies(e) ?? { do: "perform", title: stops ? "stop" : "reload" })} onauxclick={(e) => { const twice = copies(e); if (twice) send(twice); }}>
    {#key stops}<span class="glyph" in:swap out:swap><BarGlyph name={stops ? "close" : "reload"} size={14.75} /></span>{/key}</button>{/if}
</div>

<style>
  .nav { display: flex; gap: 2px; }
  button { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 8px; }
  /* [SidebarGlyphButton.refresh] */
  button:not(:active) { color: var(--topInk, var(--secondary)); }
  button:disabled { color: var(--topOff, color-mix(in srgb, var(--secondary) 35%, transparent)); }
  .glyph { position: absolute; display: grid; }
  /* [SidebarHeaderLayout.navButtons] 28 px, touching, 4 from the edge. */
  .narrow { gap: 0; margin-right: -2px; }
  .narrow button { width: 28px; height: 28px; border-radius: 7px; }
  .narrow button :global(path) { stroke-width: 1.750; }
  /* In the strip over the page, which is as high as Windows' buttons at its other end. */
  .top { position: absolute; z-index: 1; left: 6px; top: 2px; }
  .top button { height: 28px; }
</style>
