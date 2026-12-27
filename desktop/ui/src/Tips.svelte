<!-- [ArcTooltipController, ArcTooltipLabel] a control's words after a rest on it, in the space's colours. -->
<script lang="ts">
  import type { Attachment } from "svelte/attachments";
  import { untrack } from "svelte";
  import { fade } from "svelte/transition";
  import { capsDown, caps, fades, fired, idle, measures, placed, renameHint, titled, under, warm, type Tip } from "./hangs";
  import type { Command, ShellState } from "./host";
  import { held } from "./keys";

  let { off, keys, send, cards, edge, right, width, height, cover }: {
    /** Something is open over the window, or a row is dragged. */ off: boolean; /** What the keyboard does to the one that shows. */ keys?: ShellState["tip"]; send: (c: Command) => void; /** Tabs have their card. */ cards: boolean;
    /** How much of the window the sidebar has: past it the page has to make room. */ edge: number; /** It is on the right. */ right?: boolean; width: number; height: number; cover: (...moves: unknown[]) => Attachment<HTMLElement>;
  } = $props();
  let shown = $state.raw<{ tip: Tip; node: Element; pointer: { x: number; y: number }; hint: boolean; n: number }>();
  let due: { node: Element; timer: ReturnType<typeof setTimeout> } | undefined;
  let left = -Infinity, hinted: string | undefined, n = 0, mods = 0;
  /** Its shortcut was typed under its tip, which waits for the pointer to leave it and come back [TooltipVisit]. */
  let spent: Element | undefined;
  /** The tip on its way out, its shortcut typed. */
  let leaving = $state<number>();
  let fading = $state(fades);

  const cancel = () => { clearTimeout(due?.timer); due = undefined; };
  function hide(ms = fades) { if (shown) { fading = ms; if (shown.tip.keys) send({ do: "tip" }); shown = undefined; leaving = undefined; left = performance.now(); } }
  const dismiss = () => { cancel(); hide(); left = -Infinity; };
  function show(node: Element, tip: Tip, pointer: { x: number; y: number }) {
    cancel();
    const had = !!shown?.tip.keys;
    let hint = false;
    if (tip.tab) ({ shows: hint, hinted } = renameHint(tip.tab.id, !!tip.tab.renamed, hinted));
    leaving = undefined;
    shown = { tip, node, pointer, hint, n: ++n };
    if (tip.keys) send({ do: "tip", text: tip.keys, n: mods });
    else if (had) send({ do: "tip" });
  }
  /** The control under the pointer whose `title` this shows, and gives back. */
  let borrowed: ReturnType<typeof titled>;
  const giveBack = () => { borrowed?.untitled(); borrowed = undefined; };
  /** What is open over the window has its own to say. */
  const speaks = (node: Element) => !off || node === borrowed?.node;
  function borrow(target: EventTarget | null) {
    if (borrowed && target instanceof Node && borrowed.node.contains(target) && !(target as Element).closest?.("[title]")) return;
    const next = titled(target);
    giveBack();
    borrowed = next;
  }
  function move(event: PointerEvent) {
    mods = held(event);
    if (spent && !(event.target instanceof Node && spent.contains(event.target))) spent = undefined;
    borrow(event.target);
    let hit = event.buttons || event.pointerType === "touch" ? undefined : under(event.target, (t) => !!t.text && !(cards && t.tab));
    if (hit && !speaks(hit.node)) hit = undefined;
    if (!hit) { hide(); return cancel(); }
    if (shown?.node === hit.node) return;
    if (hit.node === spent) { hide(); return cancel(); }
    const pointer = { x: event.clientX, y: event.clientY };
    // A tab's waits whatever was up before it (GitHub #944).
    if (hit.tip.tab) hide();
    else if (shown || performance.now() - left < warm) return show(hit.node, hit.tip, pointer);
    // Every move starts the wait again.
    cancel();
    const { node } = hit;
    due = { node, timer: setTimeout(() => { if (node.isConnected && speaks(node)) { const now = under(node, (t) => !!t.text); if (now?.node === node) show(node, now.tip, pointer); } }, hit.tip.ms ?? (hit.tip.tab ? measures.tip.tabMs : idle)) };
  }
  // One whose shortcut was typed stays a moment, whatever that opened.
  $effect(() => { if (off && !keys?.fired && leaving === undefined) untrack(dismiss); });
  $effect(() => {
    if (!keys || !shown || shown.tip.keys !== keys.keys) return;
    if (keys.gone) return dismiss();
    if (!keys.fired || leaving === shown.n) return;
    leaving = shown.n;
    spent = shown.node;
    cancel();
    const mine = shown.n;
    setTimeout(() => { if (shown?.n === mine) { hide(fired.fade); left = -Infinity; } }, fired.stay);
  });
  $effect(() => () => { clearTimeout(due?.timer); giveBack(); });
  // Its control went from under a pointer at rest: a closed tab's row.
  $effect(() => {
    if (!shown) return;
    const { node } = shown, watch = new MutationObserver(() => { if (!node.isConnected) dismiss(); });
    watch.observe(document.body, { childList: true, subtree: true });
    return () => watch.disconnect();
  });
  let at = $state.raw({ x: 0, y: 0, over: false, points: false, wraps: false });
  const place = (now: NonNullable<typeof shown>): Attachment<HTMLElement> => (node) => {
    const words = node.querySelector("b")!, wraps = words.scrollWidth > 280;
    node.classList.toggle("wraps", wraps);
    const spot = placed(now.tip.at ?? "corner", now.node.getBoundingClientRect(), now.pointer, { w: node.offsetWidth, h: node.offsetHeight }, { w: width, h: height });
    at = { ...spot, wraps };
    [node.style.left, node.style.top] = [`${spot.x}px`, `${spot.y}px`];
    return (right ? spot.x < width - edge : spot.x + node.offsetWidth > edge) ? cover()(node) : undefined;
  };
  const down = $derived(shown?.tip.keys ? capsDown(shown.tip.keys, keys?.keys === shown.tip.keys ? keys : undefined) : []);
  const modifiers = new Set(["Control", "Shift", "Alt", "Meta"]);
  function key(event: KeyboardEvent) {
    mods = held(event);
    if (!shown) { if (event.type === "keydown" && !modifiers.has(event.key)) cancel(); return; }
    // The shell knows which press is its shortcut.
    if (shown.tip.keys) send({ do: "tipKey", n: event.keyCode, x: mods, on: event.type === "keydown" });
    else if (event.type === "keydown" && !modifiers.has(event.key)) dismiss();
  }
</script>

<svelte:window onpointermove={move} onpointerdowncapture={dismiss} onwheelcapture={dismiss} ondragstartcapture={dismiss} onblur={() => { mods = 0; if (leaving === undefined) dismiss(); }} onkeydowncapture={key} onkeyupcapture={key} />
<svelte:document onpointerleave={() => { cancel(); hide(); giveBack(); }} />

{#if shown}{#key shown.n}
  <div class={["tip", { points: at.points, over: at.over, two: shown.hint }]} role="tooltip" {@attach place(shown)} out:fade={{ duration: fading }}>
    <span class="words"><b>{shown.tip.text}</b>{#if shown.hint}<small>{measures.tip.rename}</small>{/if}</span>
    {#if shown.tip.badge}<span class="profile"><svg width="14" height="14" viewBox="0 0 14 14" fill="currentColor" aria-hidden="true"><circle cx="7" cy="7" r="7" fill-opacity="0.1" />{#each [4.5, 8] as x (x)}<rect {x} y="3" width="1.5" height="4" rx="0.75" />{/each}<path d="M4.100 9.600Q7 11.200 9.900 9.600" fill="none" stroke="currentColor" stroke-width="1.350" stroke-linecap="round" /></svg>{shown.tip.badge}</span>{/if}
    {#if shown.tip.keys}<span class="keys">{#each caps(shown.tip.keys) as key, i (i)}<kbd class={{ down: down[i] }}><i>{key}</i></kbd>{/each}</span>{/if}
  </div>
{/key}{/if}

<style>
  .tip { position: absolute; z-index: 30; display: flex; align-items: center; box-sizing: border-box; width: max-content; min-height: 28px; padding: 0 10px; border-radius: 14px; pointer-events: none;
    font-size: 12px; line-height: 15px; font-weight: 500; color: var(--tipTitle); background: var(--tipFill); box-shadow: inset 0 0 0 0.5px var(--tipEdge); }
  /* Two lines or more: a rounded rectangle. */
  .two, .tip:global(.wraps) { padding-block: 6px; border-radius: 10px; }
  .points { border-top-left-radius: 4px; }
  .points.over { border-top-left-radius: 14px; border-bottom-left-radius: 4px; }
  .points.over.two, .points.over:global(.wraps) { border-top-left-radius: 10px; }
  .words { display: flex; flex-direction: column; gap: 1px; }
  b { font-weight: 500; white-space: nowrap; }
  .tip:global(.wraps) b { display: -webkit-box; width: 280px; overflow: hidden; white-space: normal; overflow-wrap: anywhere; -webkit-box-orient: vertical; -webkit-line-clamp: 3; line-clamp: 3; }
  small { font-size: 11px; line-height: 14px; font-weight: 400; opacity: 0.6; }
  .keys { display: flex; gap: 3px; margin-left: 6px; }
  kbd { box-sizing: border-box; min-width: 19px; height: 19px; padding: 1px 1px 2.5px; border-radius: 4.5px; background: var(--tipCapEdge); font: 700 10px/15.5px var(--font); transition: padding 0.1s ease-in-out, line-height 0.1s ease-in-out; }
  @media (prefers-reduced-motion: reduce) { kbd { transition: none; } }
  /* [TooltipKeys.face] one held sinks onto its edge. */
  kbd.down { padding-bottom: 1px; line-height: 17px; }
  kbd i { display: block; padding: 0 4px; border-radius: 3.5px; text-align: center; font-style: normal; color: var(--tipGlyph); background: var(--tipCap); }
  /* [ProfilePill] */
  .profile { display: flex; align-items: center; gap: 3px; height: 22px; margin-left: 6px; padding: 0 6px; border-radius: 11px; font-size: 11px; color: var(--tipGlyph); background: var(--tipCap); }
  .profile:last-child { margin-right: -7px; }
</style>
