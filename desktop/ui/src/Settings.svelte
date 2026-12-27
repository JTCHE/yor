<script lang="ts">
  import type { Snippet } from "svelte";
  import { t } from "./l10n";
  import type { Command, PinShortcut, SettingRow, SettingsState, ShortcutRow } from "./host";
  import AgentSettings from "./AgentSettings.svelte";
  import AppIcons from "./AppIcons.svelte";
  import BlockLists from "./BlockLists.svelte";
  import MemberCard from "./MemberCard.svelte";
  import KeepActive from "./KeepActive.svelte";
  import Apps from "./Apps.svelte";
  import Containers from "./Containers.svelte";
  import Extensions from "./Extensions.svelte";
  import Watches from "./Watches.svelte";
  import Translations from "./Translations.svelte";
  import LinkHandlers from "./LinkHandlers.svelte";
  import QuickActions from "./QuickActions.svelte";
  import Routes from "./Routes.svelte";
  import Icon from "./Icon.svelte";
  import { moves } from "./motion";
  import Profiles from "./Profiles.svelte";
  import SearchEngines from "./SearchEngines.svelte";
  import Smiley from "./Smiley.svelte";
  import { caps } from "./hangs";
  import SettingsArt from "./SettingsArt.svelte";
  import SettingsBand from "./SettingsBand.svelte";
  import SettingsTile from "./SettingsTile.svelte";
  import { pictured } from "./settingsArt";
  import mark from "../../brand/yor-mark.svg?url";

  let { settings, spaces = [], windowed = false, send }: { /** It has a window of its own, which it fills. */ windowed?: boolean; settings: SettingsState; spaces?: { id: string; title: string }[]; send: (c: Command) => void } = $props();
  const close = () => send({ do: "closeSettings" });
  const go = (title: string) => { stop(); send({ do: "openSettings", title }); };
  const tab = $derived(settings.tabs.find((t) => t.id === settings.tab) ?? settings.tabs[0]!);
  // Phosphor's, for the Mac's symbols (SettingsTab.symbol).
  const glyphs: Record<string, string> = {
    ai: "M197.58,129.06,146,110l-19-51.62a15.92,15.92,0,0,0-29.88,0L78,110l-51.62,19a15.92,15.92,0,0,0,0,29.88L78,178l19,51.62a15.92,15.92,0,0,0,29.88,0L146,178l51.62-19a15.92,15.92,0,0,0,0-29.88ZM137,164.22a8,8,0,0,0-4.74,4.74L112,223.85,91.78,169A8,8,0,0,0,87,164.22L32.15,144,87,123.78A8,8,0,0,0,91.78,119L112,64.15,132.22,119a8,8,0,0,0,4.74,4.74L191.85,144ZM144,40a8,8,0,0,1,8-8h16V16a8,8,0,0,1,16,0V32h16a8,8,0,0,1,0,16H184V64a8,8,0,0,1-16,0V48H152A8,8,0,0,1,144,40ZM248,88a8,8,0,0,1-8,8h-8v8a8,8,0,0,1-16,0V96h-8a8,8,0,0,1,0-16h8V72a8,8,0,0,1,16,0v8h8A8,8,0,0,1,248,88Z",
    sync: "M200,112a8,8,0,0,1-8,8H152a8,8,0,0,1,0-16h40A8,8,0,0,1,200,112Zm-8,24H152a8,8,0,0,0,0,16h40a8,8,0,0,0,0-16Zm40-80V200a16,16,0,0,1-16,16H40a16,16,0,0,1-16-16V56A16,16,0,0,1,40,40H216A16,16,0,0,1,232,56ZM216,200V56H40V200H216Zm-80.26-34a8,8,0,1,1-15.5,4c-2.63-10.26-13.06-18-24.25-18s-21.61,7.74-24.25,18a8,8,0,1,1-15.5-4,39.84,39.84,0,0,1,17.19-23.34,32,32,0,1,1,45.12,0A39.76,39.76,0,0,1,135.75,166ZM96,136a16,16,0,1,0-16-16A16,16,0,0,0,96,136Z",
    general: "M40,88H73a32,32,0,0,0,62,0h81a8,8,0,0,0,0-16H135a32,32,0,0,0-62,0H40a8,8,0,0,0,0,16Zm64-24A16,16,0,1,1,88,80,16,16,0,0,1,104,64ZM216,168H199a32,32,0,0,0-62,0H40a8,8,0,0,0,0,16h97a32,32,0,0,0,62,0h17a8,8,0,0,0,0-16Zm-48,24a16,16,0,1,1,16-16A16,16,0,0,1,168,192Z",
    profiles: "M230.92,212c-15.23-26.33-38.7-45.21-66.09-54.16a72,72,0,1,0-73.66,0C63.78,166.78,40.31,185.66,25.08,212a8,8,0,1,0,13.85,8c18.84-32.56,52.14-52,89.07-52s70.23,19.44,89.07,52a8,8,0,1,0,13.85-8ZM72,96a56,56,0,1,1,56,56A56.06,56.06,0,0,1,72,96Z",
    design: "M232,32a8,8,0,0,0-8-8c-44.08,0-89.31,49.71-114.43,82.63A60,60,0,0,0,32,164c0,30.88-19.54,44.73-20.47,45.37A8,8,0,0,0,16,224H92a60,60,0,0,0,57.37-77.57C182.3,121.31,232,76.08,232,32ZM92,208H34.63C41.38,198.41,48,183.92,48,164a44,44,0,1,1,44,44Zm32.42-94.45q5.14-6.66,10.09-12.55A76.23,76.23,0,0,1,155,121.49q-5.9,4.94-12.55,10.09A60.54,60.54,0,0,0,124.42,113.55Zm42.7-2.68a92.57,92.57,0,0,0-22-22c31.78-34.53,55.75-45,69.9-47.91C212.17,55.12,201.65,79.09,167.12,110.87Z",
    tabs: "M216,40H72A16,16,0,0,0,56,56V72H40A16,16,0,0,0,24,88V200a16,16,0,0,0,16,16H184a16,16,0,0,0,16-16V184h16a16,16,0,0,0,16-16V56A16,16,0,0,0,216,40ZM184,88v16H40V88Zm0,112H40V120H184v80Zm32-32H200V88a16,16,0,0,0-16-16H72V56H216Z",
    extensions: "M220.27,158.54a8,8,0,0,0-7.7-.46,20,20,0,1,1,0-36.16A8,8,0,0,0,224,114.69V72a16,16,0,0,0-16-16H171.78a35.36,35.36,0,0,0,.22-4,36.11,36.11,0,0,0-11.36-26.24,36,36,0,0,0-60.55,23.62,36.56,36.56,0,0,0,.14,6.62H64A16,16,0,0,0,48,72v32.22a35.36,35.36,0,0,0-4-.22,36.12,36.12,0,0,0-26.24,11.36,35.7,35.7,0,0,0-9.69,27,36.08,36.08,0,0,0,33.31,33.6,35.68,35.68,0,0,0,6.62-.14V208a16,16,0,0,0,16,16H208a16,16,0,0,0,16-16V165.31A8,8,0,0,0,220.27,158.54ZM208,208H64V165.31a8,8,0,0,0-11.43-7.23,20,20,0,1,1,0-36.16A8,8,0,0,0,64,114.69V72h46.69a8,8,0,0,0,7.23-11.43,20,20,0,1,1,36.16,0A8,8,0,0,0,161.31,72H208v32.23a35.68,35.68,0,0,0-6.62-.14A36,36,0,0,0,204,176a35.36,35.36,0,0,0,4-.22Z",
    shortcuts: "M224,48H32A16,16,0,0,0,16,64V192a16,16,0,0,0,16,16H224a16,16,0,0,0,16-16V64A16,16,0,0,0,224,48Zm0,144H32V64H224V192Zm-16-64a8,8,0,0,1-8,8H56a8,8,0,0,1,0-16H200A8,8,0,0,1,208,128Zm0-32a8,8,0,0,1-8,8H56a8,8,0,0,1,0-16H200A8,8,0,0,1,208,96ZM72,160a8,8,0,0,1-8,8H56a8,8,0,0,1,0-16h8A8,8,0,0,1,72,160Zm96,0a8,8,0,0,1-8,8H96a8,8,0,0,1,0-16h64A8,8,0,0,1,168,160Zm40,0a8,8,0,0,1-8,8h-8a8,8,0,0,1,0-16h8A8,8,0,0,1,208,160Z",
    system: "M128,80a48,48,0,1,0,48,48A48.05,48.05,0,0,0,128,80Zm0,80a32,32,0,1,1,32-32A32,32,0,0,1,128,160Zm109.94-52.79a8,8,0,0,0-3.89-5.4l-29.83-17-.12-33.62a8,8,0,0,0-2.83-6.08,111.91,111.91,0,0,0-36.72-20.67,8,8,0,0,0-6.46.59L128,41.85,97.88,25a8,8,0,0,0-6.47-.6A112.1,112.1,0,0,0,54.73,45.15a8,8,0,0,0-2.83,6.07l-.15,33.65-29.83,17a8,8,0,0,0-3.89,5.4,106.47,106.47,0,0,0,0,41.56,8,8,0,0,0,3.89,5.4l29.83,17,.12,33.62a8,8,0,0,0,2.83,6.08,111.91,111.91,0,0,0,36.72,20.67,8,8,0,0,0,6.46-.59L128,214.15,158.12,231a7.91,7.91,0,0,0,3.9,1,8.09,8.09,0,0,0,2.57-.42,112.1,112.1,0,0,0,36.68-20.73,8,8,0,0,0,2.83-6.07l.15-33.65,29.83-17a8,8,0,0,0,3.89-5.4A106.47,106.47,0,0,0,237.94,107.21Zm-15,34.91-28.57,16.25a8,8,0,0,0-3,3c-.58,1-1.19,2.06-1.81,3.06a7.94,7.94,0,0,0-1.22,4.21l-.15,32.25a95.89,95.89,0,0,1-25.37,14.3L134,199.13a8,8,0,0,0-3.91-1h-.19c-1.21,0-2.43,0-3.64,0a8.08,8.08,0,0,0-4.1,1l-28.84,16.1A96,96,0,0,1,67.88,201l-.11-32.2a8,8,0,0,0-1.22-4.22c-.62-1-1.23-2-1.8-3.06a8.09,8.09,0,0,0-3-3.06l-28.6-16.29a90.49,90.49,0,0,1,0-28.26L61.67,97.63a8,8,0,0,0,3-3c.58-1,1.19-2.06,1.81-3.06a7.94,7.94,0,0,0,1.22-4.21l.15-32.25a95.89,95.89,0,0,1,25.37-14.3L122,56.87a8,8,0,0,0,4.1,1c1.21,0,2.43,0,3.64,0a8.08,8.08,0,0,0,4.1-1l28.84-16.1A96,96,0,0,1,188.12,55l.11,32.2a8,8,0,0,0,1.22,4.22c.62,1,1.23,2,1.8,3.06a8.09,8.09,0,0,0,3,3.06l28.6,16.29A90.49,90.49,0,0,1,222.9,142.12Z",
    privacy: "M188,88a27.75,27.75,0,0,0-12,2.71V60a28,28,0,0,0-41.36-24.6A28,28,0,0,0,80,44v6.71A27.75,27.75,0,0,0,68,48,28,28,0,0,0,40,76v76a88,88,0,0,0,176,0V116A28,28,0,0,0,188,88Zm12,64a72,72,0,0,1-144,0V76a12,12,0,0,1,24,0v44a8,8,0,0,0,16,0V44a12,12,0,0,1,24,0v68a8,8,0,0,0,16,0V60a12,12,0,0,1,24,0v68.67A48.08,48.08,0,0,0,120,176a8,8,0,0,0,16,0,32,32,0,0,1,32-32,8,8,0,0,0,8-8V116a12,12,0,0,1,24,0Z",
  };
  let query = $state("");
  let chosen = $state<string>();
  let recording = $state(false);
  /** The modifiers held while a chip records; none pressed yet, the big keys still show the shortcut [ShortcutRecording]. */
  let holding = $state<string[]>();
  const stop = () => { recording = false; holding = undefined; };
  const pickShortcut = (id: string) => { stop(); chosen = id; };
  /** The face comes alive the first two times the page shows [ShortcutsSmiley.Visits]. */
  let visits = 0;
  let alive = $state(false);
  const listed = $derived(!!settings.shortcuts);
  $effect(() => { if (listed) alive = moves() && ++visits <= 2; });
  const row = $derived(settings.shortcuts?.find((s) => s.id === chosen));
  /** The list of the pinned tabs and favorites, in place of the commands'. */
  let ofTabs = $state(false);
  const pins = $derived(settings.pinShortcuts?.groups ?? []), pin = $derived(pins.flatMap((g) => g.rows).find((s) => s.id === chosen));
  function list(tabs: boolean) { stop(); query = ""; ofTabs = tabs; chosen = tabs ? settings.pinShortcuts?.current : undefined; }
  const pinsShown = $derived(pins.map((g) => ({ ...g, rows: g.rows.filter((s) => matches(`${s.name} ${s.detail}`, s.keys)) })).filter((g) => g.rows.length));
  const note = $derived(settings.shortcutNote?.id === chosen ? settings.shortcutNote?.text : undefined);
  /** [ShortcutDetailCaps] */
  const big = $derived.by(() => {
    if (holding) return holding;
    const one = row ?? pin;
    if (!one) return [t("Ctrl"), "☺"];
    return one.keys.length ? caps(one.keys[0]) : ["", ""];
  });
  const matches = (name: string, keys: string[]) => query.toLowerCase().split(/[\s+]+/).filter(Boolean).every((w) => `${name} ${keys.join(" ")}`.toLowerCase().includes(w));
  const groups = $derived.by(() => {
    const found = (settings.shortcuts ?? []).filter((s) => matches(s.name, s.keys));
    return [{ title: t("Customized Shortcuts"), rows: found.filter((s) => s.custom) }, { title: t("Default Shortcuts"), rows: found.filter((s) => !s.custom) }].filter((g) => g.rows.length);
  });

  /** ShortcutRecorder: Esc cancels, Backspace and Delete leave the command without keys. */
  function record(event: KeyboardEvent, shortcut: ShortcutRow | PinShortcut) {
    if (!recording) return;
    event.preventDefault();
    event.stopPropagation();
    if (["Control", "Shift", "Alt", "Meta"].includes(event.key)) return hold(event);
    const held = (event.ctrlKey ? 1 : 0) | (event.altKey ? 2 : 0) | (event.shiftKey ? 4 : 0);
    if (!held && event.key === "Escape") stop();
    else if (!held && (event.key === "Backspace" || event.key === "Delete")) { stop(); send({ do: "setShortcut", title: shortcut.id }); }
    else if (held & 3 || event.key === "F12") { stop(); send({ do: "setShortcut", title: shortcut.id, n: event.keyCode, x: held }); }
  }
  function hold(event: KeyboardEvent) {
    if (!recording) return;
    event.preventDefault();
    const now = [event.ctrlKey && t("Ctrl"), event.altKey && t("Alt"), event.shiftKey && t("Shift")].filter((k) => !!k) as string[];
    if (holding || now.length) holding = now;
  }
  /** The menu shows what is set, not a choice that only asks (Other…) or was refused. */
  function choose(menu: HTMLSelectElement, row: SettingRow) {
    const url = menu.value;
    menu.value = row.value;
    send({ do: "setSetting", title: row.id, url });
  }
  /** One more or one less; the first of them is none. */
  function tick(r: SettingRow, value: string, none: boolean) {
    const first = r.options![0]!.value, on = r.value.split(",").filter((v) => v !== first), next = none ? [] : on.includes(value) ? on.filter((v) => v !== value) : [...on, value];
    send({ do: "setSetting", title: r.id, url: r.options!.map((o) => o.value).filter((v) => next.includes(v)).join(",") || first });
  }
  const focus = (node: HTMLElement): void => { node.focus(); };
  /** What a row's picture follows: the sizes, the favorites in a row, the page's edges; of a menu of words, which it is. */
  const values = $derived(new Map(settings.sections.flatMap((s) => s.rows).flatMap((r) => r.lines ?? [r]).map((r) => [r.id, r.value === "on" ? 1 : r.value === "off" ? 0 : Number.isNaN(+r.value) && r.options ? r.options.findIndex((o) => o.value === r.value) : Number(r.value)])));
  const value = (id: string, none: number) => { const v = values.get(id); return v === undefined || Number.isNaN(v) ? none : v; };

  // The search [SettingsSearchField]: its field takes the tabs' place, and what it finds the page's.
  let searching = $state(false);
  let sought = $state("");
  let selection = $state(0);
  const found = $derived(settings.found ?? []);
  const seek = (text: string) => { sought = text; selection = 0; send({ do: "settingsSearch", title: text }); };
  function endSearch() { if (sought) seek(""); searching = false; }
  function pickFound(n: number) { if (!found[n]) return; send({ do: "settingsSearch", title: sought, n }); searching = false; sought = ""; }
  function searchKey(event: KeyboardEvent) {
    if (event.isComposing || !["ArrowDown", "ArrowUp", "Enter", "Escape"].includes(event.key)) return;
    event.preventDefault();
    event.stopPropagation();
    if (event.key === "Escape") endSearch();
    else if (event.key === "Enter") pickFound(Math.min(selection, found.length - 1));
    else if (found.length) selection = Math.max(0, Math.min(found.length - 1, selection + (event.key === "ArrowDown" ? 1 : -1)));
  }
  /** Lit for 1.6 s, in the middle of its page. */
  let lit = $state<string>();
  let body = $state<HTMLElement>();
  let last: number | undefined;
  /** Each page starts at its top; a row found is brought to the middle after it. */
  const shown = $derived(settings.page);
  $effect(() => {
    void shown;
    for (const page of body?.querySelectorAll(".body") ?? []) page.scrollTop = 0;
  });
  $effect(() => {
    const at = settings.lit;
    if (!at || at.n === last) return;
    last = at.n;
    lit = at.row;
    body?.querySelector(`[data-row="${CSS.escape(at.row)}"]`)?.scrollIntoView?.({ block: "center", behavior: moves() ? "smooth" : "auto" });
    const over = setTimeout(() => (lit = undefined), 1600);
    return () => clearTimeout(over);
  });
</script>

{#snippet slider(r: SettingRow)}
  <!-- [SettingsPointsSlider] -->
  <input type="range" min={r.range![0]} max={r.range![1]} step={r.step ?? 1} value={r.value} aria-label={r.title} oninput={(e) => send({ do: "setSetting", title: r.id, url: e.currentTarget.value })} /><output class={{ unit: r.unit }}>{r.value}{r.unit}</output>
{/snippet}
{#snippet cards(second?: Snippet)}
    {#if settings.appIcon}<AppIcons icons={settings.appIcon} {send} />{/if}
    {#each settings.sections as section, i}
      {#if section.intro}{#if i}<hr class="rule" />{/if}<p class="intro">{section.intro}</p>
      {:else if section.title}<h3 class="over">{section.title}</h3>{/if}
      <div class={["card", { checks: section.checks }]}>
        {#each section.rows as r (r.id)}
          {#if r.pictures}
            <div class={["pictures", { lit: lit === r.id }]} data-row={r.id} role="radiogroup" aria-label={r.title}>{#each r.options ?? [] as o (o.value)}
              <button role="radio" aria-checked={o.value === r.value} aria-label={o.label} onclick={() => send({ do: "setSetting", title: r.id, url: o.value })}><span class="choice"><SettingsArt name={o.value} /></span><b>{o.title}</b><small>{o.detail}</small></button>
            {/each}</div>
          {:else if r.id === "about"}
            <!-- SystemAboutPage's card: a click copies the version with its engine, for a report. -->
            <div class={["about", { lit: lit === r.id }]} data-row={r.id}><img src={mark} alt="" width="48" height="48" />
              <span><button title={r.button} aria-label="{r.title}: {r.button}" onclick={() => send({ do: "setSetting", title: r.id, url: "" })}>{r.title}</button><span>{r.detail}</span><small>{r.note}</small></span></div>
          {:else}
          <svelte:element this={r.button || r.buttons || r.key || r.lines || r.ticks || r.note !== undefined ? "div" : "label"} class={["setting", { lit: lit === r.id, pictured: pictured(r.id) }]} data-row={r.id}>
            {#if pictured(r.id)}<SettingsArt name={r.id} framed {value} />{:else if r.tile}<SettingsTile {...r.tile} />{/if}
            <span><b class={{ dim: r.note !== undefined && r.id !== "defaultBrowser", failed: r.failed }}>{r.title}</b>{#if r.detail}<small>{r.detail}</small>{/if}</span>
            {#if r.key}<button class="plain key" aria-label={r.key.title} title={r.key.title} aria-pressed={r.key.on} onclick={() => send({ do: "setSetting", title: r.key!.value, url: "" })}><svg width="15" height="15" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width={r.key.on ? 2.2 : 1.3} stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="4.800" cy="8" r="2.900" /><path d="M7.700 8h6.600v2.700M11.400 8v2.200" /></svg></button>{/if}
            {#if r.button}<button class="plain" aria-label="{r.title}: {r.button}" disabled={r.busy} onclick={() => send({ do: "setSetting", title: r.id, url: "" })}>{r.button}</button>
            {:else if r.buttons && !r.options}{#each r.buttons as b (b.value)}<button class="plain" aria-label="{r.title}: {b.title}" disabled={r.busy} onclick={() => send({ do: "setSetting", title: b.value, url: "" })}>{b.title}</button>{/each}
            {:else if r.note !== undefined}<em>{#if r.id === "defaultBrowser"}<svg width="14" height="14" viewBox="0 0 16 16" fill="currentColor" fill-rule="evenodd" aria-hidden="true"><path d="M8 .8a7.200 7.200 0 1 1 0 14.400A7.200 7.200 0 0 1 8 .8Zm3.200 4.600-4 4.500-2-2-1 1 3.100 3 5-5.500Z" /></svg>{/if}{r.note}</em>
            {:else if r.id === "adBlockingLevel"}
              <!-- A segmented picker, as on the Mac. -->
              <span class="segments" role="radiogroup" aria-label={r.title}>{#each r.options as o (o.value)}<button role="radio" aria-checked={o.value === r.value} onclick={() => send({ do: "setSetting", title: r.id, url: o.value })}>{o.title}</button>{/each}</span>
            {:else if r.placeholder !== undefined}<input class="field" value={r.value} placeholder={r.placeholder} aria-label={r.title} spellcheck="false" autocomplete="off" onchange={(e) => send({ do: "setSetting", title: r.id, url: e.currentTarget.value })} />
            {:else if r.range}{@render slider(r)}
            {:else if r.lines}<span class="lines">{#each r.lines as l (l.id)}<label><small>{l.title}</small>{@render slider(l)}</label>{/each}</span>
            {:else if r.ticks}
              <!-- A menu whose items are ticked, several at once. -->
              <!-- svelte-ignore a11y_no_noninteractive_element_interactions -->
              <details class="ticks" onfocusout={(e) => { if (!e.currentTarget.contains(e.relatedTarget as Node | null)) e.currentTarget.open = false; }} onkeydown={(e) => { if (e.key === "Escape" && e.currentTarget.open) { e.preventDefault(); e.currentTarget.open = false; e.currentTarget.querySelector("summary")?.focus(); } }}>
                <summary aria-label={r.title}>{(r.options ?? []).filter((o) => r.value.split(",").includes(o.value)).map((o) => o.title).join(", ")}</summary>
                <div role="menu">{#each r.options ?? [] as o, i (o.value)}{#if o.rule}<hr />{/if}<button role="menuitemcheckbox" aria-checked={r.value.split(",").includes(o.value)} onclick={() => tick(r, o.value, !i)}>{o.title}</button>{/each}</div>
              </details>
            {:else if r.options}
              {#each r.buttons ?? [] as b (b.value)}<button class="plain" onclick={() => send({ do: "setSetting", title: b.value, url: "" })}>{b.title}</button>{/each}
              <select value={r.value} aria-label={r.title} disabled={r.busy} onchange={(e) => choose(e.currentTarget, r)}>{#each r.options as o (o.value)}{#if o.rule}<hr />{/if}<option value={o.value}>{o.title}</option>{/each}</select>
            {:else}<input type="checkbox" role={section.checks ? undefined : "switch"} checked={r.value === "on"} disabled={r.busy} onchange={(e) => send({ do: "setSetting", title: r.id, url: e.currentTarget.checked ? "on" : "off" })} />{/if}
          </svelte:element>
          {/if}
          {#if r.id === "searchEngine" && settings.engines}<SearchEngines engines={settings.engines} {send} />{/if}
        {/each}
      </div>
      {#if section.footnote}<p class="foot">{section.footnote}</p>{/if}
      {#each section.buttons ?? [] as b (b.value)}<button class="plain more" onclick={() => send({ do: "setSetting", title: b.value, url: "" })}>{b.title}</button>{/each}
      {#if !i}{@render second?.()}{/if}
    {:else}{@render second?.()}{/each}
{/snippet}
{#snippet share()}
  <!-- Between sync and "Your data" [MemberCardView]. -->
  <div class="card share"><div class="setting"><span><b>{t("Share Cra with a Friend")}</b></span><button class="plain" onclick={() => send({ do: "shareCra", title: "open" })}><Icon name="gift" size={14} line={1.4} />{t("Share Cra")}</button></div>
    <p class="word">{t("Cra is free and open source, and it grows by word of mouth. Know someone who’d like it? Send them the link.")}</p></div>
{/snippet}

<!-- On the window: a field that goes leaves the keyboard to nothing. -->
<svelte:window onkeydowncapture={(e) => { if (e.ctrlKey && !e.altKey && !e.shiftKey && e.key.toLowerCase() === "f") { e.preventDefault(); e.stopPropagation(); searching = true; } }} onkeydown={(e) => {
  if (e.defaultPrevented) return;
  if (e.key === "Escape") close();
  // What no field or control took, as on many websites [SettingsSearch.opens].
  else if (e.key === "/" && !e.ctrlKey && !e.altKey && !e.metaKey && !recording && !(e.target as Element).closest?.("input:not([type=checkbox], [type=radio], [type=range]), textarea, select")) { e.preventDefault(); searching = true; }
}} />
<div class={["veil", { windowed }]} role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class="window" role="dialog" aria-label={t("Settings")} tabindex="-1" {@attach focus}>
    {#if !windowed}<button class="shut" aria-label={t("Close Settings")} onclick={close}><Icon name="close" size={13} line={1.7} /></button>{/if}
    <button class={["find", { on: searching }]} title={t("Search Settings (Ctrl+F)")} aria-label={t("Search Settings")} onclick={() => (searching ? endSearch() : (searching = true))}><Icon name="search" size={14} line={1.5} /></button>
    {#if searching}
      <div class="tabs"><label class="seek"><Icon name="search" size={13} /><input value={sought} {@attach focus} oninput={(e) => seek(e.currentTarget.value)} onkeydown={searchKey} placeholder={t("Search every setting")} aria-label={t("Search every setting")} spellcheck="false" autocomplete="off" />
        {#if sought}<button aria-label={t("Clear")} onclick={(e) => { seek(""); e.currentTarget.parentElement?.querySelector("input")?.focus(); }}><Icon name="close" size={9} line={1.6} /></button>{/if}</label></div>
    {:else}
    <div class="tabs" role="tablist">
      {#each settings.tabs as each (each.id)}
        <button role="tab" aria-label={each.title} aria-selected={each.id === settings.tab} onclick={() => go(each.first)}><svg width="21" height="24" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true"><path d={glyphs[each.id]} /></svg>{each.title}</button>
      {/each}
    </div>
    {/if}
    <strong>{searching ? t("Search Settings") : tab.title}</strong>
    <div class="halves" bind:this={body}>
    {#if searching}
      {#if !sought.trim()}<p class="none">{t("Type what you’re looking for: a setting, a switch or a tab.")}</p>
      {:else if settings.found && !found.length}<p class="none">{t("No settings match “%@”.", sought)}</p>
      {:else}<div class="found" role="listbox" aria-label={t("Search Settings")}>{#each found as f, i (`${f.trail} ${f.title}`)}
        <button role="option" aria-selected={i === selection} {@attach i === selection ? (node) => node.scrollIntoView?.({ block: "nearest" }) : undefined} onclick={() => pickFound(i)}>
          <svg width="16" height="18" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true"><path d={glyphs[f.tab]} /></svg><span>{f.title}<small>{f.trail}</small>{#if f.detail}<small>{f.detail}</small>{/if}</span></button>
      {/each}</div>{/if}
    {:else}
    {#if tab.pages.length}
      <nav aria-label={tab.title}>
        {#each tab.pages as p (p.id)}
          <button aria-current={p.id === settings.page ? "page" : undefined} onclick={() => go(p.id)}><span>{p.title}</span><svg width="7" height="10" viewBox="0 0 7 10" aria-hidden="true"><path d="M1.5 1 5.5 5 1.5 9" /></svg></button>
        {/each}
      </nav>
    {/if}
    {#if settings.shortcuts}
      <div class="body keyed">
      <div class="basics"><span>{t("Start with the basics")}</span><button onclick={() => send({ do: "perform", title: "essentialShortcuts" })}><Icon name="command" size={14} />{t("Learn the Essential Shortcuts")}</button></div>
      <div class="shortcuts">
        <div class="list">
          {#if settings.pinShortcuts}<div class="which" role="radiogroup" aria-label={t("Shortcut Type")}>
            <button role="radio" aria-checked={!ofTabs} onclick={() => list(false)}>{t("Commands")}</button><button role="radio" aria-checked={ofTabs} onclick={() => list(true)}>{t("Pinned Tabs & Favorites")}</button>
          </div>{/if}
          <label class="search"><Icon name="search" size={13} /><input bind:value={query} spellcheck="false" aria-label={t("Search shortcuts")} placeholder={ofTabs ? t("Search tabs, spaces or shortcuts") : t("Type a feature name or shortcut (like “Ctrl E”)")} /></label>
          <div class="scroll">
            {#if ofTabs}
              {#each pinsShown as group (group.title)}
                <h3>{group.title}</h3>
                {#each group.rows as s (s.id)}
                  <div class={["line", { chosen: s.id === chosen }]}>
                    <button class="command" onclick={() => pickShortcut(s.id)}><span>{s.name}{#if s.detail}<small>{s.detail}</small>{/if}</span></button>
                    <button class={["chip", { on: recording && s.id === chosen }]} disabled={s.gone} aria-label={t("Change Shortcut")} title={t("Click, then press the new shortcut. Esc cancels, Backspace removes it.")}
                      onclick={(e) => { pickShortcut(s.id); recording = true; e.currentTarget.focus(); }} onkeydown={(e) => record(e, s)} onkeyup={hold} onblur={stop}>{s.keys.join("  ") || "---"}</button>
                  </div>
                {/each}
              {:else}<p class="none">{pins.length ? t("No matching tabs") : t("Pin a tab or add a favorite to give it a shortcut.")}</p>{/each}
            {:else}{#each groups as group (group.title)}
              <h3>{group.title}</h3>
              {#each group.rows as s (`${group.title} ${s.id}`)}
                <div class={["line", { chosen: s.id === chosen, shared: s.conflict }]}>
                  <button class="command" onclick={() => pickShortcut(s.id)}><span>{s.name}</span>{#if s.conflict}<svg width="13" height="13" viewBox="0 0 13 13" aria-hidden="true"><circle cx="6.5" cy="6.5" r="6.5" fill="#ff3b30" /><path d="M6.500 3v4.200M6.500 9.600v.1" stroke="#fff" stroke-width="1.6" stroke-linecap="round" /></svg>{/if}</button>
                  <button class={["chip", { on: recording && s.id === chosen }]} aria-label={t("Change Shortcut")} title={s.conflict ?? t("Click, then press the new shortcut. Esc cancels, Backspace removes it.")}
                    onclick={(e) => { pickShortcut(s.id); recording = true; e.currentTarget.focus(); }} onkeydown={(e) => record(e, s)} onkeyup={hold} onblur={stop}>{s.keys.join("  ") || "---"}</button>
                </div>
              {/each}
            {/each}{/if}
          </div>
        </div>
        <div class="detail">
          <div class="caps">{#each big as cap}<span class={["cap", { long: cap.length > 2, dim: (row ?? pin) && !(row ?? pin)!.keys.length && !holding }]}>{#if cap === "☺"}<Smiley plays={alive} />{:else}{cap}{/if}</span>{/each}</div>
          <h2 class={{ up: holding && !holding.length }}>{row?.name ?? pin?.name ?? (ofTabs ? t("Pinned Tabs & Favorites") : t("Custom Shortcuts"))}</h2>
          {#if ofTabs}
            {#if pin?.detail}<p>{pin.detail}</p>{/if}
            <p>{!pin ? t("Choose a pinned tab or favorite to switch to it from any space in Cra.") : pin.gone ? t("This shortcut is inactive. Restore the original pin or remove its shortcut to reuse these keys.") : t("Jump to this tab from any space. Record a shortcut with Ctrl.")}</p>
          {:else if row}
            <p>{row.detail}</p>
            {#if row.keys.length}
              <hr />
              <select aria-label={t("Priority")} value={row.priority} onchange={(e) => send({ do: "setShortcutPriority", title: row.id, url: e.currentTarget.value })}>
                {#each settings.priorities ?? [] as p (p.id)}<option value={p.id}>{p.title}</option>{/each}
              </select>
              <p>{settings.priorities?.find((p) => p.id === row.priority)?.subtitle}</p>
            {/if}
          {:else}<p>{t("Change shortcuts for your favorite actions, and even choose whether Cra or a website takes priority.")}</p>{/if}
          {#if note}<p class="note" role="alert">{note}</p>{/if}
          <span class="fill"></span>
          <span class="ends">
            {#if ofTabs}{#if pin?.keys.length}<button class="plain" onclick={() => send({ do: "resetShortcut", title: pin.id })}>{t("Remove Shortcut")}</button>{/if}
            {:else if row}<button class="plain" disabled={!row.custom} onclick={() => send({ do: "resetShortcut", title: row.id })}>{t("Reset Shortcut to Default")}</button>
            {:else}<button class="plain" disabled={!settings.shortcuts.some((s) => s.custom)} onclick={() => send({ do: "resetShortcuts" })}>{t("Reset All Shortcuts")}</button>{/if}
            <!-- svelte-ignore a11y_no_noninteractive_element_interactions -->
            <details class="ticks" onfocusout={(e) => { if (!e.currentTarget.contains(e.relatedTarget as Node | null)) e.currentTarget.open = false; }} onkeydown={(e) => { if (e.key === "Escape" && e.currentTarget.open) { e.preventDefault(); e.currentTarget.open = false; e.currentTarget.querySelector("summary")!.focus(); } }}
              onclick={(e) => { if ((e.target as HTMLElement).closest("[role=menuitem]")) e.currentTarget.open = false; }}>
              <summary class="dots" aria-label={t("More")}><Icon name="more" size={13} line={1.6} /></summary>
              <div role="menu"><button role="menuitem" disabled={!row?.keys.length} onclick={() => send({ do: "setShortcut", title: row!.id })}>{t("Remove Shortcut")}</button><hr />
                <button role="menuitem" onclick={() => send({ do: "resetShortcuts" })}>{t("Reset All Shortcuts")}</button><button role="menuitem" onclick={() => send({ do: "setSetting", title: "extensionShortcuts", url: "" })}>{t("Extension Shortcuts…")}</button></div>
            </details>
          </span>
        </div>
      </div>
      </div>
    {:else if settings.extensions}
      <Extensions list={settings.extensions} plugins={settings.plugins} {send} {cards} />
    {:else if settings.agents}
      <AgentSettings agents={settings.agents} {send} {cards} />
    {:else if settings.containers}
      <Containers page={settings.containers} {send} {cards} />
    {:else if settings.profiles}
      <Profiles profiles={settings.profiles} {send} {cards} />
    {:else}
      <div class={["body", { member: settings.card }]}>
        {#if settings.page === "views"}<SettingsBand name="little" />{/if}
        {#if settings.card}
          {#if settings.asksDefault}<div class="default">{t("Cra isn’t your default browser.")}<button onclick={() => send({ do: "memberCard", title: "default" })}><svg width="13" height="13" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M8 14C3.500 10.600 1.500 8.300 1.500 5.700A3.300 3.300 0 0 1 8 4.300a3.300 3.300 0 0 1 6.500 1.400C14.500 8.300 12.500 10.600 8 14Z" /></svg>{t("Make Cra your default")}</button></div>{/if}
          <MemberCard card={settings.card} {send} />
          <div>{@render cards(share)}</div>
        {:else}{@render cards()}{/if}
      </div>
    {/if}
    {/if}
    </div>
    {#if settings.apps}<Apps apps={settings.apps} {send} />{/if}
    {#if settings.translation}<Translations translation={settings.translation} {send} />{/if}
    {#if settings.watches}<Watches watches={settings.watches} {send} />{/if}
    {#if settings.linkHandlers}<LinkHandlers sites={settings.linkHandlers} {send} />{/if}
    {#if settings.routes}<Routes routes={settings.routes} {spaces} {send} />{/if}
    {#if settings.quickActions}<QuickActions actions={settings.quickActions} {send} />{/if}
    {#if settings.blockLists}<BlockLists lists={settings.blockLists} {send} />{/if}
    {#if settings.keepActive}<KeepActive list={settings.keepActive} {send} />{/if}
  </div>
</div>

<style>
  /* SettingsKit.swift's SettingsMetrics and SettingsPalette: 864 × 650, of which 179 are the list of pages where a tab has one, tabs from y 32 to 88, cards 64 in and 20 down. */
  .veil { position: absolute; inset: 0; z-index: 4; display: grid; place-items: center; }
  .window { --line: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); --dim: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); --accent: light-dark(#007aff, #0a84ff);
    position: relative; display: flex; flex-direction: column; width: min(864px, 100vw - 40px); height: min(650px, 100vh - 40px); border-radius: 12px; overflow: hidden; outline: 0; font-size: 13px;
    color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: light-dark(#ececec, #282828); box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .windowed .window { width: 100%; height: 100%; border-radius: 0; box-shadow: none; }
  .shut { position: absolute; left: 12px; top: 10px; display: grid; place-items: center; width: 22px; height: 22px; border-radius: 6px; color: var(--dim); }
  .shut:hover { background: var(--line); }
  :global(.rightClose) .shut { left: auto; right: 12px; }
  .tabs { display: flex; justify-content: center; gap: 1px; flex: none; height: 56px; margin-top: 32px; border-bottom: 1px solid light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  .tabs button { display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 3px; min-width: 55px; height: 47px; padding: 0 5.5px; border-radius: 7px; font-size: 12px; line-height: 15px; white-space: nowrap; color: var(--dim); }
  .tabs svg { height: 24px; }
  .tabs [aria-selected=true] { color: var(--accent); background: light-dark(#fff, rgb(255 255 255 / 0.1)); box-shadow: inset 0 0 0 1px light-dark(#fff, rgb(255 255 255 / 0.12)), 0 2px 12px light-dark(rgb(0 0 0 / 0.12), transparent); }
  strong { position: absolute; top: 0; left: 0; right: 0; font-weight: 700; line-height: 28px; text-align: center; color: var(--dim); pointer-events: none; }
  .find { position: absolute; right: 8px; top: 0; z-index: 1; display: grid; place-items: center; width: 28px; height: 28px; color: var(--dim); }
  :global(.rightClose) .find { right: auto; left: 8px; top: 7px; }
  .windowed .find { z-index: 5; }
  .find.on { color: var(--accent); }
  .seek { display: flex; align-items: center; gap: 6px; box-sizing: border-box; width: 360px; height: 30px; margin-top: 8px; padding: 0 10px; border-radius: 7px; color: var(--dim); background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .seek input { flex: 1; min-width: 0; border: 0; outline: 0; background: none; color: light-dark(#000, #fff); font: 13px var(--font); user-select: text; }
  .tabs .seek button { flex: none; display: grid; place-items: center; min-width: 0; width: 14px; height: 14px; padding: 0; border-radius: 50%; color: light-dark(#fff, #282828); background: var(--dim); }
  .none { flex: 1; margin: 40px 0 0; font-size: 13px; text-align: center; }
  .found { flex: 1; min-width: 0; overflow-y: auto; padding: 20px 54px; }
  .found button { display: flex; align-items: flex-start; gap: 10px; box-sizing: border-box; width: 100%; margin-bottom: 2px; padding: 7px 10px; border-radius: 5.5px; text-align: left; }
  .found svg { flex: none; margin: 0 3px; color: var(--accent); }
  .found small { display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 2; line-clamp: 2; overflow: hidden; }
  .found button:hover { background: color-mix(in srgb, var(--accent) 8%, transparent); }
  .found [aria-selected=true] { background: color-mix(in srgb, var(--accent) 16%, transparent); }
  /* [SettingsSearchTarget]: the whole row, to the card's sides. */
  .setting, .pictures { position: relative; isolation: isolate; }
  .setting::before, .pictures::before { content: ""; position: absolute; z-index: -1; inset: 0; border-radius: 5.5px; background: var(--accent); opacity: 0; transition: opacity 0.6s ease-out; pointer-events: none; }
  .setting::before { inset-inline: -10px; }
  .lit::before { opacity: 0.18; transition-duration: 0.15s; }
  input[type=range] { width: 120px; accent-color: var(--accent); }
  output { width: 24px; font-size: 11px; font-variant-numeric: tabular-nums; text-align: right; color: var(--dim); }
  output.unit { width: 32px; white-space: pre; }
  .setting .lines { flex: none; display: grid; gap: 4px; }
  .lines label { display: flex; align-items: center; justify-content: flex-end; gap: 8px; }
  .ticks { position: relative; flex: none; }
  .ticks summary { max-width: 240px; padding: 3px 8px; border-radius: 6px; background: light-dark(#fff, rgb(255 255 255 / 0.1)); box-shadow: inset 0 0 0 1px var(--line); font-size: 13px; list-style: none; }
  .ticks summary::after { content: "⌄"; margin-left: 8px; color: var(--dim); }
  .ticks [role=menu] { position: absolute; z-index: 2; right: 0; top: calc(100% + 4px); min-width: 180px; padding: 5px; border-radius: 10px; background: light-dark(#f6f6f6, #28282a); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .ticks button { display: block; width: 100%; padding: 4px 9px 4px 25px; border-radius: 5px; text-align: left; }
  .ticks [aria-checked=true]::before { content: "✓"; display: inline-block; width: 16px; margin-left: -16px; }
  .ticks button:hover, .ticks button:focus-visible { background: light-dark(#2f7cf6, #2f6fe0); color: #fff; outline: 0; }
  .halves { flex: 1; min-height: 0; display: flex; }
  nav { flex: none; display: flex; flex-direction: column; gap: 2px; width: 179px; padding: 16px 10px 0; border-right: 1px solid light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  nav button { display: flex; align-items: center; gap: 6px; height: 30px; padding: 0 10px; border-radius: 7px; color: var(--dim); }
  nav span { flex: 1; }
  nav path { fill: none; stroke: currentColor; stroke-width: 1.5; stroke-linecap: round; stroke-linejoin: round; opacity: 0.5; }
  nav button:hover { background: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.04)); }
  nav [aria-current] { color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  .body { flex: 1; min-width: 0; min-height: 0; box-sizing: border-box; overflow-y: auto; scrollbar-width: thin; scrollbar-gutter: stable both-edges; padding: 20px 54px; }
  .member { display: grid; grid-template-columns: 240px minmax(0, 1fr); align-content: start; align-items: start; gap: 28px 34px; padding-inline: 34px; }
  .default { display: flex; align-items: center; gap: 12px; height: 36px; grid-column: 1 / -1; justify-self: center; margin-top: -6px; padding: 0 6px 0 16px; border-radius: 7px; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.12)); }
  .default button { display: flex; align-items: center; gap: 6px; height: 24px; padding: 0 10px; border-radius: 5.5px; font-weight: 500; color: #fff; background: var(--accent); }
  .word { margin: 0; padding: 10px; border-top: 1px solid var(--line); color: var(--dim); }
  p.foot { margin: -14px 10px 20px; font-size: 11px; }
  .over { margin: 0 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .card { margin-bottom: 20px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .body > .card:has(+ .card) { margin-bottom: 8px; }
  .about { display: flex; align-items: center; gap: 14px; padding: 14px; }
  .about img { flex: none; object-fit: contain; }
  .about > span { display: flex; flex-direction: column; align-items: flex-start; gap: 3px; min-width: 0; font-size: 12px; color: var(--dim); }
  .about button { padding: 0; border: 0; border-radius: 3px; background: none; font: 600 14px var(--font); color: light-dark(#000, #fff); cursor: pointer; }
  .about small { font-size: 11px; overflow-wrap: anywhere; user-select: text; }
  .setting { display: flex; align-items: center; gap: 14px; margin: 0 10px; padding: 9px 0; }
  .setting:not(:first-child) { border-top: 1px solid var(--line); }
  .setting > span { flex: 1; min-width: 0; }
  /* [SettingsFeatureRow] */
  .setting.pictured { padding: 10px 0; }
  .pictured > span > small { margin-top: 4px; }
  /* [SettingsBlurb, SettingsRule] */
  .intro { margin: 0 10px 20px; font-size: 13px; color: inherit; }
  .rule { width: auto; margin: 4px 0 24px; }
  /* [PreviewsPage] */
  .checks { padding: 14px; }
  .checks .setting { flex-direction: row-reverse; justify-content: flex-end; gap: 6px; margin: 0; padding: 0; border: 0; }
  .checks .setting + .setting { margin-top: 12px; }
  .checks .setting::before { inset: -3px -6px; }
  .checks .setting > span { flex: none; }
  .checks small { display: none; }
  .setting .segments { display: flex; flex: none; padding: 1px; border-radius: 6px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.08)); }
  .segments button { height: 22px; padding: 0 10px; border-radius: 5px; }
  .segments [aria-checked=true] { background: light-dark(#fff, rgb(255 255 255 / 0.25)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  b { display: block; font-weight: 400; }
  em svg { margin: 0 5px -2px 0; }
  .share .plain { display: flex; align-items: center; gap: 5px; }
  b.dim, em { color: var(--dim); font-style: normal; opacity: 1; }
  b.failed { color: light-dark(#ff3b30, #ff453a); }
  small { display: block; margin-top: 2px; font-size: 11px; color: var(--dim); }
  select { height: 24px; padding: 0 6px; border: 0; border-radius: 5.5px; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.08); }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  input[type=checkbox] { appearance: none; position: relative; flex: none; width: 26px; height: 15px; margin: 0; border-radius: 8px; background: light-dark(rgb(0 0 0 / 0.16), rgb(255 255 255 / 0.2)); transition: background 0.15s; }
  input[type=checkbox]::after { content: ""; position: absolute; left: 1px; top: 1px; width: 13px; height: 13px; border-radius: 50%; background: #fff; box-shadow: 0 1px 2px rgb(0 0 0 / 0.25); transition: translate 0.15s; }
  select:disabled, input:disabled { opacity: 0.45; }
  input[type=checkbox]:checked { background: var(--accent); }
  input[type=checkbox]:checked::after { translate: 11px 0; }
  .keyed { display: flex; flex-direction: column; gap: 30px; overflow: hidden; }
  /* ShortcutsPane.basics. */
  .basics { display: flex; align-items: center; gap: 8px; flex: none; align-self: center; height: 36px; padding: 0 12px; border-radius: 6px; color: var(--dim); font-size: 13px; background: light-dark(rgb(0 0 0 / 0.14), rgb(255 255 255 / 0.14)); }
  .basics button { display: flex; align-items: center; gap: 6px; height: 24px; padding: 0 10px; border-radius: 5.5px; color: #fff; font-weight: 500; background: var(--accent); }
  .shortcuts { display: flex; flex: 1; gap: 16px; width: 100%; max-width: 684px; min-height: 0; margin-inline: auto; }
  .ends { display: flex; align-items: center; gap: 6px; }
  .ends .dots { display: grid; place-items: center; box-sizing: border-box; width: 24px; height: 24px; padding: 0; border-radius: 50%; background: light-dark(rgb(0 0 0 / 0.14), rgb(255 255 255 / 0.14)); box-shadow: none; }
  .ends .dots::after { content: none; }
  .ends .ticks [role=menu] { top: auto; bottom: calc(100% + 4px); }
  .ends .ticks [role=menu] button { padding-left: 9px; white-space: nowrap; }
  .ends .ticks [role=menu] button:disabled { opacity: 0.4; background: none; color: inherit; }
  .list { display: flex; flex-direction: column; flex: none; width: 340px; max-width: 60%; overflow: hidden; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .search { display: flex; align-items: center; gap: 8px; flex: none; height: 46px; padding: 0 14px; color: var(--dim); background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); }
  .search input { flex: 1; min-width: 0; border: 0; outline: 0; background: none; color: light-dark(#000, #fff); font: 13px var(--font); user-select: text; }
  .scroll { overflow-y: auto; }
  .which { display: flex; flex: none; margin: 10px; padding: 2px; border-radius: 6px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.08)); }
  .which button { flex: 1; min-width: 0; height: 20px; padding: 0 6px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; border-radius: 5px; font-size: 12px; text-align: center; }
  .which button[aria-checked=true] { background: light-dark(#fff, rgb(255 255 255 / 0.2)); box-shadow: 0 0.5px 2px rgb(0 0 0 / 0.2); }
  small { display: block; overflow: hidden; text-overflow: ellipsis; font-size: 11px; color: var(--dim); }
  .none { margin: 0; padding: 24px; font-size: 13px; text-align: center; }
  .note { color: light-dark(rgb(201 92 0), rgb(255 159 10)); }
  .scroll h3 { margin: 0; padding: 0 16px; font-size: 13px; line-height: 28px; font-weight: 600; color: var(--dim); }
  .scroll h3:first-child { margin-bottom: 10px; border-bottom: 1px solid var(--line); }
  .scroll h3:not(:first-child) { margin-top: 20px; }
  .line { position: relative; isolation: isolate; display: flex; align-items: center; height: 48px; padding-right: 24px; }
  .line + .line::before { content: ""; position: absolute; top: 0; left: 24px; right: 24px; height: 1px; background: var(--line); }
  .line.chosen::after { content: ""; position: absolute; z-index: -1; inset: 4px 8px; border-radius: 8px; background: var(--accent); opacity: 0.09; }
  .line.chosen.shared::after { opacity: 0.175; }
  .command { display: flex; align-items: center; gap: 8px; flex: 1; min-width: 0; height: 100%; padding: 0 8px 0 24px; text-align: left; }
  .command svg { flex: none; }
  .command span { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .chip { flex: none; min-width: 64px; height: 24px; padding: 0 8px; border-radius: 5.5px; font: 500 12px/24px var(--font); text-align: center; white-space: nowrap; color: light-dark(rgb(0 0 0 / 0.6), rgb(255 255 255 / 0.85)); background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: inset 0 0 0 1px light-dark(transparent, rgb(255 255 255 / 0.035)); }
  .chip:hover { box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--accent) 40%, transparent); }
  .chip.on { position: relative; color: var(--accent); background: rgb(255 255 255 / 0.8); box-shadow: inset 0 0 0 1px var(--accent); outline: 0; }
  @media (prefers-reduced-motion: no-preference) {
    .chip { transition: color 0.15s ease-in-out, background-color 0.15s ease-in-out, box-shadow 0.15s ease-in-out; }
    /* [ShortcutChipRipple] a ring leaves it half a second in, then every 1.2 s: 4 out in 0.7 s, slower and fainter as it goes. */
    .chip.on::after { content: ""; position: absolute; inset: -1px; border: 1px solid var(--accent); border-radius: 6.5px; opacity: 0; pointer-events: none; animation: ring 1.2s 0.5s infinite; }
  }
  @keyframes ring { 0% { inset: -1px; border-radius: 6.5px; opacity: 0.7; animation-timing-function: cubic-bezier(0.333, 0.667, 0.667, 1); } 58.333%, 100% { inset: -5px; border-radius: 10.5px; opacity: 0; } }
  .detail { display: flex; flex-direction: column; align-items: flex-start; flex: 1; min-width: 0; }
  .caps { display: flex; flex-wrap: wrap; gap: 6px; }
  /* [ShortcutKeyCap, ShortcutKeyCapColors] The accent's rim, and a cap from it 85 to 67 % of the way to white. */
  .cap { position: relative; isolation: isolate; box-sizing: border-box; display: grid; place-items: center; min-width: 64px; height: 64px; padding: 0 10px 4px; border-radius: 12px; color: var(--accent); font-size: 30px; font-weight: 700; background: var(--accent); }
  .cap::before { content: ""; position: absolute; z-index: -1; inset: 4px 4px 8px; border-radius: 9px; background: linear-gradient(color-mix(in srgb, #fff 85%, var(--accent)), color-mix(in srgb, #fff 67%, var(--accent))); }
  .long { font-size: 20px; }
  .dim { opacity: 0.4; }
  h2 { margin: 22px 0 0; font-size: 14px; font-weight: 600; }
  h2.up { margin-top: 10px; }
  p { margin: 8px 0 0; font-size: 12px; line-height: 1.35; color: var(--dim); }
  hr { width: 100%; height: 1px; margin: 22px 0 16px; border: 0; background: var(--line); }
  .fill { flex: 1; }
  .plain { height: 24px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line); }
  /* PictureChoiceTile: the ring is 2.5 wide, 3 out from the picture. */
  .pictures { display: flex; justify-content: center; gap: 12px; padding: 12px 0 8px; }
  .pictures button { display: flex; flex-direction: column; align-items: center; gap: 4px; }
  .pictures .choice { position: relative; padding: 5.5px; border-radius: 13.5px; }
  .pictures .choice::after { content: ""; position: absolute; inset: 0; border-radius: inherit; box-shadow: inset 0 0 0 2.5px var(--accent); opacity: 0; transition: opacity 0.15s ease-out; pointer-events: none; }
  .pictures .choice :global(svg) { border-radius: 8px; outline: 1px solid light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); outline-offset: -1px; }
  .pictures b { font-weight: 400; }
  .pictures small { margin: 0; }
  .pictures [aria-checked=true] .choice::after { opacity: 1; }
  .pictures [aria-checked=true] b { font-weight: 600; }
  .setting .field { box-sizing: border-box; width: 200px; height: 24px; padding: 0 7px; border: 0; border-radius: 5.5px; outline: 0; font: 13px var(--font); color: inherit; background: light-dark(#fff, rgb(255 255 255 / 0.08)); box-shadow: inset 0 0 0 1px var(--line); user-select: text; }
  .setting .field:focus { box-shadow: inset 0 0 0 1px var(--line), 0 0 0 3px color-mix(in srgb, var(--accent) 45%, transparent); }
  .more { margin: -6px 8px 20px 0; }
  .key { display: grid; place-items: center; width: 28px; padding: 0; }
  .plain:disabled { opacity: 0.45; }
</style>
