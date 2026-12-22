<!-- Settings ▸ System ▸ Environment ▸ Always keep these sites active ▸ Sites… (KeepActiveSitesView.swift, 508 × 440, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, KeepActiveState } from "./host";

  let { list, send }: { list: KeepActiveState; send: (c: Command) => void } = $props();
  const act = (title: string, more: { id?: string; url?: string; on?: boolean } = {}) => send({ do: "keepActive", title, ...more });
  // A field being typed in tells its site when it is left.
  const close = () => { (document.activeElement as HTMLElement | null)?.blur(); act("close"); };
  const focus = (node: HTMLElement): void => { node.focus(); };
  function add(select: HTMLSelectElement) {
    act("add", { url: select.value === "type" ? "" : select.value.slice(1) });
    select.value = "";
  }
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }} />

<div class="veil" role="presentation">
  <div class="sheet" role="dialog" aria-label={t("Always keep these sites active")} tabindex="-1" {@attach focus}>
    <header>
      <div><h2>{t("Always keep these sites active")}</h2><small>{t("Their tabs stay in memory and keep running while hidden.")}</small></div>
      <select aria-label={t("Add Site")} value="" onchange={(e) => add(e.currentTarget)}>
        <option value="" hidden>{t("Add Site")}</option><option value="type">{t("Type an Address")}</option>
        {#if list.open.length}<optgroup label={t("Currently Open Sites")}>{#each list.open as host (host)}<option value="={host}">{host}</option>{/each}</optgroup>{/if}
      </select>
      <button aria-label={t("Close")} title={t("Close")} onclick={close}><svg width="13" height="13" viewBox="0 0 13 13" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" aria-hidden="true"><path d="m2 2 9 9M11 2l-9 9" /></svg></button>
    </header>
    <div class="scroll">
      {#each list.sites as s (s.id)}
        <div class="site">
          <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.200" aria-hidden="true"><circle cx="8" cy="8" r="6.300" /><path d="M1.700 8h12.600M8 1.700c3.400 3.700 3.400 8.900 0 12.600M8 1.700c-3.400 3.700-3.400 8.900 0 12.600" /></svg>
          <input aria-label={t("Address")} placeholder="example.com" spellcheck="false" autocomplete="off" value={s.host} onchange={(e) => act("host", { id: s.id, url: e.currentTarget.value })} {@attach (node) => { if (!s.host) node.focus(); }} />
          <select aria-label={t("Scope")} value={s.subdomains ? "on" : "off"} onchange={(e) => act("subdomains", { id: s.id, on: e.currentTarget.value === "on" })}><option value="on">{t("and its subdomains")}</option><option value="off">{t("this address only")}</option></select>
          <button aria-label={t("Remove %@", s.host)} title={t("Remove")} onclick={() => act("remove", { id: s.id })}><svg width="15" height="15" viewBox="0 0 15 15" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" aria-hidden="true"><circle cx="7.500" cy="7.500" r="6.400" /><path d="M4.500 7.500h6" /></svg></button>
        </div>
      {:else}<p class="empty">{t("Tabs on the sites you add here are never put to sleep or frozen, however long they stay hidden.")}</p>{/each}
    </div>
    <p class="foot">{t("“example.com” with its subdomains also covers app.example.com, never notexample.com. The same list is at chrome://settings/performance.")}</p>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; width: min(508px, 100% - 32px); height: min(440px, 100% - 32px); border-radius: 10px; overflow: hidden; outline: 0; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  header { display: flex; align-items: center; gap: 12px; flex: none; box-sizing: border-box; height: 76px; padding: 0 20px; border-bottom: 1px solid var(--line); }
  header div { flex: 1; min-width: 0; }
  h2 { margin: 0; font-size: 13px; font-weight: 700; }
  small { display: block; margin-top: 3px; font-size: 11px; color: var(--dim); }
  .scroll { flex: 1; min-height: 0; overflow-y: auto; padding: 20px; }
  .site { display: flex; align-items: center; gap: 12px; }
  .site + .site { margin-top: 12px; }
  svg { flex: none; color: var(--dim); }
  input, select { box-sizing: border-box; height: 24px; padding: 0 7px; border: 0; outline: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: inset 0 0 0 1px var(--line); }
  input { width: 200px; user-select: text; }
  .site select { width: 160px; }
  input:focus, select:focus-visible { box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 45%, transparent); }
  button { display: grid; place-items: center; width: 24px; height: 24px; padding: 0; border-radius: 5.5px; }
  .site button { margin-left: auto; }
  button:hover { background: var(--line); }
  p { margin: 0; color: var(--dim); }
  .empty { padding: 60px 40px; text-align: center; font-size: 12px; }
  .foot { padding: 12px 20px 16px; font-size: 11px; border-top: 1px solid var(--line); }
</style>
