<script lang="ts">
  import { t } from "./l10n";
  import type { Command } from "./host";
  let { id, title, send }: { id: string; title: string; send: (c: Command) => void } = $props();
  let done = false, settled = false;
  function end(value?: string, keyed = false) { if (!done) { done = true; send({ do: "renameItem", id, title: value, ...(keyed ? { on: true } : {}) }); } }
  /** The menu it came from gives the keys back to the page as it goes, before or after this field is there: it asks for them, for as long as that takes. */
  const focus = (node: HTMLInputElement) => {
    node.focus();
    node.select();
    const ask = () => { if (!document.hasFocus()) send({ do: "takeKeys" }); };
    const asks = [0, 60, 200].map((ms) => setTimeout(ask, ms)), rest = setTimeout(() => (settled = true), 400);
    return () => { asks.forEach(clearTimeout); clearTimeout(rest); };
  };
  /** Another part of the window was pressed, or another window: not the page that took the keys as the menu went. */
  const left = (value: string) => { if (settled || document.hasFocus()) end(value); };
</script>

<input {@attach focus} value={title} aria-label={t("Name")} spellcheck="false" onclick={(e) => e.stopPropagation()}
  onkeydown={(e) => { e.stopPropagation(); if (e.ctrlKey && !e.shiftKey && e.key.toLowerCase() === "z" && e.currentTarget.value === title) send({ do: "act", id, title: "undoNew" }); else if (e.key === "Enter") end(e.currentTarget.value, true); else if (e.key === "Escape") end(undefined, true); }}
  onkeyup={(e) => e.preventDefault()} onblur={(e) => left(e.currentTarget.value)} />

<style>
  input { flex: 1; min-width: 0; padding: 0; border: 0; outline: 0; background: none; color: inherit; font: inherit; user-select: text; }
  /* [SidebarRowViews] The row's ink stays, on a fifth of it. */
  input::selection { color: inherit; background: color-mix(in srgb, currentColor 20%, transparent); }
</style>
