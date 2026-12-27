<!-- Over the pages: the link under the pointer (StatusBubbleView), find in page (FindBarView) and Back's or Forward's menu
     (BackForwardMenuView). Sizes and times are CraCore's (page.json, written by DesktopPageLook.json). -->
<script lang="ts">
  import { t } from "./l10n";
  import { onDestroy, untrack } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import Dialog from "./Dialog.svelte";
  import Favicon from "./Favicon.svelte";
  import type { Command, PageExtras } from "./host";
  import { cutMiddle } from "./middle";
  import { go as leave, grow } from "./motion";
  import look from "./page.json";
  import Reader from "./Reader.svelte";
  import { over } from "./pages.svelte";

  let { extras, spot, cover, send }: {
    extras?: PageExtras; /** Where a page is, in the window. */ spot: (id: string) => { x: number; y: number; w: number; h: number; /** Under a bar, whose corners the top ones are. */ barred?: boolean } | undefined;
    cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void;
  } = $props();
  const act = (title: string, more: { n?: number; on?: boolean; text?: string } = {}) => send({ do: "page", title, ...more });

  // [LinkPreviewFade]: up once the pointer rests on a link, kept across short gaps, faded in and out.
  let shown = $state.raw<PageExtras["link"]>();
  let clear = $state(false), wide = $state(false);
  let waiting: ReturnType<typeof setTimeout> | undefined, growing: ReturnType<typeof setTimeout> | undefined;
  const link = $derived(JSON.stringify(extras?.link));
  $effect(() => {
    const now = link ? (JSON.parse(link) as NonNullable<PageExtras["link"]>) : undefined;
    untrack(() => {
      clearTimeout(waiting);
      if (!now) {
        clearTimeout(growing);
        if (shown) waiting = setTimeout(() => { clear = false; waiting = setTimeout(() => { shown = undefined; wide = false; }, look.link.fadeOut); }, clear ? look.link.hide : 0);
        return;
      }
      if (now.address !== shown?.address) {
        wide = false;
        clearTimeout(growing);
        growing = setTimeout(() => { if (cut?.join("") !== whole?.join("")) wide = true; }, look.link.expand);
      }
      if (clear) shown = now; else waiting = setTimeout(() => { shown = now; clear = true; }, look.link.show);
    });
  });
  onDestroy(() => { clearTimeout(waiting); clearTimeout(growing); });
  const under = $derived(shown && spot(shown.page));
  const most = $derived(under ? Math.min(wide ? Infinity : look.link.max, under.w - 2 * look.link.inset) : 0);
  let pen: CanvasRenderingContext2D | null | undefined;
  const width = (text: string) => {
    pen ??= document.createElement("canvas").getContext("2d");
    if (!pen) return 0;
    pen.font = `500 12px ${getComputedStyle(document.body).fontFamily}`;
    return pen.measureText(text).width;
  };
  /** Its ends are what tells one address from another [LinkPreview, .byTruncatingMiddle]. */
  const whole = $derived(shown && [shown.lead, shown.emphasis, shown.trail]), cut = $derived(whole && cutMiddle(whole, most - 2 * look.link.padding - 3, width));

  const asks = $derived((extras?.asks ?? []).flatMap((ask) => { const there = spot(ask.page); return there ? [{ ask, there }] : []; }));

  const crashes = $derived((extras?.crashes ?? []).flatMap((crash) => { const there = spot(crash.page); return there ? [{ crash, there }] : []; })), c = look.crash;

  const find = $derived(extras?.find), at = $derived(find && spot(find.page));
  let field = $state<HTMLInputElement>();
  const focus = $derived(find?.focus);
  $effect(() => { if (focus && field) { field.focus(); field.select(); } });
  // The shell's words, but not over what is typed since.
  let typed = $state("");
  const query = $derived(find?.query);
  /** What was typed and sent, until the shell says it back: an answer late for a fast hand would take the last letters away. */
  let told: string[] = [];
  $effect(() => {
    if (query === undefined) told = [];
    else if (told.includes(query)) told = told.slice(told.indexOf(query) + 1);
    else { told = []; typed = query; }
  });
  function key(e: KeyboardEvent) {
    const step = e.key === "Enter" ? (e.shiftKey ? "findPrevious" : "findNext") : e.key === "ArrowUp" || e.key === "ArrowDown" ? (find?.matches ? (e.key === "ArrowUp" ? "findPrevious" : "findNext") : "") : e.key === "Escape" ? "findClose" : undefined;
    if (step === undefined || e.isComposing) return;
    e.preventDefault();
    e.stopPropagation();
    if (step) act(step);
  }

  const history = $derived(extras?.history), h = look.history;
  let picked = $state(-1), list = $state<HTMLElement>();
  $effect(() => { if (history?.n) { picked = -1; list?.focus(); } });
  const hangs = $derived.by(() => {
    const b = over.anchor;
    if (!history || !b) return undefined;
    const middle = b.x + b.width / 2, x = Math.min(Math.max(middle - h.width / 2, 4), innerWidth - h.width - 4);
    return { x, y: b.bottom + h.gap, tail: Math.min(Math.max(middle - x, h.tailMargin), h.width - h.tailMargin) };
  });
  const go = (n: number, ctrl: boolean) => act("goTo", { n, on: ctrl });
  function step(e: KeyboardEvent) {
    const rows = history?.rows ?? [], by = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (by) picked = picked < 0 ? (by > 0 ? 0 : rows.length - 1) : (picked + by + rows.length) % rows.length;
    else if (e.key === "Enter" && rows[picked]) go(rows[picked]!.n, e.ctrlKey);
    else if (e.key === "Escape") act("historyClosed");
    else return;
    e.preventDefault();
    e.stopPropagation();
  }
</script>

{#each crashes as { crash, there } (crash.page)}
  <!-- CrashedPageView: without room for both, the line stays and the face goes. -->
  <div class="crash" role="group" aria-label={crash.before + crash.link + crash.after} style:left="{there.x}px" style:top="{there.y}px" style:width="{there.w}px" style:height="{there.h}px" style:font-size="{c.font}px" style:color={c.ink} style:background={c.ground}
    style:border-radius={there.barred ? "0 0 var(--contentCornerRadius) var(--contentCornerRadius)" : "var(--contentCornerRadius)"}
    {@attach cover(there.x, there.y, there.w, there.h)}>
    <div style:height={there.h >= c.block + 2 * (c.code[1]! + 16) ? `${c.block}px` : "auto"}>
      {#if there.h >= c.block + 2 * (c.code[1]! + 16)}<svg width={c.face[0]} height={c.face[1]} style:margin-bottom="{c.gap}px" fill="none" stroke="currentColor" stroke-width="12" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M10 8.750l26 26M36 8.750l-26 26M60.500 8.750l26 26M86.500 8.750l-26 26" /><path d="M14.700 91.300C35 78.200 64 78.200 84.300 91.300" stroke-width="13" /></svg>{/if}
      <span>{crash.before}<button onclick={() => send({ do: "page", title: "crashReload", id: crash.page })}>{crash.link}</button>{crash.after}</span></div>
    <small style:right="{c.code[0]}px" style:bottom="{c.code[1]}px">{crash.code}</small></div>
{/each}

{#if shown && under}
  <!-- In front of the page, and nothing of it takes the pointer. -->
  <div class={["link", { clear }]} role="status" style:left="{under.x + look.link.inset}px" style:top="{under.y + under.h - look.link.inset - look.link.height}px" style:height="{look.link.height}px"
    style:max-width="{most}px" style:padding-inline="{look.link.padding}px" style:background={shown.fill}
    style:transition-duration="{clear ? look.link.fadeIn : look.link.fadeOut}ms"><i {@attach cover()}></i><span>{cut?.[0]}<b>{cut?.[1]}</b>{cut?.[2]}</span></div>
{/if}

{#each asks as { ask, there } (ask.n)}
  <Dialog dialog={ask.dialog} at={there} cover={cover(there.x, there.y, there.w, there.h)} send={(c) => { if (c.do === "dialog") send({ do: "page", title: "answer", id: ask.page, n: c.n, text: c.title ?? "" }); }} />
{/each}

{#each extras?.readers ?? [] as reader (reader.page)}
  {const there = $derived(spot(reader.page))}
  {#if there}<Reader {reader} at={there} {cover} {send} />{/if}
{/each}

{#if find && at}
  <div class="find" role="search" style:left="{at.x + at.w - look.find.width - look.find.inset}px" style:top="{at.y + look.find.inset}px" style:width="{look.find.width}px" style:height="{look.find.height}px"
    style:padding-right="{look.find.trailing}px" {@attach cover(at.x, at.y, at.w)}>
    <svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" aria-hidden="true"><path d="M11.400 7.200a4.200 4.200 0 1 1-8.400 0 4.200 4.200 0 0 1 8.400 0ZM10.300 10.300l3 3" /></svg>
    <input bind:this={field} bind:value={typed} oninput={() => { told.push(typed); act("find", { text: typed }); }} onkeydown={key} placeholder={t("Find in page...")} aria-label={t("Find in page")} spellcheck="false" autocomplete="off" />
    {#if find.matches}<span class="count">{find.matches}</span>
      {#each [[t("Previous"), look.find.up, "findPrevious"], [t("Next"), look.find.down, "findNext"]] as [name, path, verb]}
        <button aria-label={name} onclick={() => act(verb!)}><svg width={look.find.arrowBox[0]} height={look.find.arrowBox[1]} fill="none" stroke="currentColor" stroke-width={look.find.arrowLine} stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d={path} /></svg></button>
      {/each}
    {:else if find.none}<span class="none" style:color={look.find.red}>{t("NOT FOUND")}</span>{/if}
    <button class="close" aria-label={t("Close")} onclick={() => act("findClose")}><svg width="10" height="10" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" aria-hidden="true"><path d="M1.500 1.500l7 7M8.500 1.500l-7 7" /></svg></button>
  </div>
{/if}

{#if history && hangs}
  <div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) act("historyClosed"); }}>
    <div class="history" role="menu" tabindex="-1" bind:this={list} onkeydown={step} style:left="{hangs.x}px" style:top="{hangs.y}px" style:width="{h.width}px" style:padding-block="{h.padding}px" style:border-radius="{h.corner}px"
      style:--fill={history.fill} style:--over={history.hover} style:--ink={history.ink} style:transform-origin="{hangs.tail}px {-h.tail}px" onpointerleave={() => (picked = -1)} in:grow|global out:leave|global>
      <svg class="tail" width={2 * h.tailHalf} height={h.tail} style:left="{hangs.tail - h.tailHalf}px" style:top="{1 - h.tail}px" aria-hidden="true"><path d="M0 {h.tail}L{h.tailHalf} 0L{2 * h.tailHalf} {h.tail}Z" fill="var(--fill)" /></svg>
      {#each history.rows as row, i (row.n)}
        <button role="menuitem" class={{ picked: i === picked }} style:height="{h.row}px" style:margin-inline="{h.rowInset}px" style:width="{h.width - 2 * h.rowInset}px" style:border-radius="{h.rowCorner}px"
          style:padding-left="{h.iconX - h.rowInset}px" style:gap="{h.titleX - h.iconX - h.icon}px" onpointermove={() => (picked = i)} onclick={(e) => go(row.n, e.ctrlKey)}><Favicon url={row.url} /><span>{row.title}</span></button>
      {/each}
    </div>
  </div>
{/if}

<style>
  .crash { position: absolute; z-index: 1; display: grid; place-items: center; }
  .crash > div { display: flex; flex-direction: column; align-items: center; white-space: pre; line-height: 16px; }
  .crash svg { flex: none; }
  .crash button { display: inline; padding: 0; font: inherit; color: inherit; text-decoration: underline; cursor: pointer; }
  .crash small { position: absolute; font-size: inherit; line-height: 16px; }
  .link { position: absolute; z-index: 3; box-sizing: border-box; display: flex; align-items: center; border: 1px solid rgb(255 255 255 / 0.2); border-radius: 12px; color: rgb(175 175 175); font-size: 12px; font-weight: 500;
          opacity: 0; transition: opacity linear; pointer-events: none; }
  .link.clear { opacity: 1; }
  .link i { position: absolute; width: 0; height: 0; }
  .link span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  b { font-weight: inherit; color: #fff; }
  .find { position: absolute; z-index: 4; box-sizing: border-box; display: flex; align-items: center; padding-left: 10px; border-radius: 10px; color: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55));
          background: light-dark(rgb(246 246 246), rgb(40 40 42)); box-shadow: 0 4px 16px rgb(0 0 0 / 0.22); }
  .find input { flex: 1; min-width: 0; margin-inline: 8px; border: 0; outline: 0; padding: 0; background: none; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); font: 13px var(--font); }
  .count { margin-right: 8px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); font-size: 12px; font-weight: 600; font-variant-numeric: tabular-nums; }
  .none { margin-right: 8px; font-size: 10px; font-weight: 500; letter-spacing: 0.6px; white-space: nowrap; }
  .find button { display: grid; flex: none; place-items: center; width: 26px; height: 26px; border-radius: 6px; }
  .find button:hover { background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); }
  .count ~ .close { margin-left: 6px; }
  .veil { position: absolute; inset: 0; z-index: 5; }
  .history { --blank: 0.35; position: absolute; box-sizing: border-box; outline: 0; color: var(--ink); background: var(--fill); filter: drop-shadow(0 1.5px 3px rgb(0 0 0 / 0.2)); }
  .tail { position: absolute; }
  .history button { display: flex; align-items: center; padding-right: 12px; font-size: 13px; font-weight: 500; text-align: left; }
  .history button.picked { background: var(--over); }
  .history span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
</style>
