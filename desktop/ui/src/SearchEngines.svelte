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
    if (taken !== undefined && taken !== engines.taken) { if (editing) editing = undefined; else address = ""; }
    taken = engines.taken;
  });
  const add = () => { if (canAdd) { editing = undefined; send({ do: "engine", title: "add", url: address }); } };
  const stop = () => { editing = undefined; send({ do: "engine", title: "clear" }); };
  const save = (id: string) => send({ do: "engine", title: "edit", id, name, keyword });
  const enter = (run: () => void, leave?: () => void) => (e: KeyboardEvent) => {
    if (e.key === "Enter") run();
    else if (e.key === "Escape" && leave) { e.preventDefault(); leave(); }
  };
</script>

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
      <button class="bare" aria-label={t("Edit %@", e.name)} title={t("Change the name and the keyword")} onclick={() => { send({ do: "engine", title: "clear" }); [editing, name, keyword] = [e.id, e.name, e.keyword]; }}>
        <svg width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" aria-hidden="true"><path d="M9.600 1.900 12.100 4.400 4.700 11.800 1.700 12.300 2.200 9.300ZM8 3.500 10.500 6" /></svg></button>
      <button class="bare" aria-label={t("Remove %@", e.name)} title={t("Remove")} onclick={() => { if (editing === e.id) editing = undefined; send({ do: "engine", title: "remove", id: e.id }); }}>
        <svg width="15" height="15" viewBox="0 0 15 15" aria-hidden="true"><circle cx="7.500" cy="7.500" r="6.500" fill="currentColor" /><path d="M4.500 7.500h6" stroke="light-dark(#fff, #333)" stroke-width="1.500" stroke-linecap="round" /></svg></button>
    </div>
  {/if}
{/each}
<div class="row col">
  <span>{t("Add a search engine")}</span>
  <small>{t("Its address, with %%s where the search words go. Every profile gets it.")}</small>
  <div class="line"><input aria-label={t("Address")} placeholder="https://example.com/search?q=%s" bind:value={address} spellcheck="false" onkeydown={enter(add)} /><button disabled={!canAdd} onclick={add}>{t("Add")}</button></div>
  {#if !editing}{#if engines.problem}<small class="problem" role="alert">{engines.problem}</small>{:else if address.trim() && !canAdd}<small>{engines.hint}</small>{/if}{/if}
</div>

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
  .bare { display: grid; place-items: center; width: 22px; padding: 0; background: none; box-shadow: none; color: var(--dim); }
</style>
