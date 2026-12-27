<!-- Settings ▸ Privacy ▸ Block lists ▸ Advanced… (PrivacyPane.swift's BlockListsSheet, 560 × 480, over the pane). -->
<script lang="ts">
  import { untrack } from "svelte";
  import { t } from "./l10n";
  import type { BlockListRow, BlockListsState, Command } from "./host";
  import { dim, drop, undim } from "./sheets";

  let { lists, send }: { lists: BlockListsState; send: (c: Command) => void } = $props();
  const act = (title: string, more: { url?: string; on?: boolean } = {}) => send({ do: "blockLists", title, ...more });
  // Done keeps what is typed; Escape leaves it, and Cancel drops it [BlockListsSheetState.done].
  const save = () => { if (draft !== undefined && changed) act("personal", { url: draft }); draft = undefined; };
  const close = () => act("close");
  /** Opened or shut by hand; else as the category is. */
  let turned = $state<Record<string, boolean>>({});
  let adding = $state(false), address = $state(""), draft = $state<string>();
  const changed = $derived(draft?.trimEnd() !== lists.personal.trimEnd());
  let taken: number | undefined, asked: number | undefined;
  // Edit Ad Block Filters…: one that is open keeps its text.
  $effect(() => {
    if (lists.edits === undefined || lists.edits === asked) return;
    asked = lists.edits;
    untrack(() => { draft ??= lists.personal; });
  });
  $effect(() => {
    if (taken !== undefined && taken !== lists.taken) { adding = false; address = ""; }
    taken = lists.taken;
  });
  const add = () => { if (address.trim()) act("add", { url: address }); };
  const focus = (node: HTMLElement): void => { node.focus(); };
  /** On the empty line after the last filter. The sheet takes the keys as it opens, before. */
  const write = (node: HTMLTextAreaElement): void => { queueMicrotask(() => { node.focus(); node.setSelectionRange(node.value.length, node.value.length); node.scrollIntoView?.({ block: "center" }); }); };
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); if (adding) adding = false; else if (draft !== undefined) draft = undefined; else close(); } }} />

{#snippet row(r: BlockListRow)}
  <div class="row" title={r.id}>
    <span class="fill"><b>{r.name}</b>{#if r.detail}<small>{r.detail}</small>{/if}
      {#if r.failure}<small class="problem">{r.failure}</small>{/if}{#if r.count}<small class="count">{r.count}</small>{/if}</span>
    {#if r.fetching}<i class="spinner" role="progressbar" aria-label={t("Updating %@", r.name)}></i>{/if}
    {#if r.removable}<button class="bare" aria-label={t("Remove %@", r.name)} title={t("Remove this list")} onclick={() => act("remove", { url: r.id })}>
      <svg width="15" height="15" viewBox="0 0 15 15" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" aria-hidden="true"><circle cx="7.500" cy="7.500" r="6.400" /><path d="M4.500 7.500h6" /></svg></button>{/if}
    <input type="checkbox" role="switch" aria-label={r.name} checked={r.on} onchange={(e) => act("turn", { url: r.id, on: e.currentTarget.checked })} />
  </div>
{/snippet}

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={t("Block lists")} tabindex="-1" {@attach focus}>
    <h2>{t("Block lists")}</h2>
    <div class="scroll">
      <h3>{t("Built-in lists")}</h3>
      <div class="card">{#each lists.builtIn as r (r.id)}{@render row(r)}{/each}</div>
      <h3 class="next">{t("Filter lists")}</h3>
      {#each lists.groups as g (g.title)}
        {const open = $derived(turned[g.title] ?? g.open)}
        <div class="card group">
          <button class="row head" aria-expanded={open} aria-label={t("%@, %@ of %@ selected", g.title, g.selected, g.rows.length)} onclick={() => (turned[g.title] = !open)}>
            <span class="fill medium">{g.title}</span><span class="dim">{t("%@ of %@ selected", g.selected, g.rows.length)}</span>
            <svg class={{ open }} width="6" height="10" viewBox="0 0 6 10" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m1 1 4 4-4 4" /></svg>
          </button>
          {#if open}{#each g.rows as r (r.id)}{@render row(r)}{/each}{/if}
        </div>
      {/each}
      <p>{t("Lists block third-party domains on the pages you visit.")}</p>
      <div class="manage"><h3>{t("Manage lists")}</h3><button disabled={!lists.canUpdate} onclick={() => act("update")}>{t("Update Enabled Lists")}</button><button disabled={adding} onclick={() => { adding = true; address = ""; }}>{t("Add List…")}</button></div>
      {#if lists.custom.length || adding}
        <h3 class="next">{t("Your lists")}</h3>
        <div class="card">
          {#each lists.custom as r (r.id)}{@render row(r)}{/each}
          {#if adding}
            <div class="row"><input class="text fill" aria-label={t("List address")} placeholder="https://example.com/list.txt" spellcheck="false" bind:value={address} {@attach focus} onkeydown={(e) => { if (e.key === "Enter") add(); }} />
              <button onclick={() => act("file")}>{t("Choose File…")}</button><button onclick={() => (adding = false)}>{t("Cancel")}</button><button class="main" disabled={!address.trim()} onclick={add}>{t("Add")}</button></div>
          {/if}
        </div>
      {/if}
      {#if lists.failure}<p class="problem" role="alert">{lists.failure}</p>{/if}
      {#if adding && lists.problem}<p class="problem" role="alert">{lists.problem}</p>{/if}
      <p>{t("Lists update by themselves from their hosts. Filtering stays on this computer.")}</p>
      <h3 class="next">{t("Custom filters")}</h3>
      <div class="card">
        <div class="row"><span class="fill"><b>{t("Use my filters")}</b><small>{t("Apply your saved rules.")}</small></span>
          <input type="checkbox" role="switch" aria-label={t("Use my filters")} checked={lists.personalOn} onchange={(e) => act("turn", { url: "personal", on: e.currentTarget.checked })} /></div>
        <div class="row"><span class="fill"><b>{t("My filters")}</b><small>{t("One domain, network rule, exception or element filter per line.")}</small>{#if lists.personalCount}<small class="count">{lists.personalCount}</small>{/if}</span>
          <button disabled={draft !== undefined} onclick={() => (draft = lists.personal)}>{t("Edit…")}</button></div>
        {#if draft !== undefined}
          <div class="edit"><textarea aria-label={t("Custom filters")} spellcheck="false" bind:value={draft} {@attach write}></textarea>
            <small>{t("To allow network requests on a site, enter @@||example.org^$document.")}</small>
            <div><button onclick={() => (draft = undefined)}>{t("Cancel")}</button><button disabled={!changed} onclick={save}>{t("Save Changes")}</button></div></div>
        {/if}
      </div>
    </div>
    <footer><button class="main" onclick={() => { save(); close(); }}>{t("Done")}</button></footer>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; width: min(560px, 100% - 32px); height: min(480px, 100% - 32px); border-radius: 10px; overflow: hidden; outline: 0; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  h2 { margin: 0; padding: 18px 24px 10px; font-size: 13px; font-weight: 600; border-bottom: 1px solid var(--line); }
  .scroll { flex: 1; min-height: 0; overflow-y: auto; padding: 24px; }
  h3 { margin: 0 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .next { margin-top: 20px; }
  .card { border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .group { margin-bottom: 6px; }
  .row { display: flex; align-items: center; gap: 8px; box-sizing: border-box; margin: 0 10px; padding: 9px 0; }
  .row + .row { border-top: 1px solid var(--line); }
  button.head { width: calc(100% - 20px); height: auto; border-radius: 0; background: none; box-shadow: none; text-align: left; }
  .head svg { color: var(--dim); transition: rotate 0.15s; }
  .head svg.open { rotate: 90deg; }
  .medium { font-weight: 500; }
  .dim { color: var(--dim); font-variant-numeric: tabular-nums; }
  .fill { flex: 1; min-width: 0; }
  b { display: block; font-weight: 400; overflow: hidden; text-overflow: ellipsis; }
  small { display: block; margin-top: 2px; font-size: 11px; color: var(--dim); }
  .count { font-size: 10px; font-variant-numeric: tabular-nums; }
  .problem, p.problem { color: light-dark(#ff3b30, #ff453a); }
  p { margin: 6px 0 0 10px; font-size: 11px; color: var(--dim); }
  .manage { display: flex; align-items: center; gap: 8px; margin-top: 14px; }
  .manage h3 { flex: 1; margin-bottom: 0; }
  button { height: 24px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  button:disabled { opacity: 0.45; }
  .main { color: #fff; background: var(--accent); }
  .bare { display: grid; place-items: center; width: 22px; padding: 0; background: none; box-shadow: none; color: var(--dim); }
  .text, textarea { height: 24px; padding: 0 7px; border: 0; outline: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); user-select: text; background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: inset 0 0 0 1px var(--line); }
  .edit { padding: 0 10px 10px; }
  .edit div { display: flex; gap: 8px; margin-top: 8px; }
  textarea { box-sizing: border-box; display: block; width: 100%; min-height: 84px; padding: 6px 7px; font-family: ui-monospace, monospace; resize: vertical; }
  .text:focus, textarea:focus { box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 45%, transparent); }
  .spinner { width: 12px; height: 12px; border: 1.5px solid var(--line); border-top-color: var(--dim); border-radius: 50%; animation: turn 0.8s linear infinite; }
  @keyframes turn { to { rotate: 1turn; } }
  footer { display: flex; justify-content: flex-end; padding: 16px; border-top: 1px solid var(--line); }
</style>
