<script lang="ts">
  import { t } from "./l10n";
  import type { Command } from "./host";
  let { id, title, send }: { id: string; title: string; send: (c: Command) => void } = $props();
  let done = false;
  function end(value?: string) { if (!done) { done = true; send({ do: "renameItem", id, title: value }); } }
  const focus = (node: HTMLInputElement): void => { node.focus(); node.select(); };
</script>

<input {@attach focus} value={title} aria-label={t("Name")} spellcheck="false" onclick={(e) => e.stopPropagation()}
  onkeydown={(e) => { e.stopPropagation(); if (e.ctrlKey && !e.shiftKey && e.key.toLowerCase() === "z" && e.currentTarget.value === title) send({ do: "act", id, title: "undoNew" }); else if (e.key === "Enter") end(e.currentTarget.value); else if (e.key === "Escape") end(); }}
  onkeyup={(e) => e.preventDefault()} onblur={(e) => end(e.currentTarget.value)} />

<style>
  input { flex: 1; min-width: 0; padding: 0; border: 0; outline: 0; background: none; color: inherit; font: inherit; user-select: text; }
</style>
