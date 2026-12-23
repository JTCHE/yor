<!-- What an agent shows over the pages it works in (AgentPill.swift, AgentFace.swift's AgentCursor, AgentGlow.swift), and the
     amber lines above them (HeaderOverrideBanner.swift, LittleHandoffBannerView). Their measures. -->
<script lang="ts">
  import { cubicIn } from "svelte/easing";
  import type { Attachment } from "svelte/attachments";
  import AgentFace from "./AgentFace.svelte";
  import { around, bannerHeight, bannerOf, tier } from "./agentPages.svelte";
  import type { AgentCursor, AgentPill, AgentsState, Command, HandoffBanner, HeaderBanner } from "./host";
  import Icon from "./Icon.svelte";
  import { t } from "./l10n";
  import { moves } from "./motion";

  interface Spot { x: number; y: number; w: number; h: number }
  let { agents, headers = [], handoff, spot, whole, round = 6, cover, send }: {
    agents?: AgentsState; headers?: HeaderBanner[]; handoff?: HandoffBanner; /** Where a page is, in the window. */ spot: (id: string) => Spot | undefined;
    /** Where all of them are: the window's one pill is over the middle. */ whole?: Spot; round?: number;
    cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void;
  } = $props();
  const act = (title: string, page?: string, on?: boolean) => send({ do: "agents", title, ...(page ? { id: page } : {}), ...(on === undefined ? {} : { on }) });
  const pills = $derived((agents?.pills ?? []).flatMap((pill) => { const at = pill.page ? spot(pill.page) : whole; return at ? [{ pill, at }] : []; }));
  const cursors = $derived((agents?.cursors ?? []).flatMap((cursor) => { const at = spot(cursor.page); return at ? [{ cursor, at }] : []; }));
  const glow = $derived(agents?.glow && spot(agents.glow.page));
  const lines = $derived(headers.flatMap((line) => { const at = spot(line.page); return at ? [{ line, at }] : []; }));

  /** Up from below on a soft spring, and down again. */
  const rise = (_node: Element, { leaves = false } = {}) => ({
    duration: leaves ? 180 : 420, easing: leaves ? cubicIn : (x: number) => x,
    css: (x: number) => leaves ? `opacity: ${x}; translate: -50% ${moves() ? (1 - x) * 10 : 0}px`
      : `opacity: ${Math.min(1, x * 2.1)}; translate: -50% ${moves() ? 14 * Math.exp(-6.2 * x) * Math.cos(9 * x) : 0}px`,
  });
  /** Its words over the last: the old rise and fade, the new come up a moment later. */
  const words = (_node: Element, { out = false } = {}) => ({ duration: out ? 200 : 320, delay: out ? 0 : 70, css: (x: number) => `opacity: ${x}; translate: 0 ${moves() ? (out ? -8 : 8) * (1 - x) : 0}px` });
  const place = (c: AgentCursor, at: Spot) => `translate: ${at.x + c.x * c.zoom}px ${at.y + c.y * c.zoom}px; transition-duration: ${c.ms}ms`;
</script>

{#snippet inPill(pill: AgentPill)}
  <AgentFace side={22} fill="#1f1f20" outline="#fff" still={pill.face} />
  {#if !pill.face}
    <span class="words">{#key pill.text}<span in:words out:words={{ out: true }}>{pill.text}</span>{/key}</span>
    <button class="take" aria-label={pill.title} aria-keyshortcuts="Control+." onclick={() => act("takeOver", pill.page)}>{pill.title}<i>{#each pill.keys as key (key)}<kbd>{key}</kbd>{/each}</i></button>
    <button class="hide" aria-label={t("Hide")} onclick={() => act("hide", pill.page)}><Icon name="close" size={8} line={1.6} /></button>
  {/if}
{/snippet}

{#if glow && agents?.glow}
  <!-- Nothing of it, nor of a cursor, takes the pointer. -->
  <div class="glow" style:left="{glow.x}px" style:top="{glow.y}px" style:width="{glow.w}px" style:height="{glow.h}px" style:border-radius="{round}px"><i {@attach cover()}></i>
    {#key agents.glow.steps}<b style:background={around} style:border-radius="{round}px"></b>{/key}</div>
{/if}

{#each cursors as { cursor, at } (`${cursor.page} ${cursor.turn}`)}
  <div class="cursor" style={place(cursor, at)}><i {@attach cover()}></i>
    {#key cursor.presses}{#if cursor.presses}<span class="ripple"></span>{/if}{/key}
    {#key cursor.scrolls}<span class={{ nudge: cursor.scrolls }} style:--dx="{(cursor.look[0] ?? 0) * 4}px" style:--dy="{(cursor.look[1] ?? 0) * 4}px">
      {#key cursor.presses}<span class={{ squish: cursor.presses }}><AgentFace side={24} fill="#1c1c1f" outline="#fff" look={cursor.look} /></span>{/key}</span>{/key}
  </div>
{/each}

{#each pills as { pill, at } (pill.page ?? "")}
  <div class={["pill", { face: pill.face }]} role="group" aria-label={pill.text} style:left="{at.x + at.w / 2}px" style:top="{at.y + at.h - 28 - 46}px" style:max-width="{Math.max(200, at.w - 40)}px"
    in:rise out:rise={{ leaves: true }} onpointerenter={() => act("hover", pill.page, true)} onpointerleave={() => act("hover", pill.page, false)} {@attach cover(at.x, at.y, at.w, at.h, pill.face, pill.text)}>
    {#if pill.face}<button class="opens" aria-label={t("Show")} title={pill.text} onclick={() => act("open", pill.page)}>{@render inPill(pill)}</button>{:else}{@render inPill(pill)}{/if}
  </div>
{/each}

{#each lines as { line, at } (line.page)}
  {const size = $derived(tier(at.w))}
  {#if line.small}
    <button class={["strip", { paused: line.paused, conflict: line.conflict }]} style:left="{at.x}px" style:top="{at.y - bannerOf(line)}px" style:width="{at.w}px" title={line.tip} aria-label={line.tip} onclick={() => act("headersExpand", line.page)}></button>
  {:else}
    <div class={["line", { paused: line.paused, conflict: line.conflict }]} role="status" title={line.tip} style:left="{at.x}px" style:top="{at.y - bannerHeight}px" style:width="{at.w}px">
      <svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
        <path d={line.paused ? "M5.5 4v8M10.500 4v8" : line.conflict ? "M8 2 14.500 13.500H1.500ZM8 6.500V9.500M8 11.600V11.700" : "M5 2.500 2 5.500 5 8.500M2 5.500H14M11 7.500 14 10.500 11 13.500M14 10.500H2"} /></svg>
      <span>{line.texts[size]}</span>
      <button class="abort" title={t("Clear header overrides for this session immediately")} onclick={() => act("headersAbort", line.page)}>{t("Abort")}</button>
      {#if size < 2}<hr />{/if}
      <button title={line.paused ? t("Resume header overrides") : t("Pause header overrides (keep rules)")} onclick={() => act("headersPause", line.page)}>{size === 2 ? (line.paused ? "▶" : "❙❙") : line.paused ? t("Resume") : t("Pause")}</button>
      <button class={{ bare: size }} title={t("Collapse banner to slim strip")} aria-label={t("Dismiss")} onclick={() => act("headersDismiss", line.page)}>{#if size}<Icon name="close" size={9} line={1.6} />{:else}{t("Dismiss")}{/if}</button>
    </div>
  {/if}
{/each}

{#if handoff && whole}
  <div class="line" role="status" title={handoff.tip} style:left="{whole.x}px" style:top="{whole.y - bannerHeight}px" style:width="{whole.w}px">
    <span class="handoff"><strong>{handoff.origin}</strong>{handoff.warning}<em>{handoff.reason ?? ""}</em></span>
    {#if handoff.button}<button class={{ prominent: handoff.prominent }} title={handoff.buttonTip} onclick={() => act("return")}>{handoff.button}</button>{/if}
  </div>
{/if}

<style>
  i:empty { position: absolute; left: 0; top: 0; }
  .glow, .cursor { position: absolute; z-index: 1; pointer-events: none; }
  .glow { overflow: hidden; animation: come 0.48s ease-out; }
  /* 16 px from each edge, falling softly (PageGlow.falloff). */
  .glow b { position: absolute; inset: 0; opacity: 0.45; animation: step 0.88s ease-out; --fall: rgb(0 0 0 / 0.8), rgb(0 0 0 / 0.5) 4px, rgb(0 0 0 / 0.18) 9.6px, transparent 16px;
    mask: linear-gradient(to right, var(--fall)), linear-gradient(to left, var(--fall)), linear-gradient(to bottom, var(--fall)), linear-gradient(to top, var(--fall)); }
  @keyframes come { from { opacity: 0; } }
  @keyframes step { 23% { opacity: 0.67; } }
  .cursor { left: 0; top: 0; transition: translate linear; animation: come 0.15s; filter: drop-shadow(0 2px 4px rgb(0 0 0 / 0.3)); }
  .cursor > span { display: block; }
  .ripple { position: absolute; left: -20px; top: -20px; width: 40px; height: 40px; box-sizing: border-box; border: 2px solid rgb(0 0 0 / 0.4); border-radius: 50%; background: rgb(0 0 0 / 0.06); opacity: 0; animation: ripple 0.45s ease-out; }
  @keyframes ripple { from { scale: 0.3; opacity: 1; } to { scale: 1.6; opacity: 0; } }
  .nudge { animation: nudge 0.45s ease-in-out; }
  @keyframes nudge { 35% { translate: var(--dx) var(--dy); } }
  .squish { display: block; transform-origin: 0 0; animation: squish 0.3s; }
  @keyframes squish { 30% { scale: 1.14 0.8; } 65% { scale: 0.94 1.06; } }
  .pill { position: absolute; z-index: 1; translate: -50% 0; display: flex; align-items: center; box-sizing: border-box; height: 46px; padding: 5px 5px 5px 13px; border-radius: 18px; color: rgb(242 242 242); background: #1f1f20;
    box-shadow: inset 0 0 0 1px rgb(255 255 255 / 0.07), 0 8px 28px rgb(0 0 0 / 0.28); font-size: 14.5px; line-height: 18px; white-space: nowrap; }
  .pill.face { width: 48px; padding: 0; }
  .opens { display: grid; place-items: center; width: 48px; height: 46px; border-radius: 18px; }
  .words { display: grid; flex: 1; min-width: 60px; margin: 0 14px 0 11px; overflow: hidden; }
  .words span { grid-area: 1 / 1; overflow: hidden; text-overflow: ellipsis; }
  .take { flex: none; display: flex; align-items: center; height: 36px; padding: 0 5px 0 12px; border-radius: 13px; color: #fff; background: rgb(255 255 255 / 0.1); transition: background 0.12s; }
  .take:hover { background: rgb(255 255 255 / 0.17); }
  .take:active { scale: 0.94; }
  .take i { display: flex; gap: 4px; margin-left: 9px; }
  .take kbd { display: grid; place-items: center; min-width: 26px; height: 26px; padding: 0 6px; box-sizing: border-box; border-radius: 7px; font: 500 13px var(--font); color: rgb(255 255 255 / 0.9); background: rgb(255 255 255 / 0.12); }
  .hide { position: absolute; left: -5px; top: -5px; display: grid; place-items: center; width: 18px; height: 18px; border-radius: 50%; color: rgb(255 255 255 / 0.85); background: #3d3d40; box-shadow: inset 0 0 0 1px rgb(255 255 255 / 0.12), 0 1px 3px rgb(0 0 0 / 0.25); opacity: 0; transition: opacity 0.12s; }
  .hide:hover { background: #525254; }
  .pill:hover .hide, .hide:focus-visible { opacity: 1; }
  .line { position: absolute; z-index: 1; display: flex; align-items: center; gap: 6px; box-sizing: border-box; height: 34px; padding: 0 10px 0 12px; font-size: 11.5px; font-weight: 500; white-space: nowrap;
    color: var(--ink); background: var(--ground); box-shadow: inset 0 -1px var(--edge); --ink: light-dark(rgb(105 66 8), rgb(252 224 173)); --ground: light-dark(rgb(252 242 219), rgb(56 41 20)); --edge: light-dark(rgb(230 194 122), rgb(115 79 31)); }
  .line.paused { --ink: light-dark(rgb(82 84 92), rgb(199 201 209)); --ground: light-dark(rgb(237 237 240), rgb(43 43 47)); --edge: light-dark(rgb(199 199 204), rgb(82 82 89)); }
  .line.conflict { --ink: light-dark(rgb(125 31 18), rgb(255 212 199)); --ground: light-dark(rgb(252 232 227), rgb(71 31 23)); --edge: light-dark(rgb(230 153 138), rgb(143 59 43)); }
  .line svg { flex: none; margin-right: 2px; }
  .line span { flex: 1; min-width: 0; margin-right: 4px; overflow: hidden; text-overflow: ellipsis; }
  .line hr { width: 1px; height: 16px; margin: 0 1px; border: 0; background: var(--edge); }
  .line button { flex: none; height: 19px; padding: 0 8px; border-radius: 5px; font-size: 11px; font-weight: 600; background: light-dark(#fff, rgb(255 255 255 / 0.16)); box-shadow: 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.1)), 0 1px 1px rgb(0 0 0 / 0.08); }
  .line button.abort { color: light-dark(rgb(194 36 26), rgb(255 122 112)); }
  .line button.bare { display: grid; place-items: center; width: 22px; padding: 0; background: none; box-shadow: none; }
  .line button.prominent { color: #fff; background: light-dark(#007aff, #0a84ff); }
  .handoff strong { font-weight: 700; color: light-dark(rgb(56 33 3), #fff); }
  .handoff { font-size: 11px; }
  .handoff em { font-style: normal; font-weight: 400; opacity: 0.8; }
  .strip { position: absolute; z-index: 1; height: 6px; background: light-dark(rgb(235 163 41), rgb(214 148 43)); }
  .strip.paused { background: light-dark(rgb(168 171 179), rgb(107 110 117)); }
  .strip.conflict { background: light-dark(rgb(224 82 61), rgb(209 77 56)); }
  .strip:hover { filter: brightness(1.12); }
  @media (prefers-reduced-motion: reduce) { .glow b, .squish, .nudge, .ripple { animation: none; } .glow b { opacity: 0.52; } }
</style>
