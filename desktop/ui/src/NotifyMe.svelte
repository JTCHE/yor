<!-- Notify Me's popover (NotifyMePopover.swift, its sizes and colours), under the site controls: what to look for on the page, and how often. -->
<script lang="ts">
  import Arrow from "./Arrow.svelte";
  import { t } from "./l10n";
  import type { Command, NotifyMeState } from "./host";
  import type { MenuItem } from "./menus";
  import { fold, unfold } from "./motion";

  let { ask, sidebar, width, at, menu = false, send, open }: { ask: NotifyMeState; sidebar: boolean; width: number; /** The pane bar's site controls. */ at?: number[]; /** Its frequencies are open: Escape is theirs. */ menu?: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  // What is typed is the person's until it is sent.
  // svelte-ignore state_referenced_locally
  let text = $state(ask.lookFor), often = $state(ask.interval), wide = $state(1280), gone = false;
  const middle = $derived(at ? at[0]! + at[2]! / 2 : sidebar ? width - 26 : 144);
  const left = $derived(Math.max(8, Math.min(middle - 118, wide - 244)));
  const say = (title: string) => send({ do: "notifyMe", title });
  const confirm = () => send({ do: "notifyMe", title: "confirm", text, url: often });
  /** Under its button, ✓ on its own [NotifyMePopoverView.frequencyMenu]. */
  function choices(e: MouseEvent) {
    const at = (e.currentTarget as HTMLElement).getBoundingClientRect();
    open(ask.often.map((o) => ({ title: o.title, on: o.id === often, pick: () => (often = o.id) })), at.x, at.bottom + 4);
  }
</script>

<svelte:window bind:innerWidth={wide} onkeydown={(e) => { if (e.key === "Escape" && !gone && !menu && !e.defaultPrevented) { e.preventDefault(); say("close"); } }} />

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) say("close"); }}>
  <form class={["popover", { sidebar }]} aria-label={t("Notify Me")} style:left="{left}px" style:top={at && `${at[1]! + at[3]! + 9}px`} style:transform-origin="{middle - left}px -13px" in:unfold|global out:fold|global={() => (gone = true)} onsubmit={(e) => { e.preventDefault(); confirm(); }}>
    {#if at || sidebar}<Arrow at={middle - left} />{/if}
    <b>{t("Notify Me")}</b>
    <span class="page">{ask.page}</span>
    <!-- svelte-ignore a11y_autofocus -->
    <input bind:value={text} maxlength="300" autofocus placeholder={t("What should Cra look for?")} aria-label={t("What should Cra look for?")} />
    <p>{t("Leave empty to be told about any change.")}</p>
    <button type="button" class="often" aria-haspopup="menu" onclick={choices}>{t("Check ")}{ask.often.find((o) => o.id === often)?.title}</button>
    {#if ask.problem}<p class="problem" role="alert">{ask.problem}</p>{/if}
    <div>
      {#if ask.watched}<button type="button" onclick={() => say("stop")}>{t("Stop Watching")}</button>{/if}
      <button class="main">{ask.watched ? t("Done") : t("Notify Me")}</button>
    </div>
  </form>
</div>

<style>
  .veil { position: fixed; inset: 0; z-index: 30; }
  .popover { --surface: light-dark(#f5f5f6, #3b3b3d); --on: light-dark(#000, #fff); position: absolute; top: var(--hangTop); box-sizing: border-box; width: 236px; padding: 10px; border-radius: 10px; font-size: 12px; color: light-dark(rgb(0 0 0 / 0.88), rgb(255 255 255 / 0.88));
             background: var(--surface); box-shadow: 0 0 0 0.5px rgb(0 0 0 / 0.2), 0 6px 22px rgb(0 0 0 / 0.3); }
  .popover.sidebar { top: calc(var(--off, 0px) + 46px + var(--addressHeight) - 4px + 13px); }
  b, .page { display: block; overflow: hidden; line-height: 18px; white-space: nowrap; text-overflow: ellipsis; }
  b { font-size: 14px; font-weight: 600; }
  .page { line-height: 16px; }
  .page, p { color: light-dark(rgb(0 0 0 / 0.55), rgb(255 255 255 / 0.55)); }
  p { margin: 6px 0 10px; }
  p.problem { margin: 8px 0 0; color: light-dark(#d70015, #ff6961); }
  input { box-sizing: border-box; width: 100%; height: 28px; margin-top: 8px; padding: 0 8px; border: 0; border-radius: 4px; outline: 0; font: 13px var(--font); color: inherit; background: rgb(from var(--on) r g b / 0.06); }
  input::placeholder { color: rgb(from var(--on) r g b / 0.4); }
  form > div { display: flex; gap: 7px; margin-top: 10px; }
  /* Translate's two buttons [TranslatePopoverButton]. */
  button { flex: 1; min-width: 0; height: 32px; padding: 0 4px; border-radius: 4px; overflow: hidden; text-align: center; white-space: nowrap; text-overflow: ellipsis; font-size: 14px; font-weight: 600; color: rgb(from var(--on) r g b / 0.82); background: rgb(from var(--on) r g b / 0.06); }
  button:hover { background: rgb(from var(--on) r g b / 0.1); }
  button:active { background: rgb(from var(--on) r g b / 0.14); }
  .often { width: 100%; }
  .main { border-radius: 5.5px; color: rgb(from var(--on) r g b / 0.88); background: rgb(from var(--on) r g b / 0.3); box-shadow: inset 0 0 0 1px rgb(0 0 0 / 0.3); }
  .main:hover { background: rgb(from var(--on) r g b / 0.34); }
  .main:active { background: rgb(from var(--on) r g b / 0.38); }
</style>
