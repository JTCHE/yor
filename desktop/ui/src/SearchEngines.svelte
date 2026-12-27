<!-- CustomSearchEngineRows: the engines added, each with a pencil and a remove button, then a field that adds one. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, EnginesState } from "./host";

  let { engines, send }: { engines: EnginesState; send: (c: Command) => void } = $props();
  let address = $state(""), editing = $state<string>(), name = $state(""), keyword = $state("");
  const canAdd = $derived(address.includes("%s"));
  let taken: number | undefined;
  $effect(() => {
    // One was added or changed: its fields are done with.
    if (taken !== undefined && taken !== engines.taken) { if (site) site = undefined; else if (editing) editing = undefined; else address = ""; }
    taken = engines.taken;
  });
  const add = () => { if (canAdd) { editing = undefined; send({ do: "engine", title: "add", url: address }); } };
  const stop = () => { editing = undefined; send({ do: "engine", title: "clear" }); };
  const save = (id: string) => send({ do: "engine", title: "edit", id, name, keyword });
  // [SiteShortcutRows] the sites Tab searches, closed until clicked.
  let sites = $state(false), site = $state<string>(), place = $state("");
  const saveSite = (host: string) => send({ do: "engine", title: "site", url: place, keyword: host });
  const stopSite = () => { site = undefined; send({ do: "engine", title: "clear" }); };
  const enter = (run: () => void, leave?: () => void) => (e: KeyboardEvent) => {
    if (e.key === "Enter") run();
    else if (e.key === "Escape" && leave) { e.preventDefault(); leave(); }
  };
</script>

{#snippet pencil()}<svg width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" aria-hidden="true"><path d="M9.600 1.900 12.100 4.400 4.700 11.800 1.700 12.300 2.200 9.300ZM8 3.500 10.500 6" /></svg>{/snippet}

{#if engines.blocked}
  <div class="row col" role="alertdialog" aria-label={t("Turn off the extension")}>
    <b>{t("“%@” sets your search engine", engines.blocked.name)}</b>
    <small>{t("Turn it off to search with %@. You can turn it on again in Extensions.", engines.blocked.engine)}</small>
    <div class="line end"><button onclick={() => send({ do: "engine", title: "cancel" })}>{t("Cancel")}</button><button onclick={() => send({ do: "engine", title: "turnOff" })}>{t("Turn Off")}</button></div>
  </div>
{/if}
{#each engines.list as e (e.id)}
  {#if editing === e.id}
    <div class="row col">
      <div class="line"><input aria-label={t("Name")} placeholder={t("Name")} bind:value={name} spellcheck="false" onkeydown={enter(() => save(e.id), stop)} />
        <input class="keyword" aria-label={t("Keyword")} placeholder={t("Keyword")} bind:value={keyword} spellcheck="false" onkeydown={enter(() => save(e.id), stop)} /></div>
      {#if engines.problem}<small class="problem" role="alert">{engines.problem}</small>{/if}
      <div class="line"><small class="fill cut">{e.address}</small><button onclick={stop}>{t("Cancel")}</button><button onclick={() => save(e.id)}>{t("Save")}</button></div>
    </div>
  {:else}
    <div class="row" title={e.address}>
      <span class="fill cut">{e.name} <small>{e.keyword}</small></span>
      <button class="bare" aria-label={t("Edit %@", e.name)} title={t("Change the name and the keyword")} onclick={() => { send({ do: "engine", title: "clear" }); site = undefined; [editing, name, keyword] = [e.id, e.name, e.keyword]; }}>
        {@render pencil()}</button>
      <button class="bare" aria-label={t("Remove %@", e.name)} title={t("Remove")} onclick={() => { if (editing === e.id) editing = undefined; send({ do: "engine", title: "remove", id: e.id }); }}>
        <svg width="15" height="15" viewBox="0 0 15 15" aria-hidden="true"><circle cx="7.500" cy="7.500" r="6.500" fill="currentColor" /><path d="M4.500 7.500h6" stroke="light-dark(#fff, #333)" stroke-width="1.500" stroke-linecap="round" /></svg></button>
    </div>
  {/if}
{/each}
<div class="row col">
  <span>{t("Add a search engine")}</span>
  <small>{t("Its address, with %%s where the search words go. Every profile gets it.")}</small>
  <div class="line"><input aria-label={t("Address")} placeholder="https://example.com/search?q=%s" bind:value={address} spellcheck="false" onkeydown={enter(add)} /><button disabled={!canAdd} onclick={add}>{t("Add")}</button></div>
  {#if !editing && !site}{#if engines.problem}<small class="problem" role="alert">{engines.problem}</small>{:else if address.trim() && !canAdd}<small>{engines.hint}</small>{/if}{/if}
</div>
<button class="row sites" aria-expanded={sites} title={t("The sites you can search with Tab in the command bar")} onclick={() => { sites = !sites; if (site) stopSite(); }}><span class="fill">{t("Site shortcuts")}</span>
  <svg class={{ open: sites }} width="10" height="10" viewBox="0 0 10 10" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3.500 1.500 7 5 3.500 8.500" /></svg></button>
{#if sites}{#each engines.sites as s (s.host)}
  {#if site === s.host}
    <div class="row col">
      <input aria-label={t("Address")} bind:value={place} spellcheck="false" onkeydown={enter(() => saveSite(s.host), stopSite)} />
      {#if engines.problem && engines.problemHost === s.host}<small class="problem" role="alert">{engines.problem}</small>{/if}
      <div class="line"><small class="fill cut">{s.name}</small><button onclick={stopSite}>{t("Cancel")}</button><button onclick={() => saveSite(s.host)}>{t("Save")}</button></div>
    </div>
  {:else}
    <div class="row" title={s.address}>
      <span class="fill cut">{s.name} <small>{s.changed ? s.address : s.host}</small></span>
      {#if s.changed}<button aria-label={t("Reset %@ to default", s.name)} title={t("Reset to default")} onclick={() => send({ do: "engine", title: "siteReset", keyword: s.host })}>{t("Reset")}</button>{/if}
      <button class="bare" aria-label={t("Edit %@", s.name)} title={t("Change the address")} onclick={() => { send({ do: "engine", title: "clear" }); [editing, site, place] = [undefined, s.host, s.address]; }}>{@render pencil()}</button>
    </div>
  {/if}
{/each}{/if}

<style>
  .row { display: flex; align-items: center; gap: 8px; margin: 0 10px; padding: 9px 0; border-top: 1px solid var(--line); }
  .col { flex-direction: column; align-items: stretch; gap: 6px; padding: 10px 0; }
  .line { display: flex; align-items: center; gap: 6px; }
  .end { justify-content: flex-end; }
  .fill { flex: 1; min-width: 0; }
  .cut { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  b { font-weight: 600; }
  small { font-size: 11px; color: var(--dim); }
  .problem { color: light-dark(#ff3b30, #ff453a); }
  input { flex: 1; min-width: 0; height: 24px; padding: 0 7px; border: 0; outline: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); user-select: text; background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: inset 0 0 0 1px var(--line); }
  input:focus { box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 45%, transparent); }
  .keyword { flex: none; width: 110px; }
  button { height: 24px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  button:disabled { opacity: 0.45; }
  .sites { width: calc(100% - 20px); height: auto; border-radius: 0; text-align: left; background: none; box-shadow: none; border-top: 1px solid var(--line); }
  .sites svg { flex: none; color: var(--dim); transition: rotate 0.15s; }
  .sites svg.open { rotate: 90deg; }
  .bare { display: grid; place-items: center; width: 22px; padding: 0; background: none; box-shadow: none; color: var(--dim); }
</style>
