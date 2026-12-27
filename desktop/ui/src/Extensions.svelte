<!-- Settings ▸ Extensions (ExtensionsPane.swift): what the profiles share, each profile's own, and the ways to add one; Share across Profiles…
     (ShareAcrossProfilesSheet.swift, 380 wide) over it. -->
<script lang="ts">
  import { untrack, type Snippet } from "svelte";
  import { t } from "./l10n";
  import type { Command, ExtensionRow, ExtensionsState, PluginsState } from "./host";
  import { dim, drop, undim } from "./sheets";

  let { list, plugins, send, cards }: { list: ExtensionsState; plugins?: PluginsState; send: (c: Command) => void; cards?: Snippet } = $props();
  const act = (title: string, more: { url?: string; text?: string; on?: boolean } = {}) => send({ do: "extensionList", title, ...more });
  /** The shared one whose Profiles menu is open. */
  let open = $state<string>();
  let picked = $state<string[]>([]);
  const sheet = $derived(list.sheet), others = $derived(sheet?.profiles.filter((p) => !p.off).map((p) => p.folder) ?? []);
  const all = $derived(others.every((f) => picked.includes(f)));
  $effect(() => { if (sheet?.id) untrack(() => { picked = sheet!.profiles.filter((p) => p.on && !p.off).map((p) => p.folder); }); });
  const focus = (node: HTMLElement): void => { if (!node.contains(document.activeElement)) node.focus(); };
  function away(e: PointerEvent) { if (open && !(e.target as Element).closest?.(".profiles")) open = undefined; }
  function key(e: KeyboardEvent) {
    if (e.key !== "Escape" || !(open || sheet)) return;
    e.preventDefault(); e.stopPropagation();
    if (open) open = undefined; else act("closeSheet");
  }
</script>

<svelte:window onpointerdowncapture={away} onkeydowncapture={key} />

{#snippet line(r: ExtensionRow)}
  <div class="setting">
    {#if r.logo}<img src="data:image/png;base64,{r.logo}" width="32" height="32" alt="" />
    {:else}<svg class="logo" width="32" height="32" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true"><path transform="translate(48 48) scale(.625)" d="M165.78,224H208a16,16,0,0,0,16-16V170.35A8,8,0,0,0,212.94,163a23.37,23.37,0,0,1-8.94,1.77c-13.23,0-24-11.1-24-24.73s10.77-24.73,24-24.73a23.37,23.37,0,0,1,8.94,1.77A8,8,0,0,0,224,109.65V72a16,16,0,0,0-16-16H171.78a35.36,35.36,0,0,0,.22-4,36,36,0,0,0-72,0,35.36,35.36,0,0,0,.22,4H64A16,16,0,0,0,48,72v32.22a35.36,35.36,0,0,0-4-.22,36,36,0,0,0,0,72,35.36,35.36,0,0,0,4-.22V208a16,16,0,0,0,16,16h42.22" /></svg>{/if}
    <span><b>{r.name} {r.version}</b>{#if r.description}<small class="two">{r.description}</small>{/if}{#each r.lines as l (l)}<small>{l}</small>{/each}</span>
    {#if r.on !== undefined}<input type="checkbox" role="switch" checked={r.on} aria-label={t("Turn %@ on or off in every profile it is shared with", r.name)} title={t("On or off in every profile it is shared with")} onchange={(e) => act("switch", { url: r.id, on: e.currentTarget.checked })} />{/if}
    {#if r.menu}
      <div class="profiles">
        <button class="plain" aria-haspopup="menu" aria-expanded={open === r.id} onclick={() => (open = open === r.id ? undefined : r.id)}>{t("Profiles")} ⌄</button>
        {#if open === r.id}
          <div class="menu" role="menu" tabindex="-1" aria-label={t("Profiles")} {@attach focus}>
            {#each r.menu as p (p.folder)}<button role="menuitemcheckbox" aria-checked={p.on} disabled={p.off} onclick={() => { open = undefined; act("include", { url: r.id, text: p.folder, on: !p.on }); }}><i>{p.on ? "✓" : ""}</i>{p.title}</button>{/each}
            <hr />
            <button role="menuitem" disabled={!r.canStop} onclick={() => { open = undefined; act("stop", { url: r.id }); }}><i></i>{r.stop}</button>
          </div>
        {/if}
      </div>
    {/if}
    {#if r.shares}<button class="plain" aria-label="{t("Share across Profiles…")} {r.name}" onclick={() => act("sheet", { url: r.id, text: r.profile })}>{t("Share across Profiles…")}</button>{/if}
    <button class="plain" aria-label={t("Remove %@", r.name)} onclick={() => act("remove", { url: r.id, ...(r.profile ? { text: r.profile } : {}) })}>{t("Remove…")}</button>
  </div>
{/snippet}

<div class="body">
  {#each list.sections as section, i (`${i} ${section.title}`)}
    <h2 class="over">{section.title}</h2>
    <div class="card">{#each section.rows as r (r.id)}{@render line(r)}{/each}</div>
  {:else}
    <h2 class="over">{t("Installed extensions")}</h2>
    <div class="card"><p class="none">{t("No extensions installed. Add one from the Chrome Web Store, a signed .crx file, or an unpacked extension folder (the kind Chrome’s “Load unpacked” takes).")}</p></div>
  {/each}
  <div class="ways">
    <button class="plain" onclick={() => act("addFolder")}>{t("Add Unpacked Extension…")}</button>
    <button class="plain" onclick={() => act("addFile")}>{t("Install from .crx File…")}</button>
  </div>
  <button class="plain manager" onclick={() => act("manager")}>{t("Open Chrome’s Extension Manager")}</button>
  {#if list.problem}<p class="foot failed" role="alert">{list.problem}</p>{/if}
  {@render cards?.()}
  <!-- PluginsPane.swift. -->
  {#if plugins}<section aria-label={t("Live folder plugins")}>
    <h2 class="over">{t("Live folder plugins")}</h2>
    <div class="card">
      {#each plugins.rows as p (p.id)}
        <div class="setting"><span><b>{p.name} {p.version}</b><small>{p.own ? t("Built-in") : t("Installed plugin")}</small></span>
          {#if !p.own}<button class="plain" disabled={plugins.busy} aria-label={t("Remove %@", p.name)} onclick={() => send({ do: "plugins", title: "remove", url: p.id })}>{t("Remove…")}</button>{/if}
          <input type="checkbox" role="switch" disabled={plugins.busy} aria-label={t("Enable %@", p.name)} checked={p.on} onchange={(e) => send({ do: "plugins", title: "turn", url: p.id, on: e.currentTarget.checked })} /></div>
      {:else}<p class="none">{t("No plugins installed.")}</p>{/each}
    </div>
    <div class="ways">
      {#if plugins.adds}<button class="plain" disabled={plugins.busy} onclick={() => send({ do: "plugins", title: "add" })}>{t("Add Plugin…")}</button>{/if}<span></span>
      <button class="plain" disabled={plugins.busy} onclick={() => send({ do: "plugins", title: "reload" })}>{t("Reload Plugins")}</button>
    </div>
    <p class="foot">{t("Create folders from the sidebar’s Live Folders menu. Disabling or removing a plugin keeps its existing folders and tabs.")}</p>
    {#each plugins.problems as problem, i (i)}<p class="foot failed" role="alert">{problem}</p>{/each}
  </section>{/if}
</div>

{#if sheet}
  <div class="veil" role="presentation" in:dim out:undim>
    <div class="sheet" role="dialog" in:drop aria-label={sheet.title} tabindex="-1" {@attach focus}>
      <b>{sheet.title}</b>
      <p>{sheet.message}</p>
      {#each sheet.profiles as p (p.folder)}<label><input type="checkbox" class="box" disabled={p.off} checked={p.off || picked.includes(p.folder)} onchange={(e) => (picked = e.currentTarget.checked ? [...picked, p.folder] : picked.filter((f) => f !== p.folder))} />{p.title}</label>{/each}
      <footer>
        <button class="plain" disabled={!others.length} onclick={() => (picked = all ? [] : [...others])}>{all ? t("Select None") : t("Select All")}</button><span></span>
        <button class="plain" onclick={() => act("closeSheet")}>{t("Cancel")}</button>
        <button class="plain main" disabled={!picked.length} onclick={() => act("share", { url: sheet.id, text: [sheet.home, ...picked].join("\n") })}>{t("Share")}</button>
      </footer>
    </div>
  </div>
{/if}

<style>
  .body { flex: 1; min-width: 0; min-height: 0; box-sizing: border-box; overflow-y: auto; scrollbar-width: thin; scrollbar-gutter: stable both-edges; padding: 20px 54px; }
  .over { margin: 0 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .card { margin-bottom: 20px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .setting { display: flex; align-items: center; gap: 8px; margin: 0 10px; padding: 10px 0; }
  .setting:not(:first-child) { border-top: 1px solid var(--line); }
  .setting > span { flex: 1; min-width: 0; }
  .setting > img, .logo { flex: none; align-self: flex-start; margin-right: 2px; object-fit: contain; }
  .logo { color: var(--dim); }
  b { display: block; font-weight: 400; }
  small { display: block; margin-top: 2px; font-size: 11px; color: var(--dim); }
  .two { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; line-clamp: 2; overflow: hidden; }
  .none { margin: 0; padding: 10px; color: var(--dim); }
  .manager { margin-bottom: 20px; }
  .ways { display: flex; gap: 8px; margin: -12.5px 0 7.5px; }
  .foot { margin: 8px 10px 0; font-size: 11px; }
  .failed { color: light-dark(#ff3b30, #ff453a); }
  .plain { flex: none; height: 22px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.08); }
  .plain:disabled, .menu button:disabled { opacity: 0.45; }
  .main { color: #fff; background: var(--accent); }
  [role=switch] { appearance: none; position: relative; flex: none; width: 26px; height: 15px; margin: 0; border-radius: 8px; background: light-dark(rgb(0 0 0 / 0.16), rgb(255 255 255 / 0.2)); transition: background 0.15s; }
  [role=switch]::after { content: ""; position: absolute; left: 1px; top: 1px; width: 13px; height: 13px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgb(0 0 0 / 0.25); transition: translate 0.15s; }
  [role=switch]:checked { background: var(--accent); }
  [role=switch]:checked::after { translate: 11px; }
  .profiles { position: relative; flex: none; }
  .menu { position: absolute; right: 0; top: 26px; z-index: 2; min-width: 180px; padding: 5px; border-radius: 7px; outline: 0; background: light-dark(#f6f6f6, #323234); box-shadow: 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)), 0 8px 24px rgb(0 0 0 / 0.3); }
  .menu button { display: flex; align-items: center; width: 100%; height: 22px; padding: 0 10px 0 4px; border-radius: 4px; text-align: left; white-space: nowrap; }
  .menu button:not(:disabled):is(:hover, :focus-visible) { color: #fff; background: var(--accent); }
  .menu i { width: 18px; font-style: normal; text-align: center; }
  .menu hr { height: 1px; margin: 5px 9px; border: 0; background: var(--line); }
  .veil { position: absolute; inset: 0; z-index: 3; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; box-sizing: border-box; width: 380px; padding: 20px; border-radius: 10px; outline: 0; background: light-dark(#ececec, #282828); box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .sheet > b { font-weight: 700; }
  .sheet p { margin: 12px 0; font-size: 12px; color: var(--dim); }
  .sheet label { display: flex; align-items: center; gap: 6px; height: 22px; }
  .box { margin: 0; accent-color: var(--accent); }
  footer { display: flex; gap: 8px; margin-top: 12px; }
  footer span { flex: 1; }
</style>
