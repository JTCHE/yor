<!-- The translate popover (TranslatePopover.swift, its sizes and colours): under the bar's button, or the whole address of the sidebar. -->
<script lang="ts">
  import Arrow from "./Arrow.svelte";
  import { t } from "./l10n";
  import type { Command, TranslatePopover } from "./host";
  import { paneMenu, type MenuItem } from "./menus";
  import { fold, unfold } from "./motion";

  let { popover, field, spot, menu = false, send, open }: {
    popover: TranslatePopover; /** The sidebar, when it hangs from its address. */ field?: { x: number; w: number }; /** The page in the window: without a button, it is at its top. */ spot?: { x: number; y: number; w: number }; /** Its Options are open: Escape is theirs. */ menu?: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  let gone = false;
  const say = (title: string) => send({ do: "translate", title, id: popover.page });
  let wide = $state(1280), place = $state.raw<{ middle: number; top?: number }>({ middle: 200 });
  // The button may move with its bar; the field is as wide as its popover.
  $effect(() => {
    void popover;
    void wide;
    const at = field ? undefined : document.querySelector(`[data-translate="${CSS.escape(popover.page)}"]`)?.getBoundingClientRect();
    place = at ? { middle: at.x + at.width / 2, top: at.bottom + 9 } : field ? { middle: field.x + field.w / 2 } : { middle: spot ? spot.x + spot.w / 2 : wide / 2, top: (spot?.y ?? 0) + 13 };
  });
  const across = $derived(field ? Math.max(236, field.w - 18) : 236);
  const left = $derived(Math.max(8, Math.min(place.middle - across / 2, wide - across - 8)));
  function options(e: MouseEvent) {
    const at = (e.currentTarget as HTMLElement).getBoundingClientRect();
    open(paneMenu({ options: popover.options, id: popover.page }, "translate"), at.x, at.bottom + 4);
  }
</script>

<svelte:window bind:innerWidth={wide} onkeydown={(e) => { if (e.key === "Escape" && !gone && !menu && !e.defaultPrevented) { e.preventDefault(); say("close"); } }} />

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) say("close"); }}>
  <div class="popover" role="dialog" aria-label={t("Translation Options")} style:left="{left}px" style:top={place.top && `${place.top}px`} style:width="{across}px" style:transform-origin="{place.middle - left}px -13px" in:unfold|global out:fold|global={() => (gone = true)}>
    <Arrow at={place.middle - left} />
    <span class="badge" aria-hidden="true"><svg width="17" height="17" viewBox="0 0 17 17" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round"><path d="M1.500 13 5 4h.4L9 13M2.700 10.200h5M10.300 6h5M12.800 4.300V6M10.600 12.800c2-1 3.400-3.300 3.700-6.700M11 7.800c.6 2 2 3.700 4.300 4.700" /></svg></span>
    <p>{popover.prompt}</p>
    {#if popover.progress !== undefined}<progress max="1" value={popover.progress} aria-label={popover.prompt}></progress>{/if}
    {#if popover.detail}<small>{popover.detail}</small>{/if}
    <div class="buttons">
      {#if popover.asks}<button onclick={() => say("cancel")}>{t("Cancel")}</button>{:else}<button aria-haspopup="menu" onclick={options}>{t("Options")}</button>{/if}
      <!-- svelte-ignore a11y_autofocus -->
      {#if popover.button}<button class="main" autofocus onclick={() => say("press")}>{popover.button}</button>{/if}
    </div>
  </div>
</div>

<style>
  .veil { position: fixed; inset: 0; z-index: 30; }
  .popover { --surface: light-dark(rgb(245 245 246), rgb(59 59 61)); --on: light-dark(#000, #fff); position: absolute; top: calc(var(--off, 0px) + 46px + var(--addressHeight) - 4px + 13px); box-sizing: border-box; min-height: 102px; padding: 11px 10px 10px; border-radius: 10px;
             font-size: 14px; line-height: 17px; color: rgb(from var(--on) r g b / 0.8); background: var(--surface); box-shadow: 0 0 0 0.5px rgb(0 0 0 / 0.2), 0 6px 22px rgb(0 0 0 / 0.3); }
  .badge { position: absolute; left: 10px; top: 11px; display: grid; place-items: center; width: 32px; height: 32px; border-radius: 50%; color: rgb(from var(--on) r g b / 0.82); background: rgb(from var(--on) r g b / 0.06); }
  p { display: flex; align-items: center; min-height: 32px; margin: 0 0 0 40px; overflow-wrap: anywhere; }
  small { display: block; margin: 8px 2px 0; font-size: 12px; line-height: 16px; color: rgb(from var(--on) r g b / 0.6); font-variant-numeric: tabular-nums; }
  progress { display: block; width: 100%; height: 4px; margin-top: 10px; border-radius: 2px; overflow: hidden; appearance: none; background: rgb(from var(--on) r g b / 0.1); }
  progress::-webkit-progress-bar { background: none; }
  progress::-webkit-progress-value { border-radius: 2px; background: rgb(from var(--on) r g b / 0.6); transition: width 0.15s; }
  .buttons { display: flex; gap: 7px; margin-top: 17px; }
  small ~ .buttons { margin-top: 12px; }
  button { flex: 1; min-width: 0; height: 32px; padding: 0 4px; border-radius: 4px; overflow: hidden; text-align: center; white-space: nowrap; text-overflow: ellipsis; font-size: 14px; font-weight: 600; color: rgb(from var(--on) r g b / 0.82); background: rgb(from var(--on) r g b / 0.06); }
  button:hover { background: rgb(from var(--on) r g b / 0.1); }
  button:active { background: rgb(from var(--on) r g b / 0.14); }
  .main { border-radius: 5.5px; color: rgb(from var(--on) r g b / 0.88); background: rgb(from var(--on) r g b / 0.3); box-shadow: inset 0 0 0 1px rgb(0 0 0 / 0.3); }
  .main:hover { background: rgb(from var(--on) r g b / 0.34); }
  .main:active { background: rgb(from var(--on) r g b / 0.38); }
</style>
