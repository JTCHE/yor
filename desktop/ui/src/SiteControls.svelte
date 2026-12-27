<!-- The Site Control Center (SiteControlCenter.swift, its sizes and colours): a popover under the address field's site
     controls. Its other settings aren't here yet. -->
<script lang="ts">
  import { t } from "./l10n";
  import Arrow from "./Arrow.svelte";
  import { boost } from "./boosts";
  import BoostGlyph from "./BoostGlyph.svelte";
  import BoostSparks from "./BoostSparks.svelte";
  import DevGlyph from "./DevGlyph.svelte";
  import Disc from "./Disc.svelte";
  import { blursPage } from "./glass";
  import Icon from "./Icon.svelte";
  import type { Command, SiteControlsState, Tile } from "./host";
  import { extensionMenu, tileMenu, type MenuItem } from "./menus";
  import { fold, unfold } from "./motion";

  let { controls, sidebar, width, at, blurs = false, send, open }: {
    controls: SiteControlsState; sidebar: boolean; width: number; /** The pane bar's site controls. */ at?: number[]; /** The page behind it can be blurred. */ blurs?: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  let wide = $state(1280);
  const middle = $derived(at ? at[0]! + at[2]! / 2 : sidebar ? width - 26 : 144);
  const left = $derived(Math.max(8, Math.min(middle - 118, wide - 244)));
  let gone = false;
  const blur = blursPage(() => blurs, () => 12, (c) => send(c));
  const act = (tile: Tile, title: string) => send({ do: "extensionAct", title, url: tile.id });
  const site = (title: string) => send({ do: "siteAct", title });
  const close = () => send({ do: "siteControls", on: false });
  function menu(event: MouseEvent, tile: Tile) {
    event.preventDefault();
    open(extensionMenu(tile), event.clientX, event.clientY);
  }
</script>

{#snippet sparkle()}<svg class="sparkle" width="7" height="7" viewBox="-3.500 -3.500 7 7" fill="currentColor" aria-hidden="true"><path d="M0-3.500Q.600-.600 3.500 0 .600.600 0 3.500-.600.600-3.500 0-.600-.600 0-3.500Z" /></svg>{/snippet}

<svelte:window bind:innerWidth={wide} onkeydown={(e) => { if (e.key === "Escape" && !gone && !e.defaultPrevented) { e.preventDefault(); close(); } }} />

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class={["popover", { sidebar, themed: controls.accent, glass: blurs }]} role="dialog" aria-label={t("Site Control Center")} style:left="{left}px" style:top={at && `${at[1]! + at[3]! + 9}px`} style:--theme={controls.accent} style:transform-origin="{middle - left}px -13px" in:unfold|global out:fold|global={() => (gone = true)} {@attach blur}>
    {#if at || sidebar}<Arrow at={middle - left} />{/if}
    <div class="actions">
      <button aria-label={t("Share")} title={t("Share")} onclick={() => site("share")}><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M8 9.600V1.900M5.300 4.300 8 1.700l2.700 2.600M5 6.300H3.600v7.700h8.800V6.300H11" /></svg></button>
      {#if controls.canBoost}<button class="new" aria-label={t("New Boost")} title={t("New Boost")} onclick={() => site("newBoost")}><BoostGlyph name="brush" size={16} />{@render sparkle()}</button>{:else}<button aria-label={t("Copy URL")} title={t("Copy URL")} onclick={() => site("copyURL")}><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" aria-hidden="true"><path d="M6.800 9.200a2.600 2.600 0 0 0 3.700 0l2-2a2.600 2.600 0 0 0-3.700-3.700l-.7.7M9.200 6.800a2.600 2.600 0 0 0-3.700 0l-2 2a2.600 2.600 0 0 0 3.700 3.700l.7-.7" /></svg></button>{/if}
      <button aria-label={t("Capture a portion of this page")} title={t("Capture a portion of this page") + (controls.captureKeys ? ` (${controls.captureKeys})` : "")} onclick={() => site("capturePage")}><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.400" stroke-linejoin="round" aria-hidden="true"><path d="M5.400 4.200 6.400 2.700h3.200l1 1.500h2.200a1.300 1.300 0 0 1 1.300 1.300v6a1.300 1.300 0 0 1-1.300 1.300H3.200a1.300 1.300 0 0 1-1.300-1.300v-6a1.300 1.300 0 0 1 1.300-1.300Z" /><circle cx="8" cy="8.400" r="2.400" /></svg></button>
      <button aria-label={t("Capture the full page")} title={t("Capture the full page")} onclick={() => site("captureFullPage")}><svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.400" stroke-linecap="round" aria-hidden="true"><path d="M2 5V3.300A1.300 1.300 0 0 1 3.300 2H5M11 2h1.700A1.300 1.300 0 0 1 14 3.300V5M14 11v1.700a1.300 1.300 0 0 1-1.300 1.300H11M5 14H3.300A1.300 1.300 0 0 1 2 12.700V11M5 5.700h6M5 8h6M5 10.300h3.500" /></svg></button>
    </div>
    <section>
      <h2>{t("Extensions")}<button onclick={() => site("manageExtensions")}>{t("Manage")}</button></h2>
      <div class="grid">
        {#each controls.tiles as tile (tile.id)}
          <span class={["cell", { pinned: tile.pinned, ringed: tile.ringed }]}>
            <button class="tile" aria-label={tile.name} title={tile.name} aria-current={tile.ringed || undefined} onclick={() => act(tile, "run")} oncontextmenu={(e) => menu(e, tile)}>
              {#if tile.icon}<img src="data:image/png;base64,{tile.icon}" width="28" height="28" alt="" />
              {:else}<svg width="16" height="16" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M6.200 3.300a1.600 1.600 0 0 1 3.200 0V4H12a1 1 0 0 1 1 1v2.300h-.6a1.700 1.700 0 0 0 0 3.400h.6V13a1 1 0 0 1-1 1H9.600v-.6a1.700 1.700 0 0 0-3.400 0v.6H4a1 1 0 0 1-1-1v-2.600h-.4a1.600 1.600 0 0 1 0-3.200H3V5a1 1 0 0 1 1-1h2.200Z" /></svg>{/if}
            </button>
            <button class="pin" aria-label={tile.pinned ? t("Unpin") : t("Pin")} title={tile.pinned ? t("Unpin") : t("Pin")} onclick={() => act(tile, "pin")}><Disc size={14}><path transform="rotate(45 7 7)" fill="currentColor" d="M5 3h4v.9l-.6.5v2l1.200 1.200v.8H7.500v2.400L7 11.500l-.5-.7V8.400H4.400v-.8l1.200-1.200v-2L5 3.900Z" /></Disc></button>
          </span>
        {/each}
        <span class="cell"><button class="tile" aria-label={t("Add Extension")} title={t("Add Extension")} onclick={() => site("addExtension")}><svg width="14" height="14" viewBox="0 0 14 14" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" aria-hidden="true"><path d="M7 1.500v11M1.500 7h11" /></svg></button></span>
      </div>
    </section>
    {#if controls.boosts.length}
      <section class="settings">
        <h2>{t("Boosts")}<button onclick={() => site("manageBoosts")}>{t("Manage")}</button></h2>
        {#each controls.boosts as b (b.id)}
          <div class="boost">
            <button class={["switch", { on: b.on }]} role="switch" aria-checked={b.on} aria-label={`${b.name}, ${b.on ? t("Enabled") : t("Disabled")}`} onclick={() => send(boost("toggle", { id: b.id }))}>
              <i><Disc size={32}><g transform="translate(9.500 9.500)"><BoostGlyph name="brush" size={14} /></g>{#if b.on}<g transform="translate(7 7)"><BoostSparks spread={0.8} /></g>{:else}<g transform="translate(6 6.500)">{@render sparkle()}</g>{/if}</Disc></i>
              <span class="text">{b.name}<small>{b.on ? t("Enabled") : t("Disabled")}</small></span>
            </button>
            {#if !b.builtIn}<button class="edit" aria-label={t("Edit %@", b.name)} onclick={() => send(boost("edit", { id: b.id }))}><Icon name="chevron" size={16} line={1.8} /></button>{/if}
          </div>
        {/each}
      </section>
    {/if}
    {#if controls.settings.length}
      <section class="settings">
        <h2>{t("Settings")}<button onclick={() => site("allSiteSettings")}>{t("More")}</button></h2>
        {#each controls.settings as s (s.id)}
          <button class={["switch", { on: s.on }]} role="switch" aria-checked={s.on} aria-label="{s.title}, {s.detail}" onclick={() => site(s.id)}>
            <i><Disc size={32}>{#if s.id === "developerMode"}<g transform="translate(7.500 7.500)"><DevGlyph name="hammer" size={17} /></g>{:else if s.id === "autoPictureInPicture"}<g transform="translate(8.5 8.5)"><circle cx="7.500" cy="7.500" r="3.900" fill="none" stroke="currentColor" stroke-width="2.800" /><circle cx="7.500" cy="7.500" r="6.200" fill="none" stroke="currentColor" stroke-width="2.200" stroke-dasharray="2.600 2.270" /></g>{:else if s.id === "darkWebsite"}<g transform="translate(9.5 9.5)" fill="currentColor"><path d="M4.700.300a6.300 6.300 0 1 0 8 8A5.500 5.500 0 0 1 4.700.300Z" /></g>{:else}<g transform="translate(9.5 8.5)" fill="currentColor"><path d="M6.500 0 13 2.300v4.900c0 3.600-2.600 6.500-6.500 7.800C2.600 13.700 0 10.800 0 7.200V2.300Z" /></g>{/if}</Disc></i>
            <span>{s.title}<small>{s.detail}</small></span>
          </button>
        {/each}
      </section>
    {/if}
    <hr />
    <footer>
      <svelte:element this={controls.certificate ? "button" : "span"} class="secure" role={controls.certificate ? "button" : undefined} onclick={controls.certificate ? () => site("certificate") : undefined} title={controls.secure ? t("Your connection to this site is secure") : t("Your connection to this site is not secure")}>
        <svg width="10" height="13" viewBox="0 0 10 13" aria-hidden="true"><rect y="5.500" width="10" height="7.500" rx="1.600" fill="currentColor" /><path d={controls.secure ? "M2.200 6V3.800a2.800 2.800 0 0 1 5.600 0V6" : "M2.200 6V3.300a2.500 2.500 0 0 1 4.900-.7"} fill="none" stroke="currentColor" stroke-width="1.500" /></svg>{controls.secure ? t("Secure") : t("Not Secure")}</svelte:element>
      <button class="more" aria-label={t("More")} title={t("More")} onclick={(e) => open(tileMenu(controls.more, (title) => ({ do: "siteAct", title })), e.clientX, e.clientY)}><svg width="14" height="4" viewBox="0 0 14 4" fill="currentColor" aria-hidden="true"><circle cx="2" cy="2" r="1.500" /><circle cx="7" cy="2" r="1.500" /><circle cx="12" cy="2" r="1.500" /></svg></button>
    </footer>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  .popover { --surface: light-dark(#f4f4f5, #272728); --accent: light-dark(var(--theme, #232325), #f0f1fe); --quiet: light-dark(#6e6e73, #979798);
    position: absolute; top: var(--hangTop); box-sizing: border-box; width: 236px; padding: 9px 10px 10px; border-radius: 12px; color: light-dark(#232325, #dcdcdc); background: var(--surface);
    box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  /* SiteControlCenterColors' inactive. */
  .popover { --inactive: light-dark(#c7c7cc, #6a6a6f); }
  .popover.themed { --inactive: light-dark(color-mix(in srgb, var(--theme) 30%, transparent), #6a6a6f); }
  .popover.sidebar { top: calc(var(--off, 0px) + 46px + var(--addressHeight) - 4px + 13px); }
  /* The Mac's is its popover's own material, the arrow too: seen through as little as leaves every word over any page easy to read. */
  .glass { --quiet: light-dark(#5a5a5e, #ababac); --manage: light-dark(rgb(0 0 0 / 0.66), rgb(255 255 255 / 0.62)); --surface: light-dark(rgb(244 244 245 / 0.9), rgb(39 39 40 / 0.9)); background: none; isolation: isolate; }
  .glass::before { content: ""; position: absolute; inset: 0; z-index: -1; border-radius: inherit; background: var(--surface); backdrop-filter: blur(30px) saturate(1.8); }
  @media (prefers-reduced-transparency: reduce) { .glass { --surface: light-dark(#f4f4f5, #272728); } }
  .actions, .grid { display: grid; grid-template-columns: repeat(4, 48px); gap: 8px; }
  .actions button { position: relative; display: grid; place-items: center; height: 32px; border-radius: 7px; background: linear-gradient(light-dark(#fdfdfd, #363636), light-dark(#ededed, #212121));
    box-shadow: inset 0 1px 0 light-dark(#fff, #69696a), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.31), #141115); transition: scale 0.1s ease-out; }
  .actions button:hover { scale: 1.02; background: linear-gradient(light-dark(#fff, #3c3c3c), light-dark(#f2f2f2, #272727)); }
  section { margin-top: 11px; }
  h2 { display: flex; justify-content: space-between; height: 17px; margin: 0 0 10px; font-size: 14px; line-height: 17px; font-weight: 700; color: light-dark(#2a2a2c, #d4d4d5); }
  h2 button { font-size: 12px; line-height: 17px; font-weight: 600; color: var(--manage, light-dark(rgb(0 0 0 / 0.55), rgb(255 255 255 / 0.45))); opacity: 0; transition: opacity 0.1s; }
  section:hover h2 button, h2 button:focus-visible { opacity: 1; }
  .cell { position: relative; height: 32px; }
  .tile { display: grid; place-items: center; width: 48px; height: 32px; border-radius: 7px; background: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.07)); }
  /* [SiteControlCenterMotion.duration] What brightens under the pointer eases. */
  .tile, .edit, .secure, .more { transition: background 0.1s ease-in-out, opacity 0.1s ease-in-out; }
  .tile:hover { background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.09)); }
  .tile svg { color: var(--quiet); }
  .cell:last-child svg { color: inherit; }
  .ringed::after { content: ""; position: absolute; inset: -1px; border: 2px solid var(--accent); border-radius: 8px; pointer-events: none; }
  /* 14 px off the tile's corner. */
  .pin { position: absolute; left: 37px; top: 21px; z-index: 1; visibility: hidden; opacity: 0; width: 14px; height: 14px; border-radius: 50%; transition: opacity 0.1s ease-in-out, visibility 0.1s; color: light-dark(rgb(0 0 0 / 0.28), rgb(255 255 255 / 0.28)); }
  .pinned .pin { visibility: visible; opacity: 1; color: var(--accent); }
  .cell:hover .pin, .pin:focus-visible { visibility: visible; opacity: 1; }
  /* SiteSettingRow: a 32 px circle, then 17 + 16 px of text 8 px after it; rows 43 px apart. */
  .settings { margin-top: 15px; }
  .switch { display: flex; align-items: center; gap: 8px; width: 208px; height: 33px; text-align: left; }
  .switch + .switch { margin-top: 10px; }
  .boost { position: relative; }
  .boost + .boost { margin-top: 10px; }
  .new .sparkle { position: absolute; left: 15px; top: 7px; }
  .boost .text { width: 176px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; transition: width 0.1s ease-in-out; }
  /* [SiteRowTitle] It makes room for the chevron. */
  .boost:has(.edit):hover .text { width: 147px; }
  .edit { position: absolute; right: 0; top: 4.5px; display: grid; place-items: center; width: 27px; height: 24px; border-radius: 6px; opacity: 0; }
  .edit:hover { background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.09)); }
  .edit :global(svg) { rotate: -90deg; }
  .boost:hover .edit, .edit:focus-visible { opacity: 1; }
  .switch i { display: grid; place-items: center; flex: none; width: 32px; height: 32px; border-radius: 50%; color: var(--inactive); transition: scale 0.1s ease-out; }
  /* [SiteControlCenterMotion.circleScale] The row doesn't dim. */
  .switch:hover i, .boost:hover i { scale: 1.025; }
  .switch.on i { color: var(--accent); }
  .switch > span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 14px; line-height: 17px; font-weight: 600; }
  .switch small { overflow: hidden; text-overflow: ellipsis; display: block; font-size: 13px; line-height: 16px; font-weight: 400; color: var(--quiet); }
  hr { height: 1px; margin: 13px 0 12px; border: 0; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.18)); }
  footer { display: flex; justify-content: space-between; }
  .secure { display: flex; align-items: center; gap: 6px; height: 32px; padding: 0 10px; border-radius: 8px; font-size: 14px; font-weight: 600; background: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.04)); }
  .more { display: grid; place-items: center; width: 32px; height: 32px; border-radius: 50%; background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.04)); }
  .more:hover, button.secure:hover { scale: 1.02; }
  .more:active, button.secure:active { scale: 0.975; transition: scale 0.1s ease-out; }
  button.secure:hover { background: light-dark(rgb(10 10 10 / 0.05), rgb(255 255 255 / 0.08)); }
  .more:hover { background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.08)); }
  /* [footerPressedOpacity] */
  .more:active { background: light-dark(rgb(0 0 0 / 0.17), rgb(255 255 255 / 0.13)); }
  button.secure:active { background: light-dark(rgb(0 0 0 / 0.14), rgb(255 255 255 / 0.13)); }
</style>
