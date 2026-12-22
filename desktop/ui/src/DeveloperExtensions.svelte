<!-- The developer bar's menu of extensions (DeveloperExtensionsPopover, #2375): each of the profile's by name, which a click runs, with
     a pin that puts it on the bar or takes it off, then Add Extension… and Manage Extensions…. Its measures: CraCore's DeveloperExtensionsList. -->
<script lang="ts">
  import { tick } from "svelte";
  import { bezier, moves } from "./motion";
  import DevGlyph from "./DevGlyph.svelte";
  import type { Command, Tile } from "./host";
  import { t } from "./l10n";
  import { extensionMenu, type MenuItem } from "./menus";

  let { list, send, open }: { list: { tiles: Tile[] }; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const close = () => send({ do: "siteControls", on: false });
  const act = (tile: Tile, title: string) => send({ do: "extensionAct", title, url: tile.id });
  const site = (title: string) => send({ do: "siteAct", title });
  let at = $state({ left: 8, top: 60, arrow: 125 });
  const hang = (): void => {
    const from = document.querySelector("[data-bar-extensions]")?.getBoundingClientRect();
    if (!from) return;
    const middle = from.x + from.width / 2, left = Math.max(0, Math.min(middle - 125, innerWidth - 250));
    // 4 under the address's box, which is 40 high round the same middle, then the arrow's 6.
    at = { left, top: from.y + from.height / 2 + 30, arrow: Math.max(17.5, Math.min(middle - left, 232.5)) };
  };
  // A pin put on the bar moves the puzzle piece, and the menu with it.
  $effect(() => { void list.tiles; void tick().then(hang); });
  const ease = bezier(0.16, 1, 0.3, 1);
  /** From the arrow's tip, a little small. */
  const grow = (_: Element, { from, ms }: { from: number; ms: number }) => ({ duration: ms, easing: ease, css: (n: number) => `opacity: ${n}${moves() ? `; scale: ${from + (1 - from) * n}` : ""}` });
</script>

<svelte:window onresize={hang} onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) { e.preventDefault(); close(); } }} />

<div class="veil" role="presentation" {@attach hang} onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class="popover" role="dialog" aria-label={t("Extensions")} style:left="{at.left}px" style:top="{at.top}px" style:--top="{at.top}px" style:transform-origin="{at.arrow}px -6px" in:grow={{ from: 0.9, ms: 140 }} out:grow={{ from: 0.95, ms: 80 }}>
    <svg class="arrow" width="12" height="6.5" viewBox="0 0 12 6.5" style:left="{at.arrow - 6}px" aria-hidden="true"><path d="M0 6.500 6 0l6 6.500Z" fill="currentColor" /></svg>
    <div class="rows">
    {#each list.tiles as tile (tile.id)}
      <div class="row">
        <button class="run" onclick={() => act(tile, "run")} oncontextmenu={(e) => { e.preventDefault(); open(extensionMenu(tile), e.clientX, e.clientY); }}>
          {#if tile.icon}<img src="data:image/png;base64,{tile.icon}" width="42" height="42" alt="" />{:else}<span class="none"><DevGlyph name="extensions" size={18} /></span>{/if}<span class="name">{tile.name}</span></button>
        <button class={["pin", { pinned: tile.pinned }]} aria-label="{tile.pinned ? t("Unpin") : t("Pin")}, {tile.name}" title={tile.pinned ? t("Unpin") : t("Pin")} onclick={() => act(tile, "pin")}><DevGlyph name={tile.pinned ? "pinned" : "pin"} size={15} /></button>
      </div>
    {/each}
    {#if list.tiles.length}<hr />{/if}
    <div class="row"><button class="run act" onclick={() => site("addExtension")}>{t("Add Extension…")}</button></div>
    <div class="row"><button class="run act" onclick={() => site("manageExtensions")}>{t("Manage Extensions…")}</button></div>
    </div>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  .popover { --surface: light-dark(#fff, #000); --quiet: light-dark(#6e6e73, #979798); position: absolute; width: 250px; border-radius: 12px; color: light-dark(#232325, #dcdcdc); background: var(--surface); filter: drop-shadow(0 2px 6px rgb(0 0 0 / 0.25)); }
  .arrow { position: absolute; top: -6px; color: var(--surface); }
  .rows { max-height: calc(100vh - var(--top) - 8px); box-sizing: border-box; padding: 8px 0; overflow-y: auto; scrollbar-width: thin; }
  .row { position: relative; height: 40px; }
  .row::before { content: ""; position: absolute; inset: 0 8px; border-radius: 8px; }
  .row:hover::before { background: light-dark(rgb(0 0 0 / 0.14), rgb(255 255 255 / 0.14)); }
  .run { position: relative; display: flex; align-items: center; gap: 10px; box-sizing: border-box; width: 100%; height: 40px; padding: 0 38px 0 16px; text-align: left; font-size: 13px; font-weight: 600; }
  .act { padding-right: 16px; }
  hr { height: 1px; margin: 8px 12px; border: 0; background: currentColor; opacity: 0.22; }
  /* The tile's icon is Chrome's button, 28 px with 16 of icon: 24 here. */
  .run img { flex: none; margin: -9px; }
  .none { display: grid; place-items: center; flex: none; width: 24px; height: 24px; color: var(--quiet); }
  .name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .pin { position: absolute; right: 12px; top: 8px; display: grid; place-items: center; width: 24px; height: 24px; color: var(--quiet); rotate: -45deg; }
  .pin.pinned { color: inherit; }
</style>
