<!-- Notify Me's popover (NotifyMePopover.swift, its sizes and colours), under the site controls: what to look for on the page, and how often. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import { t } from "./l10n";
  import type { Command, NotifyMeState } from "./host";

  let { ask, sidebar, width, at, send }: { ask: NotifyMeState; sidebar: boolean; width: number; /** The pane bar's site controls. */ at?: number[]; send: (c: Command) => void } = $props();
  // What is typed is the person's until it is sent.
  // svelte-ignore state_referenced_locally
  let text = $state(ask.lookFor), often = $state(ask.interval), wide = $state(1280);
  const middle = $derived(at ? at[0]! + at[2]! / 2 : sidebar ? width - 26 : 144);
  const left = $derived(Math.max(8, Math.min(middle - 118, wide - 244)));
  const say = (title: string) => send({ do: "notifyMe", title });
  const confirm = () => send({ do: "notifyMe", title: "confirm", text, url: often });
</script>

<svelte:window bind:innerWidth={wide} onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) { e.preventDefault(); say("close"); } }} />

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) say("close"); }}>
  <form class={["popover", { sidebar }]} aria-label={t("Notify Me")} style:left="{left}px" style:top={at && `${at[1]! + at[3]! + 9}px`} transition:fade={{ duration: 120 }} onsubmit={(e) => { e.preventDefault(); confirm(); }}>
    <b>{t("Notify Me")}</b>
    <span class="page">{ask.page}</span>
    <!-- svelte-ignore a11y_autofocus -->
    <input bind:value={text} maxlength="300" autofocus placeholder={t("What should Cra look for?")} aria-label={t("What should Cra look for?")} />
    <p>{t("Leave empty to be told about any change.")}</p>
    <select bind:value={often} aria-label={t("Frequency")}>{#each ask.often as o (o.id)}<option value={o.id}>{t("Check ")}{o.title}</option>{/each}</select>
    {#if ask.problem}<p class="problem" role="alert">{ask.problem}</p>{/if}
    <div>
      {#if ask.watched}<button type="button" onclick={() => say("stop")}>{t("Stop Watching")}</button>{/if}
      <button class="main">{ask.watched ? t("Done") : t("Notify Me")}</button>
    </div>
  </form>
</div>

<style>
  .veil { position: fixed; inset: 0; z-index: 30; }
  .popover { position: absolute; top: var(--hangTop); box-sizing: border-box; width: 236px; padding: 10px; border-radius: 10px; font-size: 12px; color: light-dark(rgb(0 0 0 / 0.88), rgb(255 255 255 / 0.88));
             background: light-dark(#f5f5f6, #3b3b3d); box-shadow: 0 0 0 0.5px rgb(0 0 0 / 0.2), 0 6px 22px rgb(0 0 0 / 0.3); }
  .popover.sidebar { top: calc(var(--off, 0px) + 46px + var(--addressHeight) - 4px + 13px); }
  b, .page { display: block; overflow: hidden; line-height: 18px; white-space: nowrap; text-overflow: ellipsis; }
  b { font-size: 14px; font-weight: 600; }
  .page { line-height: 16px; }
  .page, p { color: light-dark(rgb(0 0 0 / 0.55), rgb(255 255 255 / 0.55)); }
  p { margin: 6px 0 10px; }
  p.problem { margin: 8px 0 0; color: light-dark(#d70015, #ff6961); }
  input, select, button { box-sizing: border-box; width: 100%; border: 0; font: inherit; color: inherit; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.09)); }
  input { height: 28px; margin-top: 8px; padding: 0 8px; border-radius: 4px; font-size: 13px; }
  input::placeholder { color: light-dark(rgb(0 0 0 / 0.4), rgb(255 255 255 / 0.4)); }
  select, button { height: 32px; border-radius: 6px; font-size: 14px; }
  select { padding: 0 8px; }
  button { text-align: center; }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #2b2b2d); }
  div > button { flex: 1; min-width: 0; padding: 0 4px; font-size: 13px; }
  form > div { display: flex; gap: 7px; margin-top: 10px; }
  .main { color: #fff; background: #3b6cf6; }
</style>
