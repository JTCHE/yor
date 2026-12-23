<script lang="ts">
  // ShinyToast: the theme's colours over the page with a sheen on them, springing out of its top's middle.
  import { t } from "./l10n";
  import type { Command, Palette, ShellState } from "./host";
  import { moves, pop, pulse, shrink } from "./motion";
  let { toast, tones, little = false, cover, send }: {
    toast: NonNullable<ShellState["toast"]>; tones?: Palette["toast"]; /** In a Little Window, whose colours are its own. */ little?: boolean;
    cover?: (...moves: unknown[]) => (node: HTMLElement) => (() => void); send: (c: Command) => void;
  } = $props();
  let pill = $state<HTMLElement>(), told: number | undefined;
  // Another one bumps the one that is up.
  $effect(() => { const n = toast.n; if (told !== undefined && told !== n && pill && moves()) pulse(pill); told = n; });
  const cut = $derived(toast.keys ? toast.text.indexOf(toast.keys) : -1);
  const does = $derived(!!toast.tab || !!toast.updates || toast.saves !== undefined);
  const held = (on: boolean) => { if (does) send({ do: "toastHeld", on }); };
  const tab = () => send({ do: "library", title: "view", id: toast.tab });
</script>

{#snippet words()}<span class="words">{#if cut >= 0}{toast.text.slice(0, cut).trimEnd()}<kbd>{toast.keys}</kbd>{toast.text.slice(cut + toast.keys!.length).trimStart()}{:else}{toast.text}{/if}</span>{/snippet}

<output class={{ little, does }} aria-live="off" {@attach cover?.(toast.n)}>
  <div class="pill" role="presentation" onpointerenter={() => held(true)} onpointerleave={() => held(false)} bind:this={pill} style:--fill={tones?.fill} style:--sheenTop={tones?.top} style:--sheenBottom={tones?.bottom} style:--ink={little ? "#fff" : tones?.ink} in:pop|global out:shrink|global>
    {#if toast.show && toast.tab}{@render words()}<button class="keeps" onclick={tab}>{t("Show")}</button>
    {:else if toast.tab}<button class="whole" onclick={tab}>{@render words()}</button>
    {:else if toast.updates}<button class="whole" onclick={() => send({ do: "update", title: "banner" })}>{@render words()}</button>
    {:else}{@render words()}{#if toast.saves !== undefined}<button class="keeps" onclick={() => send({ do: "capture", title: "keep", n: toast.saves! })}>{t("Save")}</button>{/if}{/if}
  </div>
</output>

<style>
  /* [ToastPlacement] 8 under the page's top and 9 in from its side. */
  output { position: absolute; z-index: 6; right: calc(var(--contentInset) + 9px + var(--sideRight, 0px)); top: calc(var(--hangTop) - 4px); max-width: calc(100% - 38px); }
  /* One with nothing to press lets the pointer through to what it is over, a Peek's buttons too. */
  output:not(.does) { pointer-events: none; }
  output.little { right: 9px; top: 8px; }
  :global(.caption) output.little { right: calc(9px + 3 * var(--captionWidth)); }
  .pill { display: flex; align-items: center; box-sizing: border-box; height: 42px; padding: 0 12px; border-radius: 12px; font-size: 14px; font-weight: 600; white-space: nowrap; color: var(--ink); transform-origin: top;
    background: linear-gradient(var(--sheenTop), var(--sheenBottom)), linear-gradient(var(--fill), var(--fill)), rgb(255 255 255 / 0.3); box-shadow: inset 0 0 0 var(--hair, 1px) rgb(0 0 0 / 0.3); }
  @media (min-resolution: 2dppx) { .pill { --hair: 0.5px; } }
  /* [LittlePalette.toast] */
  .little .pill { background: linear-gradient(rgb(41 18 77), rgb(33 16 61)); box-shadow: inset 0 0 0 1px rgb(33 14 66); }
  .words { overflow: hidden; text-overflow: ellipsis; }
  .whole { overflow: hidden; height: 100%; margin: 0 -12px; padding: 0 12px; font: inherit; color: inherit; cursor: pointer; }
  .keeps { flex: none; height: 26px; margin: 0 -4px 0 10px; padding: 0 10px; border-radius: 13px; font-size: 13px; font-weight: 600; color: inherit; background: color-mix(in srgb, var(--ink) 10%, transparent); }
  .keeps:hover { background: color-mix(in srgb, var(--ink) 16%, transparent); }
  kbd { display: inline-grid; place-items: center; vertical-align: middle; box-sizing: border-box; height: 25px; margin: 0 8px; padding: 0 8px; border-radius: 6px; font: inherit; font-size: 13px; background: color-mix(in srgb, var(--ink) 10%, transparent); }
</style>
