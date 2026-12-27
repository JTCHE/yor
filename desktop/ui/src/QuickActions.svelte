<!-- Settings ▸ Command bar ▸ Quick Actions ▸ Edit… (QuickActionsView.swift, 508 wide, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import type { Command, QuickActionsState } from "./host";
  import { dim, drop, undim } from "./sheets";

  let { actions, send }: { actions: QuickActionsState; send: (c: Command) => void } = $props();
  let editing = $state<string>();
  let alias = $state(""), url = $state(""), kind = $state<"url" | "script">("url");
  let script = $state(untrack(() => actions.template));
  /** A pick of another kind takes the problem away until the next save. */
  let quiet = $state(false);
  let field = $state<HTMLInputElement>();
  const close = () => send({ do: "quickActions", title: "close" });
  function edit(row?: QuickActionsState["rows"][number]) {
    [editing, alias, url, script, kind] = [row?.alias, row?.alias ?? "", row?.url ?? "", row?.script ?? actions.template, row?.script === undefined ? "url" : "script"];
    quiet = true;
    field?.focus();
  }
  function save() {
    quiet = false;
    send({ do: "quickActions", title: "save", name: alias, ...(editing ? { path: editing } : {}), ...(kind === "url" ? { url } : { text: script }) });
  }
  let taken = untrack(() => actions.taken);
  $effect(() => { if (actions.taken !== taken) { taken = actions.taken; untrack(() => edit()); } });
  const focus = (node: HTMLElement): void => { node.focus(); };
  const ready = $derived(alias !== "" && (kind === "url" ? url : script).trim() !== "");
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }} />

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={t("Quick Actions")}><form onsubmit={(e) => { e.preventDefault(); if (ready) save(); }}>
    <header><span><b>{t("Quick Actions")}</b><small>{t("Type an alias and any arguments in the command bar, then press Return.")}</small></span>
      <button type="button" class="close" aria-label={t("Close")} title={t("Close")} onclick={close}><svg width="15" height="15" viewBox="0 0 15 15" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" aria-hidden="true"><path d="m2 2 11 11M13 2 2 13" /></svg></button></header>
    <div class="line">
      <input class="alias" bind:this={field} {@attach focus} bind:value={alias} aria-label={t("Alias")} placeholder={t("Alias")} spellcheck="false" autocomplete="off" />
      <label>{t("Destination")} <select bind:value={kind} onchange={() => (quiet = true)}><option value="url">{t("URL")}</option><option value="script">{t("JavaScript")}</option></select></label>
      <span></span>
      {#if editing}<button type="button" class="push" onclick={() => edit()}>{t("Cancel")}</button>{/if}
      <button class="push main" disabled={!ready}>{editing ? t("Save") : t("Add")}</button>
    </div>
    {#if kind === "url"}<input bind:value={url} aria-label={t("URL")} placeholder="https://example.com/team" spellcheck="false" autocomplete="off" />
    {:else}
      <textarea bind:value={script} aria-label={t("Quick Action JavaScript")} spellcheck="false"></textarea>
      <small>{t("args: words after the alias · currentURL: page URL or null")}<br />{t("Return an HTTP(S) URL, or null to search normally.")}</small>
    {/if}
    {#if actions.problem && !quiet}<p class="problem" role="alert">{actions.problem}</p>{/if}
    <hr />
    <div class="rows">
      {#each actions.rows as row (row.alias)}
        <div class="row"><b>{row.alias}</b><i>{row.url ?? "JavaScript"}</i>
          <button type="button" aria-label={t("Edit %@", row.alias)} title={t("Edit")} onclick={() => edit(row)}><svg width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" aria-hidden="true"><path d="m2 12 .7-3L9.5 2.2a1.2 1.2 0 0 1 1.7 0l.6.6a1.2 1.2 0 0 1 0 1.7L5 11.3Z" /></svg></button>
          <button type="button" aria-label={t("Remove %@", row.alias)} title={t("Remove")} onclick={() => { send({ do: "quickActions", title: "remove", name: row.alias }); if (editing === row.alias) edit(); }}><svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.5" fill="currentColor" /><path d="M4 7h6" stroke="light-dark(#fff, #282828)" stroke-width="1.4" stroke-linecap="round" /></svg></button></div>
      {:else}<p class="none">{t("Add an alias above. Quick Actions stay on this computer.")}</p>{/each}
    </div>
  </form></div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  form { display: flex; flex-direction: column; gap: 14px; }
  .sheet { box-sizing: border-box; width: min(508px, 100% - 32px); max-height: calc(100% - 32px); overflow-y: auto; padding: 24px; border-radius: 10px; font-size: 13px; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  header, .line, .row { display: flex; align-items: center; gap: 8px; }
  span { flex: 1; min-width: 0; }
  header b { display: block; }
  small { font-size: 11px; color: var(--dim); }
  input, textarea, select { box-sizing: border-box; height: 24px; padding: 0 6px; border: 0; border-radius: 5.5px; outline: 0; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  input, textarea { user-select: text; }
  input:focus, textarea:focus { box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 50%, transparent); }
  textarea { flex: none; height: 160px; padding: 8px; resize: none; font: 12px/1.5 ui-monospace, monospace; }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  .alias { width: 100px; }
  .push { height: 24px; padding: 0 12px; border-radius: 6px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  .main { color: #fff; background: var(--accent); }
  .main:disabled { opacity: 0.45; }
  .close { display: grid; place-items: center; width: 32px; height: 32px; color: var(--dim); }
  .problem { margin: 0; font-size: 11px; color: light-dark(#ff3b30, #ff453a); }
  hr { width: 100%; margin: 0; border: 0; border-top: 1px solid var(--line); }
  .rows { flex: none; height: 156px; overflow-y: auto; scrollbar-width: thin; padding: 0 4px; }
  .row + .row { margin-top: 12px; }
  .row b, .row i { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-weight: 400; font-style: normal; }
  .row b { flex: none; width: 100px; }
  .row i { flex: 1; color: var(--dim); }
  .row button { display: grid; place-items: center; width: 18px; height: 18px; color: var(--dim); }
  .none { display: grid; place-content: center; height: 100%; margin: 0; font-size: 12px; text-align: center; color: var(--dim); }
</style>
