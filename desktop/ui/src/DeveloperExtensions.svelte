<!-- The developer bar's list of extensions (DeveloperExtensionsPopover, #944): the page's profile, then each of its extensions by
     name, which a click runs, with a pin that puts it on the bar or takes it off. Its measures: CraCore's DeveloperExtensionsList. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import DevGlyph from "./DevGlyph.svelte";
  import type { Command, Tile } from "./host";
  import { t } from "./l10n";
  import { extensionMenu, type MenuItem } from "./menus";

  let { list, send, open }: { list: { profile: string; tiles: Tile[] }; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const close = () => send({ do: "siteControls", on: false });
  const act = (tile: Tile, title: string) => send({ do: "extensionAct", title, url: tile.id });
  let at = $state({ left: 8, top: 60, arrow: 125 });
  const hang = (): void => {
    const from = document.querySelector("[data-bar-extensions]")?.getBoundingClientRect();
    if (!from) return;
    const middle = from.x + from.width / 2, left = Math.max(8, Math.min(middle - 125, innerWidth - 258));
    at = { left, top: from.bottom + 9, arrow: middle - left - 13 };
  };
</script>

<svelte:window onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) { e.preventDefault(); close(); } }} />

<div class="veil" role="presentation" {@attach hang} onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class="popover" role="dialog" aria-label={t("Extensions")} style:left="{at.left}px" style:top="{at.top}px" transition:fade={{ duration: 120 }}>
    <svg class="arrow" width="26" height="13" viewBox="0 0 26 13" style:left="{at.arrow}px" aria-hidden="true"><path d="M0 13C6 13 9.500 0 13 0s7 13 13 13Z" fill="currentColor" /></svg>
    <span class="profile" aria-label={t("Profile: %@", list.profile)}><DevGlyph name="smiley" size={14} />{list.profile}</span>
    {#each list.tiles as tile (tile.id)}
      <div class="row">
        <button class="run" onclick={() => act(tile, "run")} oncontextmenu={(e) => { e.preventDefault(); open(extensionMenu(tile), e.clientX, e.clientY); }}>
          {#if tile.icon}<img src="data:image/png;base64,{tile.icon}" width="42" height="42" alt="" />{:else}<span class="none"><DevGlyph name="extensions" size={18} /></span>{/if}<span class="name">{tile.name}</span></button>
        <button class={["pin", { pinned: tile.pinned }]} aria-label="{tile.pinned ? t("Unpin") : t("Pin")}, {tile.name}" title={tile.pinned ? t("Unpin") : t("Pin")} onclick={() => act(tile, "pin")}><DevGlyph name={tile.pinned ? "pinned" : "pin"} size={15} /></button>
      </div>
    {/each}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  .popover { --surface: light-dark(#f4f4f5, #272728); --quiet: light-dark(#6e6e73, #979798); position: absolute; box-sizing: border-box; width: 250px; max-height: calc(100% - 100px); padding: 8px 0 7px; border-radius: 12px; color: light-dark(#232325, #dcdcdc); background: var(--surface);
    box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .arrow { position: absolute; top: -13px; color: var(--surface); }
  .profile { display: inline-flex; align-items: center; gap: 3px; box-sizing: border-box; height: 22px; max-width: 218px; margin: 0 16px 6px; padding: 0 7px 0 6px; border-radius: 11px; font-size: 11px; font-weight: 600; white-space: nowrap; overflow: hidden; background: light-dark(rgb(0 0 0 / 0.07), #2e2e2e); vertical-align: top; }
  .row { position: relative; height: 40px; }
  .row:hover { background: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.07)); }
  .run { display: flex; align-items: center; gap: 10px; box-sizing: border-box; width: 100%; height: 40px; padding: 0 42px 0 16px; text-align: left; font-size: 13px; font-weight: 500; }
  /* The tile's icon is Chrome's button, 28 px with 16 of icon: 24 here. */
  .run img { flex: none; margin: -9px; }
  .none { display: grid; place-items: center; flex: none; width: 24px; height: 24px; color: var(--quiet); }
  .name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .pin { position: absolute; right: 12px; top: 8px; display: grid; place-items: center; width: 24px; height: 24px; color: var(--quiet); }
  .pin.pinned { color: inherit; }
</style>
