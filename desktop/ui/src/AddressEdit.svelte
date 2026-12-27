<!-- The address edited where it is drawn (Settings ▸ Address bar, SidebarAddressEdit): all of it selected, Return goes there, Escape and a press elsewhere put it back. -->
<script lang="ts">
  import { untrack } from "svelte";
  import type { Command } from "./host";
  import { t } from "./l10n";
  let { id, url, ends, send }: { id: string; url: string; ends: () => void; send: (c: Command) => void } = $props();
  /** As it opens: the page may go on to another address while one is typed. */
  const take = (node: HTMLInputElement): void => { node.value = untrack(() => url); node.focus(); node.select(); };
  function key(event: KeyboardEvent & { currentTarget: HTMLInputElement }) {
    if (event.isComposing || (event.key !== "Enter" && event.key !== "Escape")) return;
    event.preventDefault();
    event.stopPropagation();
    // Without a text it only gives the keys back to the page.
    send({ do: "address", id, title: event.key === "Enter" ? event.currentTarget.value : "" });
    ends();
  }
</script>

<input {@attach take} onkeydown={key} onblur={ends} aria-label={t("Edit address")} spellcheck="false" autocomplete="off" />

<style>
  input { flex: 1; min-width: 0; width: 100%; padding: 0; border: 0; outline: 0; background: none; font: inherit; color: inherit; user-select: text; }
</style>
