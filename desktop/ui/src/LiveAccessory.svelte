<script lang="ts">
  import { t } from "./l10n";
  // The end of a live folder's row (FolderRowView.rebuildAccessory): a spinner while it is read, else the warning, else the
  // refresh button under the pointer.
  import type { Command, Row } from "./host";
  import { tip } from "./hangs";
  import Icon from "./Icon.svelte";
  let { row, send }: { row: Row; send: (c: Command) => void } = $props();
  const live = $derived(row.live!);
  const act = (title: string) => send({ do: "liveFolder", id: row.id, title });
</script>

{#if live.busy}<span class="slot" role="progressbar" aria-label={t("Updating %@", row.title)}><i class="spinner"></i></span>
{:else if live.warning}<button class="slot" {@attach tip(() => ({ text: live.warning?.help ?? "" }))} aria-label={live.warning.help} onclick={() => act("warning")}><Icon name={live.warning.symbol === "key" ? "key" : "warning"} size={13} line={1.2} /></button>
{:else}<button class="slot refresh" {@attach tip(() => ({ text: live.help }))} aria-label={live.help} onclick={() => act("refresh")}><Icon name="reload" size={12} line={1.4} /></button>{/if}

<style>
  .slot { display: grid; place-items: center; flex: none; width: 26px; height: 26px; margin-right: 4px; border-radius: 6px; color: var(--secondary); }
  button:hover { background: var(--hover); }
  .refresh { display: none; }
  :global(.row:hover) > .refresh, .refresh:focus-visible { display: grid; }
  i { box-sizing: border-box; width: 12px; height: 12px; border: 1.5px solid var(--separator); border-top-color: var(--secondary); border-radius: 50%; animation: turn 0.8s linear infinite; }
  @keyframes turn { to { rotate: 1turn; } }
</style>
