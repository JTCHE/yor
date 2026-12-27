<script lang="ts">
  import { t } from "./l10n";
  import type { Command } from "./host";

  /** A tab on screen whose page another window has (PageElsewhere.look): its last picture, dimmed over the window's ground,
      until this window is used again. Any use of it brings the page: the window tells so itself, and a press here does too. */
  let { window, id, send }: { window: string; id: string; send: (c: Command) => void } = $props();
  const at = Date.now();
  let missing = $state(false);
</script>

<div class="elsewhere" data-elsewhere={id} role="img" aria-label={t("Open in another window")} onpointerdown={() => send({ do: "activateWindow" })}>
  {#if !missing}<img src="./away/{window}/{id}.jpg?{at}" alt="" onerror={() => (missing = true)} />{/if}
</div>

<style>
  .elsewhere { position: absolute; inset: 0; border-radius: inherit; overflow: hidden; }
  img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: top left; opacity: 0.6; }
</style>
