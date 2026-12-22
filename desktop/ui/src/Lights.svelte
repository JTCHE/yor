<!-- The window's own buttons, the Mac's: the desktop's title bar is gone. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command } from "./host";
  let { only = false, send }: { /** The other two do nothing here. */ only?: boolean; send: (c: Command) => void } = $props();
</script>

<div class="lights" data-control>
  <button class="shut" aria-label={t("Close window")} onclick={() => send({ do: "closeWindow" })}></button>
  {#if only}<i></i><i></i>{:else}<button class="small" aria-label={t("Minimize window")} onclick={() => send({ do: "minimizeWindow" })}></button>
  <button class="big" aria-label={t("Zoom window")} onclick={() => send({ do: "zoomWindow" })}></button>{/if}
</div>

<style>
  /* [TrafficLightLayout] */
  .lights { display: flex; gap: calc(var(--lightsPitch) - 14px); margin-left: var(--lightsLeading); }
  i { width: 14px; height: 14px; border-radius: 50%; background: light-dark(rgb(0 0 0 / 0.12), rgb(255 255 255 / 0.18)); }
  .lights button { width: 14px; height: 14px; border-radius: 50%; box-shadow: inset 0 0 0 0.5px rgb(0 0 0 / 0.15); }
  .shut { background: #ff5f57; }
  .small { background: #febc2e; }
  .big { background: #28c840; }
  .lights button { display: grid; place-items: center; font: 700 11px/1 var(--font); color: rgb(0 0 0 / 0.55); }
  .lights:hover .shut::before { content: "×"; }
  .lights:hover .small::before { content: "−"; }
  .lights:hover .big::before { content: "+"; }
</style>
