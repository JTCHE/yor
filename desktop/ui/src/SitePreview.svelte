<!-- [FavoritePreviewCard] what a favorite or a pinned tab's site has for you, beside it: unread mail, the day, recent pages or a
     pull request. And [MeetingReminder] the meeting to join, beside its Calendar favorite. -->
<script lang="ts">
  import { untrack } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import Favicon from "./Favicon.svelte";
  import { cardTop, measures, under } from "./hangs";
  import type { Command, ShellState } from "./host";
  import Icon from "./Icon.svelte";
  import { t } from "./l10n";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { preview, meeting, off, moved, x, right, height, cover, send, open }: {
    preview: ShellState["sitePreview"]; meeting: ShellState["meeting"]; /** Something else is open, or a row is dragged. */ off: boolean; /** Goes up with whatever may move a tile. */ moved: unknown;
    /** The sidebar's edge over the page. */ x: number; /** It is on the right: the cards end there. */ right?: boolean; height: number; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  const { site: m, siteMs: ms, siteTones: tones, folder } = measures;
  const look = Object.entries(tones).map(([name, tone]) => `--${name}: ${tone}`).join("; ");
  const wide = `${m.width}px`;

  let hovered: Element | undefined, showing: ReturnType<typeof setTimeout> | undefined, closing: ReturnType<typeof setTimeout> | undefined;
  /** The tile or row the pointer rests on, and where its card goes. */
  let on = $state.raw<{ id: string; box: DOMRect }>(), asked: string | undefined;
  /** Gone with no motion: a press, a drag, another row. */
  let still = false, menu = false;
  const card = $derived(on && preview?.id === on.id ? preview : undefined);
  const pull = $derived(card?.pull);
  const close = (quietly = false) => {
    clearTimeout(showing); clearTimeout(closing);
    [still, menu] = [quietly, false];
    if (asked) send({ do: "sitePreview", title: "close" });
    asked = on = undefined;
  };
  const leave = () => { clearTimeout(closing); if (asked && !menu) closing = setTimeout(close, ms.grace); };
  function over(node?: Element) {
    const id = node && !off && under(node, (tip) => !!tip.site)?.tip.site;
    if (id && id === asked) return clearTimeout(closing);
    if (!id) { clearTimeout(showing); return leave(); }
    if (asked) close(true);
    still = false;
    asked = id;
    // Read at once, shown when it has rested.
    send({ do: "sitePreview", title: "hover", id });
    showing = setTimeout(() => { if (node.isConnected && !off) on = { id, box: node.getBoundingClientRect() }; }, ms.show);
  }
  function move(event: PointerEvent) {
    if (event.pointerType === "touch" || (event.target as Element).closest?.(".sitePreview, .menu, .veil")) return;
    menu = false;
    const node = event.buttons ? undefined : under(event.target, (tip) => !!tip.site)?.node;
    if (node === hovered) return;
    hovered = node;
    over(node);
  }
  $effect(() => { if (off) untrack(() => { if (!menu) close(true); }); });
  $effect(() => () => { clearTimeout(showing); clearTimeout(closing); });

  const go = (url?: string, title: "open" | "join" = "open") => { if (url && asked) { const id = asked; asked = on = undefined; still = true; send({ do: "sitePreview", title, id, url }); } };
  function gear(event: MouseEvent) {
    const box = (event.currentTarget as Element).getBoundingClientRect(), id = card!.id, of = (title: "refresh" | "off"): Command => ({ do: "sitePreview", title, id });
    clearTimeout(closing);
    menu = true;
    // The next move beside the card is news.
    hovered = document.body;
    open([{ title: card!.gear!.fetched, off: true }, { title: t("Refresh"), run: of("refresh") }, "line", { title: card!.gear!.off, run: of("off") }], box.x + box.width / 2, box.bottom);
  }

  let tall = $state(0);
  const spot = (box: DOMRect) => right ? `right: calc(100% - ${box.left + 4}px); top: ${box.bottom - 3.5}px` : `left: ${box.right - 4}px; top: ${box.bottom - 3.5}px`;
  // A pinned tab's is level with its row, 18 inside the window.
  const place = $derived(!card || !on ? "" : !card.beside ? spot(on.box)
    : `${right ? `right: calc(100% - ${x - folder.gap}px)` : `left: ${x + folder.gap}px`}; top: ${cardTop(on.box.top + tall / 2, tall, height)}px`);

  /** The meeting's tile, where it is on screen. */
  let tile = $state.raw<DOMRect>();
  $effect(() => {
    void moved; void x; void height;
    const box = meeting && [...document.querySelectorAll(`[data-tile="${meeting.id}"]`)].find((node) => !node.closest("[inert]"))?.getBoundingClientRect();
    if (box?.x !== untrack(() => tile?.x) || box?.y !== untrack(() => tile?.y) || box?.width !== untrack(() => tile?.width)) tile = box;
  });
  const reminder = $derived(meeting && tile && card?.id !== meeting.id ? meeting : undefined);

  const ease = (n: number) => 1 - (1 - n) ** 2;
  const grow = (_: Element) => ({ duration: moves() ? ms.open : 0, easing: ease, css: (n: number) => `opacity: ${n}; scale: ${m.openScale + (1 - m.openScale) * n}` });
  const shrink = (_: Element) => () => ({ duration: moves() && !still ? ms.close : 0, easing: ease, css: (n: number) => `opacity: ${n}; scale: ${m.closeScale + (1 - m.closeScale) * n}` });
  const down = (node: HTMLElement) => { node.scrollTop = untrack(() => card?.scroll) ?? 0; };
</script>

<svelte:window onpointermove={move} onpointerdowncapture={(e) => { if (!(e.target as Element).closest?.(".sitePreview, .menu, .veil")) close(true); }} ondragstartcapture={() => close(true)} onblur={() => { if (!menu) close(); }} />
<svelte:document onpointerleave={() => { hovered = undefined; over(); }} />

{#snippet round(name: "plus" | "gear", label: string, run: (e: MouseEvent) => void)}
  <button class={["round", name]} style:width="{m.button}px" style:height="{m.button}px" aria-label={label} title={name === "plus" ? label : undefined} onclick={run}>
    {#if name === "plus"}<Icon name="plus" size={16} line={2} />{:else}<svg width="16" height="16" viewBox="0 0 16 16" fill="currentColor" fill-rule="evenodd" aria-hidden="true"><path d="M6.900 1.200h2.200l.45 1.750 1.150.480 1.560-.92 1.550 1.550-.92 1.560.48 1.150 1.750.45v2.200l-1.750.45-.48 1.150.92 1.560-1.550 1.550-1.560-.92-1.150.48-.45 1.750H6.900l-.45-1.750-1.150-.48-1.560.92-1.550-1.550.92-1.560-.48-1.150-1.750-.45v-2.200l1.750-.45.48-1.150-.92-1.560 1.550-1.550 1.560.92 1.150-.48ZM8 5.700a2.600 2.600 0 1 0 0 5.200 2.600 2.600 0 0 0 0-5.200Z" /></svg>{/if}
  </button>
{/snippet}
{#snippet state(icon: "check" | "cross" | "dot" | "comments" | "tasks", text: string, colour?: string)}
  <span class="state"><svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" style:color={colour} aria-hidden="true">
    {#if icon === "check"}<path d="m2 6.500 2.800 2.800L10 3" />{:else if icon === "cross"}<path d="m2.500 2.500 7 7M9.500 2.500l-7 7" />{:else if icon === "dot"}<circle cx="6" cy="6" r="3" fill="currentColor" stroke="none" />
    {:else if icon === "comments"}<path d="M2.500 1.500h7a1.500 1.500 0 0 1 1.500 1.500v4a1.500 1.500 0 0 1-1.500 1.500H6L3.500 10.700V8.500h-1A1.500 1.500 0 0 1 1 7V3a1.500 1.500 0 0 1 1.500-1.500Z" />{:else}<path d="m1 3 1 1 1.700-2M1 8.500l1 1 1.700-2M6 3.200h5M6 8.700h5" />{/if}</svg>{text}</span>
{/snippet}

{#if card}{#key card.id}
  <div class={["sitePreview", card.kind, { right, beside: card.beside }]} role="dialog" tabindex="-1" aria-label={card.text ?? t("Previews")} in:grow|global out:shrink|global onpointerenter={() => clearTimeout(closing)} onpointerleave={() => { hovered = undefined; leave(); }}
    bind:offsetHeight={tall} {@attach cover(place, tall)} style="{look}; {place}" style:width={card.kind === "empty" ? "240px" : wide} style:height={card.height ? `${card.height}px` : undefined} style:border-radius="{m.corner}px" style:--inset="{m.inset}px" style:--in="{m.hoverInset}px">
    {#if card.kind === "empty"}<p>{card.text}{#if card.leaf}<span>🍃</span>{/if}</p>
    {:else if card.kind === "signIn"}<p>{card.text}</p><button class="primary" onclick={() => go(card.url)}>{t("Sign In")}</button>
    {:else if card.kind === "day"}
      <div class="scroll" {@attach down}><div class="timeline" style:height="{24 * m.hour}px">
        {#each card.hours! as hour, i (i)}<span class="hour" style:top="{i * m.hour}px">{hour}</span>{/each}
        <i class="now" style:top="{card.now! - 3}px" style:left="{m.left - 3}px" style:right="{m.right}px"></i>
        <div class="events" style:left="{m.left}px" style:right="{m.right}px">
          {#each card.events! as e, i (i)}
            <div class={["event", { past: e.past, compact: e.compact }]} style:top="{e.top + 1}px" style:height="{Math.max(0, e.height - 2)}px" style:left="{(e.column / e.columns) * 100}%" style:width="calc({100 / e.columns}% - 2px)">
              <button class="whole" onclick={() => go(e.url)}><b>{e.title}</b><small>{e.time}</small></button>{#if e.join}<button class="join" onclick={() => go(e.join, "join")}>{t("Join")}</button>{/if}</div>
          {/each}
        </div>
      </div></div>
    {:else if pull}
      <button class="request" onclick={() => go(pull.url)}>
        <svg class={{ draft: pull.draft }} width="14" height="14" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">{#if pull.draft}<path d="M3.250 1a2.250 2.250 0 0 1 .75 4.372v5.256a2.251 2.251 0 1 1-1.500 0V5.372A2.250 2.250 0 0 1 3.250 1Zm9.500 14a2.250 2.250 0 1 1 0-4.500 2.250 2.250 0 0 1 0 4.500ZM2.500 3.250a.75.75 0 1 0 1.500 0 .75.75 0 0 0-1.500 0ZM3.250 12a.75.75 0 1 0 0 1.500.75.75 0 0 0 0-1.500Zm9.500 0a.75.75 0 1 0 0 1.500.75.75 0 0 0 0-1.500ZM14 7.500a1.250 1.250 0 1 1-2.500 0 1.250 1.250 0 0 1 2.500 0Zm0-4.250a1.250 1.250 0 1 1-2.500 0 1.250 1.250 0 0 1 2.500 0Z" />{:else}<path d="M1.500 3.250a2.250 2.250 0 1 1 3 2.122v5.256a2.251 2.251 0 1 1-1.500 0V5.372A2.250 2.250 0 0 1 1.500 3.250Zm5.677-.177L9.573.677A.25.25 0 0 1 10 .854V2.500h1A2.500 2.500 0 0 1 13.500 5v5.628a2.251 2.251 0 1 1-1.500 0V5a1 1 0 0 0-1-1h-1v1.646a.25.25 0 0 1-.427.177L7.177 3.427a.25.25 0 0 1 0-.354ZM3.750 2.500a.75.75 0 1 0 0 1.500.75.75 0 0 0 0-1.500Zm0 9.500a.75.75 0 1 0 0 1.500.75.75 0 0 0 0-1.500Zm8.250.75a.75.75 0 1 0 1.500 0 .75.75 0 0 0-1.500 0Z" />{/if}</svg>
        <span class="about"><b>{card.text}</b><span class="line">{pull.line}</span>
          {#if pull.states}<span class="flow">
            {#if pull.draft}{@render state("dot", t("Draft"))}{/if}
            {#if pull.waits}<span class="checks">{#if pull.checks}{@render state(({ passed: "check", failed: "cross", pending: "dot" } as const)[pull.checks], pull.done!, { passed: "rgb(63 185 80)", failed: "rgb(248 81 73)", pending: "rgb(210 153 34)" }[pull.checks])}{/if}</span>{/if}
            {#if pull.comments}{@render state("comments", `${pull.comments}`)}{/if}
            {#if pull.tasks}{@render state("tasks", pull.tasks)}{/if}
          </span>{/if}
          {#each pull.failing as name, i (i)}<span class="failing"><svg width="9" height="9" viewBox="0 0 9 9" stroke="rgb(248 81 73)" stroke-width="1.4" stroke-linecap="round" aria-hidden="true"><path d="m1.500 1.500 6 6M7.500 1.500l-6 6" /></svg><span>{name}</span></span>{/each}
          {#if pull.more}<span class="line">{pull.more}</span>{/if}
          {#if pull.labels.length}<span class="flow labels">{#each pull.labels as l, i (i)}<em style:--c={l.color ?? "var(--secondary)"} style:color={l.ink ?? "var(--secondary)"}>{l.name}</em>{/each}{#if pull.extra}<span class="extra">+{pull.extra}</span>{/if}</span>{/if}
        </span>
      </button>
    {:else}
      <div class="scroll" style:padding-bottom={card.kind === "pages" ? `${m.button + m.buttonInset}px` : undefined}>
        {#each card.rows! as row, i (i)}
          {#if card.kind === "mails"}<button class="mail" style:height="{m.mail}px" onclick={() => go(row.url)}><span class="top"><b>{row.title}</b><span>{row.age}</span></span><span class="subject">{row.subject}</span><small>{row.text}</small></button>
          {:else}<button class="page" style:height="{m.page}px" title={row.url} onclick={() => go(row.url)}><i><Favicon url={row.url} /></i><span class="subject">{row.title}</span><small>{row.age}</small></button>{/if}
        {/each}
      </div>
    {/if}
    {#if card.plus || card.gear}<div class="buttons" style:right="{m.buttonInset}px" style:bottom="{m.buttonInset}px" style:gap="{m.buttonGap}px">
      {#if card.gear}{@render round("gear", t("Calendar Settings"), gear)}{/if}
      {#if card.plus}{@render round("plus", card.plus.title, () => go(card.plus!.url))}{/if}
    </div>{/if}
  </div>
{/key}{/if}

{#if reminder}
  <div class={["sitePreview", "meeting", { right }]} role="dialog" tabindex="-1" aria-label={reminder.title} in:grow|global out:shrink|global {@attach cover(tile)} style="{look}; {spot(tile!)}" style:width={wide} style:border-radius="{m.corner}px" style:--inset="{m.inset}px">
    <span class="about"><b>{reminder.title}</b><small>{reminder.time}</small></span>
    <button class="join" onclick={() => send({ do: "meeting", title: "join" })}>{t("Join")}</button>
    <button class="dismiss" aria-label={t("Dismiss")} onclick={() => send({ do: "meeting", title: "dismiss" })}><svg width="8" height="8" viewBox="0 0 8 8" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><path d="m1 1 6 6M7 1 1 7" /></svg></button>
  </div>
{/if}

<style>
  /* It grows from a point near its tile. */
  .sitePreview { position: absolute; z-index: 19; box-sizing: border-box; overflow: hidden; outline: 0; transform-origin: 33% 14%; font-size: 13px; line-height: 16px; color: var(--text); background: var(--fill); box-shadow: 0 4px 20px rgb(0 0 0 / 0.35); }
  .sitePreview.right { transform-origin: 67% 14%; }
  /* Over what scrolls. */
  .sitePreview::after { content: ""; position: absolute; inset: 0; border: 1px solid var(--edge); border-radius: inherit; pointer-events: none; }
  b { font-weight: 600; }
  small, .line, .extra { font-size: 12px; line-height: 15px; color: var(--secondary); }
  p { margin: 15.5px 16px; text-align: center; color: var(--muted); }
  p span { display: block; font-size: 14px; }
  .signIn { padding-bottom: 14px; text-align: center; }
  .signIn p { margin: 14px 16px 8px; }
  .primary { height: 22px; padding: 0 10px; border-radius: 5px; font-size: 12px; color: #fff; background: var(--accent, #2a2eff); }
  .scroll { box-sizing: border-box; height: 100%; overflow-y: auto; scrollbar-width: none; }
  .mail, .page { position: relative; display: flex; box-sizing: border-box; width: 100%; padding: 0 var(--inset); text-align: left; }
  .mail + .mail, .page + .page { margin-top: 1px; box-shadow: 0 -1px var(--line); }
  .mail { flex-direction: column; padding-top: 8.5px; }
  .page { align-items: center; gap: 8px; }
  .page i { display: grid; flex: none; place-items: center; width: 16px; height: 16px; --iconSide: 16px; }
  .page .subject { flex: 1; }
  .mail:hover::before, .page:hover::before { content: ""; position: absolute; inset: var(--in); z-index: -1; border-radius: 7px; background: var(--hover); }
  .mail, .page { z-index: 0; }
  .top { display: flex; justify-content: space-between; gap: 6px; }
  .top b, .subject { overflow: hidden; min-width: 0; text-overflow: ellipsis; white-space: nowrap; }
  .mail small { display: -webkit-box; overflow: hidden; -webkit-box-orient: vertical; -webkit-line-clamp: 2; line-clamp: 2; }
  .buttons { position: absolute; display: flex; }
  .round { display: grid; place-items: center; border-radius: 50%; color: var(--glyph); box-shadow: 0 1px 4px var(--buttonShadow); }
  .round.plus { background: var(--plus); border: 1px solid var(--plusRing); box-sizing: border-box; }
  .round.plus:hover { background: var(--plusHover); }
  .round.gear { background: var(--gear); }
  .round.gear:hover { background: var(--gearHover); }
  .timeline { position: relative; }
  .hour { position: absolute; left: 0; right: 0; padding: 3px 0 0 5px; border-top: 1px solid var(--line); font-size: 11px; line-height: 13px; color: var(--secondary); }
  .now { position: absolute; height: 6px; background: radial-gradient(circle at 3px 3px, var(--now) 3px, transparent 3.300px), linear-gradient(var(--now) 0 0) 6px 50% / 100% 1.500px no-repeat; }
  .events { position: absolute; top: 0; bottom: 0; }
  .event { position: absolute; display: flex; align-items: flex-start; gap: 4px; box-sizing: border-box; overflow: hidden; padding: 3px 5px; border-radius: 5px; font-size: 11px; line-height: 13px; background: linear-gradient(var(--event) 0 0), var(--fill); }
  .event:hover { background: linear-gradient(var(--eventHover) 0 0), var(--fill); }
  .event.past { opacity: 0.55; }
  .event.compact { align-items: center; padding-block: 0; }
  .whole { display: flex; flex: 1; flex-direction: column; gap: 1px; align-self: stretch; min-width: 0; text-align: left; font-size: 11px; line-height: 13px; }
  .compact .whole { flex-direction: row; align-items: center; gap: 6px; }
  .whole b, .whole small { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .whole small { font-size: 10px; line-height: 12px; color: var(--eventTime); }
  .join { flex: none; padding: 2px 6px; border-radius: 99px; font-size: 10px; font-weight: 600; line-height: 12px; color: rgb(0 0 0 / 0.85); background: rgb(255 240 199); }
  .compact .join { padding-block: 0; }
  .request { display: flex; gap: 8px; box-sizing: border-box; width: 100%; padding: var(--inset); text-align: left; }
  .request:hover { background: var(--hover); }
  .request > svg { flex: none; margin: 1px; color: rgb(63 185 80); }
  .request > svg.draft { color: var(--secondary); }
  .request .about { display: flex; flex: 1; flex-direction: column; gap: 7px; min-width: 0; }
  .request b { display: -webkit-box; overflow: hidden; -webkit-box-orient: vertical; -webkit-line-clamp: 3; line-clamp: 3; }
  .flow { display: flex; flex-wrap: wrap; gap: 8px; }
  .labels { gap: 5px; }
  .state { display: inline-flex; align-items: center; gap: 5px; font-size: 12px; line-height: 15px; }
  .state svg { color: var(--secondary); }
  /* The checks' room is kept while they are read. */
  .checks { min-width: 48px; min-height: 15px; }
  .failing { display: flex; align-items: center; gap: 5px; font-size: 12px; line-height: 15px; color: var(--secondary); }
  .failing svg { flex: none; }
  .failing span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  em { overflow: hidden; max-width: 192px; box-sizing: border-box; padding: 1px 6px; border: 1px solid color-mix(in srgb, var(--c) 35%, transparent); border-radius: 99px; font-size: 11px; font-style: normal; font-weight: 500; line-height: 14px; text-overflow: ellipsis; white-space: nowrap; background: color-mix(in srgb, var(--c) 18%, transparent); }
  .meeting { display: flex; align-items: center; gap: 10px; padding: 10px var(--inset); }
  .meeting .about { display: flex; flex: 1; flex-direction: column; gap: 2px; min-width: 0; }
  .meeting b, .meeting small { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .meeting small { font-size: 11px; line-height: 14px; }
  .meeting .join { padding: 5px 12px; font-size: 12px; line-height: 14px; }
  .dismiss { display: grid; flex: none; place-items: center; width: 18px; height: 18px; color: var(--secondary); }
</style>
