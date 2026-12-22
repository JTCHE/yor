<script lang="ts">
  import type { Command, SettingsState, ShortcutRow } from "./host";
  import BlockLists from "./BlockLists.svelte";
  import Icon from "./Icon.svelte";
  import SearchEngines from "./SearchEngines.svelte";

  let { settings, send }: { settings: SettingsState; send: (c: Command) => void } = $props();
  const close = () => send({ do: "closeSettings" });
  let query = $state("");
  let chosen = $state<string>();
  let recording = $state(false);
  const row = $derived(settings.shortcuts?.find((s) => s.id === chosen));
  const groups = $derived.by(() => {
    const words = query.toLowerCase().split(/[\s+]+/).filter(Boolean);
    const found = (settings.shortcuts ?? []).filter((s) => words.every((w) => `${s.name} ${s.keys.join(" ")}`.toLowerCase().includes(w)));
    return [{ title: "Customized Shortcuts", rows: found.filter((s) => s.custom) }, { title: "Default Shortcuts", rows: found.filter((s) => !s.custom) }].filter((g) => g.rows.length);
  });

  /** ShortcutRecorder: Esc cancels, Backspace and Delete leave the command without keys. */
  function record(event: KeyboardEvent, shortcut: ShortcutRow) {
    if (!recording) return;
    event.preventDefault();
    event.stopPropagation();
    if (["Control", "Shift", "Alt", "Meta"].includes(event.key)) return;
    const held = (event.ctrlKey ? 1 : 0) | (event.altKey ? 2 : 0) | (event.shiftKey ? 4 : 0);
    if (!held && event.key === "Escape") recording = false;
    else if (!held && (event.key === "Backspace" || event.key === "Delete")) { recording = false; send({ do: "setShortcut", title: shortcut.id }); }
    else if (held & 3 || event.key === "F12") { recording = false; send({ do: "setShortcut", title: shortcut.id, n: event.keyCode, x: held }); }
  }
  const focus = (node: HTMLElement): void => { node.focus(); };
</script>

<!-- On the window: a field that goes leaves the keyboard to nothing. -->
<svelte:window onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) close(); }} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class="window" role="dialog" aria-label="Settings" tabindex="-1" {@attach focus}>
    <button class="shut" aria-label="Close Settings" onclick={close}><Icon name="close" size={13} line={1.7} /></button>
    <div class="tabs" role="tablist">
      {#each settings.pages as page (page.id)}
        <button role="tab" aria-selected={page.id === settings.page} onclick={() => { recording = false; send({ do: "openSettings", title: page.id }); }}>{page.title}</button>
      {/each}
    </div>
    {#if settings.shortcuts}
      <div class="body shortcuts">
        <div class="list">
          <label class="search"><Icon name="search" size={13} /><input bind:value={query} spellcheck="false" aria-label="Search shortcuts" placeholder="Type a feature name or shortcut (like “Ctrl E”)" /></label>
          <div class="scroll">
            {#each groups as group (group.title)}
              <h3>{group.title}</h3>
              {#each group.rows as s (s.id)}
                <button class={["command", { chosen: s.id === chosen }]} onclick={() => { chosen = s.id; recording = false; }}><span>{s.name}</span><kbd>{s.keys.join("  ") || "---"}</kbd></button>
              {/each}
            {/each}
          </div>
        </div>
        <div class="detail">
          <div class="caps">{#each row ? (row.keys[0]?.split("+") ?? ["", ""]) : ["Ctrl", "☺"] as cap}<span class={["cap", { dim: row && !row.keys.length }]}>{cap}</span>{/each}</div>
          <h2>{row?.name ?? "Custom Shortcuts"}</h2>
          {#if row}
            <button class={["record", { on: recording }]} title="Click, then press the new shortcut. Esc cancels, Backspace removes it."
              onclick={() => (recording = !recording)} onkeydown={(e) => record(e, row)} onkeyup={(e) => { if (recording) e.preventDefault(); }} onblur={() => (recording = false)}>{recording ? "Press keys…" : row.keys.length ? "Change Shortcut" : "Record Shortcut"}</button>
            {#if row.conflicts.length}<p class="conflict">{row.conflicts.length === 1 ? "This shortcut conflicts with another shortcut: " : "This shortcut conflicts with other shortcuts: "}{row.conflicts.join(", ")}</p>{/if}
            {#if row.keys.length}
              <hr />
              <select aria-label="Priority" value={row.priority} onchange={(e) => send({ do: "setShortcutPriority", title: row.id, url: e.currentTarget.value })}>
                {#each settings.priorities ?? [] as p (p.id)}<option value={p.id}>{p.title}</option>{/each}
              </select>
              <p>{settings.priorities?.find((p) => p.id === row.priority)?.subtitle}</p>
            {/if}
          {:else}<p>Change shortcuts for your favorite actions, and even choose whether Cra or a website takes priority.</p>{/if}
          <span class="fill"></span>
          {#if row}<button class="plain" disabled={!row.custom} onclick={() => send({ do: "resetShortcut", title: row.id })}>Reset Shortcut to Default</button>
          {:else}<button class="plain" disabled={!settings.shortcuts.some((s) => s.custom)} onclick={() => send({ do: "resetShortcuts" })}>Reset All Shortcuts</button>{/if}
        </div>
      </div>
    {:else}
      <div class="body">
        {#each settings.sections as section}
          {#if section.title}<h3 class="over">{section.title}</h3>{/if}
          <div class="card">
            {#each section.rows as r (r.id)}
              <svelte:element this={r.button || r.buttons || r.note !== undefined ? "div" : "label"} class="setting">
                <span><b class={{ dim: r.note !== undefined, failed: r.failed }}>{r.title}</b>{#if r.detail}<small>{r.detail}</small>{/if}</span>
                {#if r.button}<button class="plain" aria-label="{r.title}: {r.button}" onclick={() => send({ do: "setSetting", title: r.id, url: "" })}>{r.button}</button>
                {:else if r.buttons}{#each r.buttons as b (b.value)}<button class="plain" aria-label="{r.title}: {b.title}" disabled={r.busy} onclick={() => send({ do: "setSetting", title: b.value, url: "" })}>{b.title}</button>{/each}
                {:else if r.note !== undefined}<em>{r.note}</em>
                {:else if r.id === "adBlockingLevel"}
                  <!-- A segmented picker, as on the Mac. -->
                  <span class="segments" role="radiogroup" aria-label={r.title}>{#each r.options as o (o.value)}<button role="radio" aria-checked={o.value === r.value} onclick={() => send({ do: "setSetting", title: r.id, url: o.value })}>{o.title}</button>{/each}</span>
                {:else if r.options}
                  <select value={r.value} onchange={(e) => send({ do: "setSetting", title: r.id, url: e.currentTarget.value })}>{#each r.options as o (o.value)}<option value={o.value}>{o.title}</option>{/each}</select>
                {:else}<input type="checkbox" role="switch" checked={r.value === "on"} onchange={(e) => send({ do: "setSetting", title: r.id, url: e.currentTarget.checked ? "on" : "off" })} />{/if}
              </svelte:element>
            {/each}
            {#if settings.engines && section.rows.some((r) => r.id === "searchEngine")}<SearchEngines engines={settings.engines} {send} />{/if}
          </div>
          {#if section.footnote}<p class="foot">{section.footnote}</p>{/if}
        {/each}
      </div>
    {/if}
    {#if settings.blockLists}<BlockLists lists={settings.blockLists} {send} />{/if}
  </div>
</div>

<style>
  /* SettingsKit.swift's SettingsMetrics and SettingsPalette: 684 × 650, tabs from y 32 to 88, cards 64 in and 20 down. */
  .veil { position: absolute; inset: 0; z-index: 4; display: grid; place-items: center; }
  .window { --line: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); --dim: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); --accent: light-dark(#007aff, #0a84ff);
    position: relative; display: flex; flex-direction: column; width: min(684px, 100vw - 40px); height: min(650px, 100vh - 40px); border-radius: 12px; overflow: hidden; outline: 0; font-size: 13px;
    color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: light-dark(#ececec, #282828); box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .shut { position: absolute; left: 12px; top: 10px; display: grid; place-items: center; width: 22px; height: 22px; border-radius: 6px; color: var(--dim); }
  .shut:hover { background: var(--line); }
  .tabs { display: flex; justify-content: center; align-items: center; gap: 4px; flex: none; height: 56px; margin-top: 32px; border-bottom: 1px solid light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  .tabs button { min-width: 55px; height: 47px; padding: 0 14px; border-radius: 7px; color: var(--dim); text-align: center; }
  .tabs [aria-selected=true] { background: light-dark(#fff, rgb(255 255 255 / 0.1)); color: var(--accent); font-weight: 500; }
  .body { flex: 1; min-height: 0; overflow-y: auto; padding: 20px 64px; }
  p.foot { margin: -14px 10px 20px; font-size: 11px; }
  .over { margin: 0 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .card { margin-bottom: 20px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .setting { display: flex; align-items: center; gap: 14px; margin: 0 10px; padding: 9px 0; }
  .setting + .setting { border-top: 1px solid var(--line); }
  .setting span { flex: 1; min-width: 0; }
  .setting .segments { display: flex; flex: none; padding: 1px; border-radius: 6px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.08)); }
  .segments button { height: 22px; padding: 0 10px; border-radius: 5px; }
  .segments [aria-checked=true] { background: light-dark(#fff, rgb(255 255 255 / 0.25)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  b { display: block; font-weight: 400; }
  b.dim, em { color: var(--dim); font-style: normal; opacity: 1; }
  b.failed { color: light-dark(#ff3b30, #ff453a); }
  small { display: block; margin-top: 2px; font-size: 11px; color: var(--dim); }
  select { height: 24px; padding: 0 6px; border: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.08); }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  input[type=checkbox] { appearance: none; position: relative; flex: none; width: 26px; height: 15px; margin: 0; border-radius: 8px; background: light-dark(rgb(0 0 0 / 0.16), rgb(255 255 255 / 0.2)); transition: background 0.15s; }
  input[type=checkbox]::after { content: ""; position: absolute; left: 1px; top: 1px; width: 13px; height: 13px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgb(0 0 0 / 0.25); transition: translate 0.15s; }
  input[type=checkbox]:checked { background: var(--accent); }
  input[type=checkbox]:checked::after { translate: 11px 0; }
  .shortcuts { display: flex; gap: 16px; overflow: hidden; }
  .list { display: flex; flex-direction: column; flex: none; width: 340px; max-width: 60%; overflow: hidden; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .search { display: flex; align-items: center; gap: 8px; flex: none; height: 46px; padding: 0 14px; color: var(--dim); background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.08)); }
  .search input { flex: 1; min-width: 0; border: 0; outline: 0; background: none; color: light-dark(#000, #fff); font: 13px var(--font); user-select: text; }
  .scroll { overflow-y: auto; }
  .scroll h3 { margin: 0; padding: 0 16px; font-size: 13px; line-height: 28px; font-weight: 600; color: var(--dim); border-bottom: 1px solid var(--line); }
  .command { display: flex; align-items: center; gap: 8px; width: calc(100% - 16px); height: 48px; margin: 0 8px; padding: 0 16px; border-radius: 8px; }
  .command + .command { box-shadow: 0 -1px 0 var(--line); }
  .command span { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .command.chosen { background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); }
  kbd { min-width: 64px; padding: 0 8px; border-radius: 5.5px; font: 500 12px/24px var(--font); text-align: center; white-space: nowrap; background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: inset 0 0 0 1px var(--line); }
  .detail { display: flex; flex-direction: column; align-items: flex-start; flex: 1; min-width: 0; }
  .caps { display: flex; flex-wrap: wrap; gap: 6px; }
  .cap { display: grid; place-items: center; min-width: 48px; height: 48px; padding: 0 8px 4px; border-radius: 11px; color: var(--accent); font-size: 15px; font-weight: 700; background: linear-gradient(#fff, #e9eefb); box-shadow: inset 0 0 0 3px color-mix(in srgb, var(--accent) 45%, #fff), inset 0 -7px 0 color-mix(in srgb, var(--accent) 45%, #fff); }
  .dim { opacity: 0.4; }
  h2 { margin: 22px 0 0; font-size: 14px; font-weight: 600; }
  p { margin: 8px 0 0; font-size: 12px; line-height: 1.35; color: var(--dim); }
  .conflict { font-size: 11px; color: #ff9500; }
  .record { width: 100%; height: 24px; margin-top: 14px; border-radius: 5.5px; font-weight: 500; text-align: center; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); }
  .record.on { color: var(--accent); box-shadow: inset 0 0 0 1px var(--accent); }
  hr { width: 100%; height: 1px; margin: 22px 0 16px; border: 0; background: var(--line); }
  .fill { flex: 1; }
  .plain { height: 24px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line); }
  .plain:disabled { opacity: 0.45; }
</style>
