<script lang="ts">
  // ShinyToast: the theme's colours over the page with a sheen on them, springing out of its top's middle.
  import { t } from "./l10n";
  import type { Command, Palette, ShellState, WheelTold } from "./host";
  import Icon from "./Icon.svelte";
  import { shareMenu, type MenuItem } from "./menus";
  import { moves, pop, pulse, shrink } from "./motion";
  let { toast, tones, little = false, menu = false, cover, send, open }: {
    toast: NonNullable<ShellState["toast"]>; tones?: Palette["toast"]; /** In a Little Window, whose colours are its own. */ little?: boolean;
    cover?: (...moves: unknown[]) => (node: HTMLElement) => (() => void); send: (c: Command) => void;
    /** A menu is open, maybe its own: it waits for it. */ menu?: boolean; open?: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  let pill = $state<HTMLElement>(), told: number | undefined;
  // Another one bumps the one that is up.
  $effect(() => { const n = toast.n; if (told !== undefined && told !== n && pill && moves()) pulse(pill); told = n; });
  const cut = $derived(toast.keys ? toast.text.indexOf(toast.keys) : -1);
  const shares = $derived(toast.share === "panel" || (toast.share && open) ? toast.share : undefined);
  const does = $derived(!!toast.tab || !!toast.updates || toast.saves !== undefined || !!shares);
  let on = $state(false), asked = $state(false), holds = false;
  // Its own menu closed: its time starts again [ShinyToast.clicked].
  let had = false;
  $effect(() => { if (had && !menu) asked = false; had = menu; });
  $effect(() => { const now = does && (on || (asked && menu)); if (now !== holds) send({ do: "toastHeld", on: (holds = now) }); });
  function share(e: MouseEvent) {
    if (shares === "panel") return send({ do: "share", title: "toast.panel" });
    const at = (e.currentTarget as HTMLElement).getBoundingClientRect();
    asked = true;
    open!(shareMenu(true), at.x, at.bottom + 4);
  }
  /** A light text says that the toast is dark. */
  const dark = $derived(little || Number(/\d+/.exec(tones?.ink ?? "0")?.[0]) > 127);

  // [ToastSwipe] Two fingers to its edge or up, or a drag that way, send it away: any toast, also one that lets the clicks through.
  const over = (e: MouseEvent) => { const r = pill?.getBoundingClientRect(); return !!r && e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top && e.clientY <= r.bottom; };
  const swipe = (title: "begin" | "move" | "end", x?: number, y?: number) => send({ do: "toastSwiped", title, ...(x === undefined ? {} : { x, y }) });
  let fingers: "down" | "swipe" | undefined, from: { x: number; y: number } | undefined;
  /** The engine's word on the fingers: a mouse's wheel has none, and sends nothing away. */
  export function wheeled(what: WheelTold) { if (fingers === "swipe") swipe("end"); fingers = what.touch && what.phase === "began" ? "down" : undefined; }
  function wheel(e: WheelEvent) {
    if (fingers === "down") { fingers = over(e) ? "swipe" : undefined; if (fingers) swipe("begin"); }
    if (fingers !== "swipe") return;
    e.preventDefault();
    e.stopPropagation();
    // What is under the fingers follows them: to the right is back, and up is on.
    swipe("move", -e.deltaX, e.deltaY);
  }
  // A window's own listener couldn't stop it.
  $effect(() => { addEventListener("wheel", wheel, { capture: true, passive: false }); return () => removeEventListener("wheel", wheel, { capture: true }); });
  const down = (e: PointerEvent) => { if (e.button === 0 && over(e)) { from = { x: e.clientX, y: e.clientY }; swipe("begin"); } };
  const move = (e: PointerEvent) => { if (!from) return; swipe("move", e.clientX - from.x, from.y - e.clientY); from = { x: e.clientX, y: e.clientY }; };
  const up = () => { if (from) { from = undefined; swipe("end"); } };
  const tab = () => send({ do: "library", title: "view", id: toast.tab });
</script>

<svelte:window onpointerdowncapture={down} onpointermove={move} onpointerup={up} onpointercancel={up} />
{#snippet words()}<span class="words">{#if cut >= 0}{toast.text.slice(0, cut).trimEnd()}<kbd>{toast.keys}</kbd>{toast.text.slice(cut + toast.keys!.length).trimStart()}{:else}{toast.text}{/if}</span>{/snippet}

<output class={{ little, does }} aria-live="off" {@attach cover?.(toast.n)}>
  <div class={["pill", { glyph: shares, dark }]} role="presentation" onpointerenter={() => (on = true)} onpointerleave={() => (on = false)} bind:this={pill} style:--fill={tones?.fill} style:--sheenTop={tones?.top} style:--sheenBottom={tones?.bottom} style:--ink={little ? "#fff" : tones?.ink} in:pop|global out:shrink|global>
    {#if toast.show && toast.tab}{@render words()}<button class="keeps" onclick={tab}>{t("Show")}</button>
    {:else if toast.tab}<button class="whole" onclick={tab}>{@render words()}</button>
    {:else if toast.updates}<button class="whole" onclick={() => send({ do: "update", title: "banner" })}>{@render words()}</button>
    {:else}{@render words()}{#if toast.saves !== undefined}<button class="keeps" onclick={() => send({ do: "capture", title: "keep", n: toast.saves! })}>{t("Save")}</button>{:else if shares}<button class="share" aria-label={t("Share")} aria-haspopup={shares === "menu" ? "menu" : undefined} onclick={share}><Icon name="share" size={14} line={1.4} /></button>{/if}{/if}
  </div>
</output>

<style>
  /* [ToastPlacement] 8 under the page's top and 9 in from its side. */
  output { position: absolute; z-index: 6; right: calc(var(--contentInset) + 9px + var(--sideRight, 0px)); top: calc(var(--hangTop) - 4px); max-width: calc(100% - 38px); }
  /* One with nothing to press lets the pointer through to what it is over, a Peek's buttons too. */
  output:not(.does) { pointer-events: none; }
  output.little { right: 9px; top: 8px; }
  :global(.caption) output.little { right: calc(9px + var(--captionWidths)); }
  .pill { display: flex; align-items: center; box-sizing: border-box; height: 42px; padding: 0 12px; border-radius: 12px; font-size: 14px; font-weight: 600; white-space: nowrap; color: var(--ink); transform-origin: top;
    background: linear-gradient(var(--sheenTop), var(--sheenBottom)), linear-gradient(var(--fill), var(--fill)), rgb(255 255 255 / 0.3); box-shadow: inset 0 0 0 var(--hair, 1px) rgb(0 0 0 / 0.3); }
  @media (min-resolution: 2dppx) { .pill { --hair: 0.5px; } }
  /* [LittlePalette.toast] */
  .little .pill { background: linear-gradient(rgb(41 18 77), rgb(33 16 61)); box-shadow: inset 0 0 0 1px rgb(33 14 66); }
  .words { overflow: hidden; text-overflow: ellipsis; }
  .whole { overflow: hidden; height: 100%; margin: 0 -12px; padding: 0 12px; font: inherit; color: inherit; cursor: pointer; }
  .keeps { flex: none; height: 26px; margin: 0 -4px 0 10px; padding: 0 10px; border-radius: 13px; font-size: 13px; font-weight: 600; color: inherit; background: color-mix(in srgb, var(--ink) 10%, transparent); }
  .keeps:hover { background: color-mix(in srgb, var(--ink) 16%, transparent); }
  /* [ShinyToast.glyphButton] Arc's Share on "Copied Current URL". */
  .glyph { height: 47px; padding: 0 13px; }
  .share { display: grid; place-items: center; flex: none; box-sizing: border-box; width: 29px; height: 27px; margin-left: 14.5px; border: 1px solid color-mix(in srgb, var(--ink) 30%, transparent); border-radius: 7px; background: color-mix(in srgb, rgb(from var(--solid, var(--fill)) r g b) 40%, #fff); }
  .dark .share { border-color: color-mix(in srgb, var(--ink) 20%, transparent); background: color-mix(in srgb, rgb(from var(--solid, var(--fill)) r g b) 85%, #fff); }
  .little .pill { --solid: rgb(37 17 69); }
  kbd { display: inline-grid; place-items: center; vertical-align: middle; box-sizing: border-box; height: 25px; margin: 0 8px; padding: 0 8px; border-radius: 6px; font: inherit; font-size: 13px; background: color-mix(in srgb, var(--ink) 10%, transparent); }
</style>
