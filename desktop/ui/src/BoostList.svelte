<!-- Library ▸ Boosts (LibraryBoostRow.swift; its measures). -->
<script lang="ts">
  import ScrollEdge from "./ScrollEdge.svelte";
  import { t } from "./l10n";
  import { boost, boostRowMenu } from "./boosts";
  import type { BoostRow, Command } from "./host";
  import Icon from "./Icon.svelte";
  import { icons, iconSource } from "./icons.svelte";
  import type { MenuItem } from "./menus";

  let { boosts, dark, send, open }: { boosts: BoostRow[]; dark: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  let renaming = $state<string>();
  /** Sites with no icon: the engine answers nothing rather than its globe. */
  const bare = $state<Record<string, number>>({});
  const engine = !!window.craEngine;
  const turn = (host: string) => icons.turns[host] ?? 0;
  const none = (host: string) => { bare[host] = turn(host); send({ do: "iconWanted", url: `https://${host}/` }); };
  function rename(row: BoostRow, name: string) {
    if (renaming !== row.id) return;
    renaming = undefined;
    if (name.trim() && name.trim() !== row.name) send(boost("rename", { id: row.id, url: name }));
  }
  let list = $state<HTMLElement>();
  const focus = (node: HTMLInputElement): void => { node.focus(); node.select(); };
</script>

<div class={["list", { dark }]} bind:this={list}>
  {#each boosts as row (row.id)}
    <div class={["row", { off: !row.on, naming: renaming === row.id }]} role="presentation" oncontextmenu={(e) => { e.preventDefault(); open(boostRowMenu(row, () => (renaming = row.id)), e.clientX, e.clientY); }}>
      <button class="open" aria-label={row.on ? `${row.name}, ${row.host}` : t("%@, %@, off", row.name, row.host)} onclick={() => send(boost("visit", { id: row.id }))}>
        <span class="tile">
          <span class="icon">{#if engine && bare[row.host] !== turn(row.host)}<img src={iconSource(`https://${row.host}/`, undefined, 64)} width="22" height="22" alt="" onerror={() => none(row.host)} />{:else}<i><Icon name="brush" size={22} line={1.6} /></i>{/if}</span>
          {#if !row.on}<svg width="44" height="44" fill="none" stroke-linecap="round" aria-hidden="true"><path d="M9 35 35 9" stroke="#fff" stroke-opacity="0.550" stroke-width="6.500" /><path d="M9 35 35 9" stroke="#000" stroke-opacity="0.500" stroke-width="3.500" /></svg>{/if}
        </span>
        <span class="title">{#if renaming !== row.id}{row.name}{/if}</span><span class="detail">{row.host}</span>
      </button>
      {#if renaming === row.id}<input {@attach focus} aria-label={t("Name")} value={row.name} spellcheck="false" onblur={(e) => rename(row, e.currentTarget.value)}
        onkeydown={(e) => { e.stopPropagation(); if (e.key === "Enter") rename(row, e.currentTarget.value); else if (e.key === "Escape") renaming = undefined; }} onkeyup={(e) => e.preventDefault()} />{/if}
      <button class="switch" role="switch" aria-checked={row.on} aria-label={t("Boost on")} onclick={() => send(boost("toggle", { id: row.id }))}></button>
    </div>
  {/each}
</div>
<ScrollEdge {list} {dark} told={boosts} />

<style>
  /* LibraryView's switchTint and switchKnob. */
  .list { --tint: var(--folderTint); --knob: var(--folderFill); flex: 1; min-height: 0; margin-top: 10px; padding-bottom: 12px; overflow-y: auto; scrollbar-width: none; }
  .dark { --tint: rgb(255 255 255 / 0.85); --knob: rgb(38 38 38); }
  .row { position: relative; height: 56px; margin: 0 9px 0 7px; border-radius: 12px; }
  .row:hover, .naming { background: var(--hover); }
  .open { display: block; position: relative; width: 100%; height: 100%; }
  .tile { position: absolute; left: 6px; top: 6px; width: 44px; height: 44px; border: 3px solid #fff; border-radius: 10px; background: rgb(237 237 237); box-shadow: 0 1px 2px rgb(0 0 0 / 0.12); }
  .icon { position: absolute; left: 8px; top: 8px; width: 22px; height: 22px; }
  .icon img, .icon i { display: block; }
  .icon i { color: rgb(0 0 0 / 0.5); }
  .off .icon { opacity: 0.5; }
  .tile svg { position: absolute; left: -3px; top: -3px; }
  .title, .detail, input { position: absolute; left: 58px; right: 8px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .title, input { top: 11px; height: 17px; font-size: 14px; line-height: 17px; color: rgb(var(--i) / 0.85); }
  .detail { top: 30px; font-size: 12px; line-height: 15px; color: rgb(var(--i) / 0.5); }
  .row:hover .title, .row:hover .detail, .naming .title, .naming .detail, input { right: 54px; }
  input { width: calc(100% - 112px); padding: 0; border: 0; outline: 0; background: none; font-family: var(--font); user-select: text; }
  .switch { position: absolute; right: 10px; top: 16px; width: 36px; height: 24px; border-radius: 12px; opacity: 0; background: rgb(var(--i) / 0.16); transition: background 0.15s ease-in-out; }
  .row:hover .switch, .naming .switch, .switch:focus-visible { opacity: 1; }
  .switch::before { content: ""; position: absolute; left: 3px; top: 3px; width: 18px; height: 18px; border-radius: 50%; background: var(--knob); box-shadow: 0 0.5px 1px rgb(0 0 0 / 0.2); transition: translate 0.15s ease-in-out; }
  .switch[aria-checked="true"] { background: var(--tint); }
  .switch[aria-checked="true"]::before { translate: 12px; }
</style>
