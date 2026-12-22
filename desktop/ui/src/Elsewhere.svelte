<script lang="ts">
  import { t } from "./l10n";
  import type { Command } from "./host";

  /** A tab on screen whose page another window has (PageElsewhere, ElsewhereStandIn): its last picture, dimmed over the
      window's ground, and the way to bring it here. */
  let { window, id, send }: { window: string; id: string; send: (c: Command) => void } = $props();
  const at = Date.now();
  let missing = $state(false);
</script>

<div class="elsewhere" data-elsewhere={id}>
  {#if !missing}<img src="./away/{window}/{id}.jpg?{at}" alt="" onerror={() => (missing = true)} />{/if}
  <div class="card">
    <svg width="33" height="26" viewBox="0 0 33 26" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" aria-hidden="true">
      <path d="M8 16H4a3 3 0 0 1-3-3V4a3 3 0 0 1 3-3h15a3 3 0 0 1 3 3v2M1 6h21" /><rect x="11" y="9" width="21" height="16" rx="3" /><path d="M11 14h21" /></svg>
    <div><h2>{t("Open in another window")}</h2><p>{t("A page shows in one window at a time. Click here to see it in this window.")}</p></div>
    <button onclick={() => send({ do: "activateWindow" })}>{t("Show Here")}</button>
  </div>
</div>

<style>
  .elsewhere { position: absolute; inset: 0; display: grid; place-items: center; border-radius: inherit; overflow: hidden; }
  img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: cover; object-position: top left; opacity: 0.6; }
  /* PageStandInCard, with DialogPalette.dark's colours. */
  .card { position: relative; display: flex; flex-direction: column; align-items: center; gap: 14px; box-sizing: border-box; width: 320px; max-width: 100%; padding: 22px 24px; border-radius: 16px; background: #161c2f; color: #ebebef; text-align: center; }
  .card div { display: flex; flex-direction: column; gap: 4px; }
  h2 { margin: 0; font-size: 15px; font-weight: 600; color: #fff; }
  p { margin: 0; font-size: 12px; color: #b8b9c4; }
  button { position: relative; height: 37px; padding: 0 12px 0 12.5px; border-radius: 8px; font-size: 13px; font-weight: 500; color: #fff; background: #3239fb; box-shadow: inset 0 0 0 1px #5b61fd, 0 1.5px #2c3475; transition: background 0.1s ease-out; }
  button:hover { background: color-mix(in srgb, #000 10%, #3239fb); }
</style>
