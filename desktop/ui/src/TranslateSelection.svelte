<!-- A selection's translation beside it, over the page (SelectionTranslatePopoverView, 300 wide). A click beside it or a scroll closes it. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import { t } from "./l10n";
  import type { Command, TranslatedSelection } from "./host";

  let { selection, spot, send }: { selection: TranslatedSelection; /** The page in the window. */ spot?: { x: number; y: number; w: number; h: number }; send: (c: Command) => void } = $props();
  const say = (title: string) => send({ do: "translate", title: `selection:${title}` });
  let wide = $state(1280), tall = $state(800), height = $state(84);
  const at = $derived.by(() => {
    const x = (spot?.x ?? 0) + selection.x, y = (spot?.y ?? 0) + selection.y, gap = 9;
    const [left, top] = selection.side === "below" ? [x - 150, y + gap] : selection.side === "above" ? [x - 150, y - gap - height] : selection.side === "right" ? [x + gap, y - height / 2] : [x - gap - 300, y - height / 2];
    return { left: Math.max(8, Math.min(left, wide - 308)), top: Math.max(8, Math.min(top, tall - height - 8)) };
  });
</script>

<svelte:window bind:innerWidth={wide} bind:innerHeight={tall} onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) { e.preventDefault(); say("close"); } }} />

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) say("close"); }} onwheel={(e) => { if (e.target === e.currentTarget) say("close"); }}>
  <div class="popover" role="dialog" aria-label={t("Translation")} style:left="{at.left}px" style:top="{at.top}px" bind:offsetHeight={height} transition:fade={{ duration: 120 }}>
    {#if selection.text !== undefined}<p class="text" lang="">{selection.text}</p>{:else}
      {#if selection.asks}<b>{selection.asks}</b>{/if}
      <p role="status">{selection.note}</p>
      {#if selection.progress !== undefined}<progress max="1" value={selection.progress} aria-label={t("Downloading languages…")}></progress>{/if}
    {/if}
    {#if selection.asks}<button onclick={() => say("download")}>{t("Download")}</button>{:else}<button disabled={selection.text === undefined} onclick={() => say("copy")}>{t("Copy")}</button>{/if}
  </div>
</div>

<style>
  .veil { position: fixed; inset: 0; z-index: 30; }
  .popover { position: absolute; box-sizing: border-box; width: 300px; padding: 12px; border-radius: 10px; font-size: 13px; line-height: 16px; color: light-dark(rgb(0 0 0 / 0.55), rgb(255 255 255 / 0.55));
             background: light-dark(#f5f5f6, #3b3b3d); box-shadow: 0 0 0 0.5px rgb(0 0 0 / 0.2), 0 6px 22px rgb(0 0 0 / 0.3); }
  p { max-height: 200px; margin: 0 0 10px; overflow-y: auto; white-space: pre-wrap; overflow-wrap: anywhere; unicode-bidi: plaintext; text-align: start; }
  .text, b { color: light-dark(rgb(0 0 0 / 0.88), rgb(255 255 255 / 0.88)); }
  .text { user-select: text; }
  b { display: block; margin-bottom: 4px; font-weight: 600; }
  progress { display: block; width: 100%; height: 4px; margin-bottom: 10px; accent-color: currentColor; }
  button { height: 28px; padding: 0 14px; border-radius: 6px; text-align: center; color: light-dark(rgb(0 0 0 / 0.88), rgb(255 255 255 / 0.88)); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.1)); }
  button:disabled { opacity: 0.45; }
</style>
