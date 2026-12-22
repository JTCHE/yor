<!-- The downloads over the Library button (DownloadsTray.swift, its measures): four at most, the newest at the bottom, 2 px
     past the tab list's area; they rise 5 px and fade in, the bottom one first. -->
<script lang="ts">
  import { t } from "./l10n";
  import Badge from "./DownloadBadge.svelte";
  import type { Command, Download } from "./host";
  import { icon, thumbnail } from "./media";
  import { downloadMenu, type MenuItem } from "./menus";

  let { rows, shown, send, open }: { rows: Download[]; shown: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number, up?: boolean) => void } = $props();
  /** Files the system has no icon for: the Mac's blank tile. */
  const bare = $state<Record<string, boolean>>({});
  /** Pictures that couldn't be drawn: their file's icon. */
  const plain = $state<Record<string, boolean>>({});
  /** The file goes with the pointer, to a page, a folder or another program: the engine's own drag, the page has no way to. */
  function take(event: DragEvent, row: Download) {
    event.preventDefault();
    if (row.path) act(row, "drag");
  }
  const act = (row: Download, title: string) => send({ do: "downloadAct", title, url: row.id });
  function menu(event: MouseEvent, row: Download) {
    event.preventDefault();
    open(downloadMenu(row), event.clientX, event.clientY, true);
  }
</script>

<ul class={{ shown }} aria-label={t("Downloads")}>
  {#each rows as row, i (row.id)}
    <li style:transition-delay="{(rows.length - 1 - i) * (shown ? 25 : 15)}ms">
      <button class={["row", { file: row.path }]} draggable={!!row.path} ondragstart={(e) => take(e, row)} oncontextmenu={(e) => menu(e, row)} onclick={() => row.path && act(row, "open")}>
        <span class="picture">
          {#if row.picture === "badge"}<Badge progress={row.progress ?? 0} size={24} />
          {:else if row.path && row.stamp !== undefined && !plain[row.path]}<img class="shot" onerror={() => (plain[row.path!] = true)} src={thumbnail({ path: row.path, stamp: row.stamp }, 40)} draggable="false" alt="" />
          {:else if row.path && bare[row.path]}<i></i>
          {:else if row.path}<img onerror={() => (bare[row.path!] = true)} src={icon(row)} draggable="false" alt="" />{/if}
        </span>
        <span class="name">{row.name}</span><span class="line">{row.line}</span>
      </button>
      {#if row.picture === "badge"}<button class="cancel" aria-label={t("Cancel Download")} onclick={() => act(row, "cancel")}><svg width="10" height="10" viewBox="0 0 10 10" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" aria-hidden="true"><path d="m1.500 1.500 7 7M8.500 1.500l-7 7" /></svg></button>{/if}
    </li>
  {/each}
</ul>

<style>
  ul { position: absolute; left: 0; right: 0; bottom: -6px; margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: 8px; pointer-events: none; }
  .shown { pointer-events: auto; }
  li { position: relative; height: 48px; margin: 0 4px; opacity: 0; translate: 0 5px; transition: opacity 0.05s ease-in, translate 0.05s ease-in; }
  .shown li { opacity: 1; translate: 0 0; transition: opacity 0.12s ease-out, translate 0.12s ease-out; }
  @starting-style { .shown li { opacity: 0; translate: 0 5px; } }
  .row { display: grid; grid-template: 17px 15px / 1fr; align-content: center; gap: 3px; width: 100%; height: 100%; padding: 0 34px 0 57px; border-radius: 10px; text-align: left; }
  li:hover .row { background: var(--hover); }
  .row.file:active { background: var(--selected); }
  .picture { position: absolute; left: 4px; top: 4px; display: grid; place-items: center; width: 40px; height: 40px; border-radius: 6px; overflow: hidden; }
  .shot { width: 100%; height: 100%; object-fit: cover; }
  .picture i { width: 100%; height: 100%; background: rgb(255 255 255 / 0.9); }
  .name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 14px; line-height: 17px; color: var(--ink); }
  .line { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 12px; line-height: 15px; color: var(--secondary); }
  .cancel { position: absolute; right: 5px; top: 12px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; color: var(--secondary); }
  li:hover .cancel { background: var(--hover); }
</style>
