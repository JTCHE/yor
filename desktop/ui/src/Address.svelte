<!-- The address field of the sidebar. -->
<script lang="ts">
  import { quadIn, quadOut } from "svelte/easing";
  import { t } from "./l10n";
  import { shownAddress } from "./address";
  import AddressEdit from "./AddressEdit.svelte";
  import BoostSparks from "./BoostSparks.svelte";
  import type { Command, Row, ShellState } from "./host";
  import CopyLink from "./CopyLink.svelte";
  import BarGlyph from "./BarGlyph.svelte";
  import Icon from "./Icon.svelte";
  import { addressMenu, type MenuItem } from "./menus";
  import { moves } from "./motion";
  import Popups from "./Popups.svelte";
  import SidePin from "./SidePin.svelte";
  let { shell, tab, send, open }: { shell: ShellState; tab?: Row; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const perform = (title: string) => send({ do: "perform", title });
  /** The line under the address while the page can be translated, or is. */
  const translate = $derived(tab?.url && !shell.ring && !shell.peek && shell.translate?.page === tab.id && shell.translate.line ? shell.translate : undefined);
  /** The tab whose address is edited in place. */
  let edits = $state<string>(), copied = $state(0);
  const whose = $derived(tab?.id);
  $effect.pre(() => { void whose; copied = 0; });
  /** [SidebarAddressField.slide] Its words and magnifier slide between their two places as the magnifier comes or goes. */
  let words = $state<HTMLElement>(), magnifier = $state<HTMLElement>(), glass: boolean | undefined;
  $effect(() => {
    const now = !tab?.url || !!shell.ring, was = glass;
    glass = now;
    if (was === undefined || was === now || !words || !moves() || !now && shell.page?.insecure) return;
    for (const e of [words, now ? magnifier : undefined]) e?.animate?.([{ translate: `${now ? -21 : 21}px 0` }, { translate: "0 0" }], { duration: 110, easing: "ease-out" });
    // Back before it had gone, it is in its place again.
    if (now && magnifier) magnifier.style.position = magnifier.style.left = "";
    // [SidebarAddressField.glassArrives] It alone fades.
    if (now) magnifier?.animate?.([{ opacity: 0.4 }, { opacity: 1 }], { duration: 80 });
  });
  /** [SidebarAddressField.glassLeaves] It goes on with the slide, out of the words' way, and is gone halfway. */
  const leaves = (node: HTMLElement) => (Object.assign(node.style, { position: "absolute", left: "11px" }),
    { duration: moves() && !shell.page?.insecure ? 55 : 0, css: (t: number, u: number) => `opacity: ${1 - quadIn(u)}; translate: ${-21 * quadOut(u)}px 0` });
  const editing = $derived(shell.editAddress !== undefined && !!tab && edits === tab.id);
  function press() {
    if (shell.editAddress !== undefined && tab?.url) edits = tab.id;
    else send({ do: "address" });
  }
</script>

{#if editing}<div class="address editing" data-address><AddressEdit id={tab!.id} url={shell.editAddress!} ends={() => (edits = undefined)} {send} /></div>{:else}
<button data-address data-pins class={["address", { empty: !tab?.url || shell.ring, translate, asking: shell.permission || shell.siteControls }]} onclick={press} oncontextmenu={(e) => { if (tab?.url && !shell.ring) { e.preventDefault(); open(addressMenu(tab, shell.tipKeys), e.clientX, e.clientY); } }}>
  {#if !tab?.url || shell.ring}<i class="glass" bind:this={magnifier} out:leaves><Icon name="search" size={14} line={1.4} /></i>{:else if shell.page?.insecure}
    <!-- [SidebarAddressField.lockSymbol]: http, off this computer. -->
    <svg class="lock" width="12" height="12" viewBox="0 0 12 12" fill="currentColor" role="img" aria-label={t("Not Secure")}><path d="M3.700 5V3.500a2.300 2.300 0 0 1 4.400-.9" fill="none" stroke="currentColor" stroke-width="1.400" /><path d="M2.900 5h5L2 11.200a1 1 0 0 1-.1-.4V6a1 1 0 0 1 1-1ZM9.700 5.700 4.200 11.500h4.900a1 1 0 0 0 1-1V6.400a1 1 0 0 0-.4-.7Z" /><path d="M10.800 1.300 1.200 11.300" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" /></svg>{/if}<span bind:this={words}>{#if translate}<i>{shownAddress(tab!.url!)}</i>
    <!-- [TranslateURLLine] -->
    <span class="line" role="button" tabindex="-1" onkeydown={() => {}} onclick={(e) => { e.stopPropagation(); send({ do: "translate", title: "open", id: tab!.id, on: true }); }}>{shell.sidebarWidth < 212 ? translate.narrow : translate.line}</span>
  {:else}{tab?.url && !shell.ring ? shownAddress(tab.url) : t("Search...")}{/if}</span>
  {#if tab?.url && !shell.ring}
    <Popups id={shell.peek?.id ?? tab.id} {open} />
    {#if shell.sidePins && !shell.sidePins.grid}{#each shell.sidePins.tiles as pin (pin.id)}<span class="sites"><SidePin {pin} {send} {open} /></span>{/each}{/if}
    <span class="link" role="button" tabindex="-1" aria-label={t("Copy Link")} title={t("Copy Link")} onkeydown={() => {}}
      onclick={(e) => { e.stopPropagation(); copied++; perform("copyURL"); }}><CopyLink n={copied} drawn={16.3} /></span>
    <span class="sites" data-sites role="button" tabindex="-1" aria-label={t("Site Control Center")} title={t("Site Control Center")} onkeydown={() => {}}
      onclick={(e) => { e.stopPropagation(); send({ do: "siteControls", on: true }); }}>{#if shell.boosted}<BoostSparks button />{:else}<BarGlyph name="sites" />{/if}</span>
    {#if shell.page?.reader !== undefined}<span class="sites" role="button" tabindex="-1" aria-label={shell.page.reader ? t("Hide Reader") : t("Show Reader")} title={shell.page.reader ? t("Hide Reader") : t("Show Reader")} onkeydown={() => {}}
      onclick={(e) => { e.stopPropagation(); perform("readerMode"); }}><Icon name="reader" size={15} filled={shell.page.reader} /></span>{/if}
  {/if}
</button>{/if}

<style>
  .address { position: relative; display: flex; align-items: center; gap: 9px; flex: none; height: var(--addressHeight); margin: 2px 8px 8px; padding: 0 4px 0 13px; border-radius: var(--fieldCorner); background: var(--pill); color: var(--address);
             font-size: 13px; transition: background 0.15s; overflow: hidden; }
  .address.editing { padding-right: 13px; background: var(--pillHover); }
  .address:hover { background: var(--pillHover); }
  /* [DeveloperBarAddress.insecureRed]; the address stays 34 px in. */
  .lock { flex: none; margin-left: -1px; color: rgb(211 97 77); }
  .glass { display: flex; flex: none; color: var(--placeholder); }
  .address.empty { padding-left: 11px; color: var(--placeholder); font-weight: 500; }
  .address > span:first-of-type { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; mask-image: linear-gradient(to left, transparent, #000 16px); }
  /* Baselines 14 and 30 down the field, the line at 80 % of the ink. */
  .translate > span:first-of-type { align-self: stretch; }
  .translate i, .line { display: block; font-style: normal; line-height: 16px; }
  .translate i { margin-top: 1.5px; color: var(--secondary); }
  .line { width: fit-content; max-width: 100%; font-size: 12px; color: color-mix(in srgb, var(--ink, currentColor) 80%, transparent); }
  .line:hover { text-decoration: underline; text-underline-offset: 1px; }
  /* They fade both ways, the address under them until they have gone. */
  .link, .sites { display: none; opacity: 0; transition: opacity 0.15s, display 0.15s allow-discrete; place-items: center; width: 28px; height: 28px; border-radius: 8px; color: var(--secondary); }
  :global(aside:hover) .link, :global(aside:hover) .sites, .address:hover .link, .asking .link, .asking .sites { display: grid; opacity: 1; @starting-style { opacity: 0; } }
  .link:hover, .sites:hover { background: var(--hover); }
</style>
