<script lang="ts">
  import { t } from "./l10n";
  import type { Snippet } from "svelte";
  import { look, springEase } from "./peek";

  /** One of a Peek's round buttons (PeekControlButton): it lifts under the pointer and gives under a press, or as `pressed`
      goes up; Close widens into the Confirm pill while `hold` is set. */
  let { label, tip, pressed, hold, held, act, children }: {
    label: string; tip: string; pressed: number; hold?: { help: string }; held?: Snippet; act: (event: MouseEvent) => void; children: Snippet;
  } = $props();
  let over = $state(false), down = $state(false), byKey = $state(false), settling = $state(look.hover);
  const now = $derived(down || byKey ? (over ? look.hoveredPressed : look.pressed) : over ? look.hovered : look.rest);
  let word = $state(0);

  // The last press was before this button was there.
  // svelte-ignore state_referenced_locally
  let last = pressed;
  $effect(() => {
    if (pressed === last) return;
    last = pressed;
    [settling, byKey] = [look.press, true];
    const up = setTimeout(() => (byKey = false), look.keyPress);
    return () => clearTimeout(up);
  });
  const [width, height] = look.button as [number, number];
</script>

<button aria-label={hold ? t("Confirm") : label} title={hold?.help ?? tip} data-control
  onpointerenter={() => ([settling, over] = [look.hover, true])} onpointerleave={() => ([settling, over, down] = [down ? look.press : look.hover, false, false])}
  onpointerdown={() => ([settling, down] = [look.press, true])} onpointerup={() => (down = false)} onclick={act}
  style:width="{hold ? width + look.holdSpacing + word : width}px" style:height="{height}px" style:--move={springEase(settling)} style:--pill={springEase(look.pill)}
  style:transform="scale({now.scale})">
  <span class="face" style:transform="translateY({-now.lift}px)" style:background={hold ? look.holdFill : undefined} style:color={hold ? "#fff" : undefined}
    style:box-shadow="0 {look.shadowDrop}px {2 * now.radius}px rgb(0 0 0 / {now.shadow})">
    <i style:opacity={hold ? 0 : 1}>{@render children()}</i>
    {#if held}<i style:opacity={hold ? 1 : 0}>{@render held()}</i>
      <b bind:offsetWidth={word} style:left="{width - look.holdPadding + look.holdSpacing}px" style:font-size="{look.holdSize}px" style:opacity={hold ? 1 : 0}
        style:transform="translateX({hold ? 0 : -(width - look.holdPadding + look.holdSpacing + word)}px)">{t("Confirm")}</b>{/if}
  </span>
</button>

<style>
  button { position: relative; display: block; padding: 0; transition: transform var(--move), width var(--pill); }
  .face { position: absolute; inset: 0; border-radius: 99px; overflow: hidden; color: var(--peekInk); background: var(--peekFill); transition: transform var(--move), box-shadow var(--move), background-color var(--pill); }
  i { position: absolute; left: 0; top: 0; width: 34px; height: 100%; display: grid; place-items: center; transition: opacity var(--pill); }
  b { position: absolute; top: 0; bottom: 0; display: flex; align-items: center; font-weight: 500; white-space: nowrap; transition: opacity var(--pill), transform var(--pill); }
</style>
