<!-- The spaces at the sidebar's bottom [SpaceDockView]: a click goes to one, a drag reorders them, a tab let go on one moves
     there, and held over one opens it. -->
<script lang="ts">
  import { rowFrom } from "./drop";
  import { centring, iconSize, overflows, squeezed, whileMaking, widths } from "./dock";
  import { spaceIdle, tip } from "./hangs";
  import type { Command, NewSpace, Row, ShellState, Space } from "./host";
  import AgentFace from "./AgentFace.svelte";
  import { marks as atWork } from "./agentPages.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import { drag, endDrag } from "./drag.svelte";
  import { moves } from "./motion";

  let { spaces, space, narrow = false, swipe = 0, draft, find, menu, keys, profile, send }: { keys?: Record<string, string>; /** Its profile's name. */ profile: (s: Space) => string | undefined; spaces: ShellState["spaces"]; space: Space; /** "Fit more in a narrow sidebar". */ narrow?: boolean; /** Where two fingers have the spaces, in spaces from the open one. */ swipe?: number; /** The one being made, lit after them. */ draft?: NewSpace; find: (id: string) => Row | undefined; menu: (s: Space, x: number, y: number) => void; send: (c: Command) => void } = $props();

  /** The space held: from which cell and over which one, and how far it follows the pointer. */
  let held = $state<{ id: string; from: number; to: number; x: number; moved: boolean; lands: boolean }>();
  let just = false;
  function press(event: PointerEvent, id: string, from: number) {
    if (event.button !== 0) return;
    const cell = event.currentTarget as HTMLElement, { clientX: x, clientY: y } = event, w = cell.getBoundingClientRect().width || 1;
    held = { id, from, to: from, x: 0, moved: false, lands: false };
    just = false;
    cell.setPointerCapture?.(event.pointerId);
    const going = new AbortController(), on = (type: "pointermove" | "pointerup" | "pointercancel", does: (e: PointerEvent) => void) => cell.addEventListener(type, does, { signal: going.signal });
    on("pointermove", (e) => {
      if (!held || held.lands || (!held.moved && Math.abs(e.clientX - x) < 3 && Math.abs(e.clientY - y) < 3)) return;
      const dx = Math.min(Math.max(e.clientX - x, -from * w), (spaces.length - 1 - from) * w);
      Object.assign(held, { moved: true, x: dx, to: Math.min(Math.max(from + Math.round(dx / w), 0), spaces.length - 1) });
    });
    on("pointercancel", () => { going.abort(); held = undefined; });
    on("pointerup", () => {
      going.abort();
      if (!held) return;
      const { to } = held;
      // Let go in its own cell it is a click, however shaky.
      if (to === from) {
        if (!held.moved || !moves()) { held = undefined; return; }
        // It slides back, and opens [SpaceDockView.release].
        Object.assign(held, { x: 0, lands: true });
        setTimeout(() => { held = undefined; }, 150);
        return;
      }
      just = true;
      Object.assign(held, { x: (to - from) * w, lands: true });
      setTimeout(() => { held = undefined; send({ do: "library", title: "moveSpace", id, n: to }); }, matchMedia("(prefers-reduced-motion: reduce)").matches ? 0 : 150);
    });
  }
  const shift = (id: string, i: number) => !held?.moved ? undefined : held.id === id ? `${held.x}px` : held.from < i && i <= held.to ? "-100%" : held.to <= i && i < held.from ? "100%" : undefined;

  // Squeezed, every space is a dot but the one under the pointer, or the open one [SpaceDock.wide].
  let room = $state(0);
  let hovered = $state<string>();
  const wide = $derived(spaces.some((s) => s.id === hovered) ? hovered : space.id);
  const tight = $derived(room > 0 && !draft && squeezed(spaces.length, room, narrow));
  const small = (s: Space) => tight && s.id !== wide;
  const cells = $derived(room > 0 && draft ? whileMaking(spaces.length, room) : room > 0 ? widths(spaces.length, spaces.findIndex((s) => s.id === wide), room, narrow) : []);

  // More than fit at their narrowest: opening one scrolls it to the middle, and a sideways swipe over the row is the row's.
  let row = $state<HTMLElement>();
  const cut = $derived(overflows(cells, room));
  $effect(() => {
    const at = spaces.findIndex((s) => s.id === space.id), count = spaces.length;
    if (row && cut) row.scrollTo?.({ left: centring(at, widths(count, at, room, narrow), room), behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth" });
  });

  /** [SpaceDock.swipeInk] the space left gives its ink to the one that comes; past an end nothing changes. */
  const ink = $derived.by(() => {
    const at = spaces.findIndex((s) => s.id === space.id), next = spaces[at + Math.sign(swipe)], share = Math.min(1, Math.abs(swipe));
    return swipe && next && !tight && !draft ? { [space.id]: 1 - share, [next.id]: share } : {};
  });

  let target = $state<string>();
  let opens: ReturnType<typeof setTimeout> | undefined;
  $effect(() => () => clearTimeout(opens));
  function over(event: DragEvent, s: Space) {
    const id = drag.id ?? rowFrom(event.dataTransfer);
    if (!id) return;
    event.preventDefault();
    event.stopPropagation();
    if (event.dataTransfer) event.dataTransfer.dropEffect = "move";
    drag.over = drag.combine = undefined;
    if (target === s.id) return;
    leave();
    target = s.id;
    if (s.id !== space.id) opens = setTimeout(() => { if (target === s.id) send({ do: "focusSpace", id: s.id }); }, 200);
  }
  function leave() { clearTimeout(opens); target = undefined; }
  function drop(event: DragEvent, s: Space) {
    const id = drag.id ?? rowFrom(event.dataTransfer);
    event.preventDefault();
    event.stopPropagation();
    leave();
    endDrag();
    if (id && find(id)) send({ do: "dropOnSpace", id, url: s.id });
  }
</script>

<div class={["dock", { tight }]} role="presentation" bind:this={row} bind:clientWidth={room} onwheel={(e) => { if (cut && Math.abs(e.deltaX) > Math.abs(e.deltaY)) e.stopPropagation(); }}>
  {#each spaces as s, i (s.id)}
    <button class={["space", { current: !draft && s.id === (tight ? wide : space.id), small: small(s), dot: small(s) || (!s.emoji && !s.symbol && !s.image), dark: space.palette.dark, target: target === s.id, swiping: s.id in ink, held: held?.moved && held.id === s.id, slides: held?.moved && (held.id !== s.id || held.lands) }]}
      data-icon="dock {s.id}" {@attach tip(() => ({ text: atWork.spaces[s.id] ?? s.title, badge: profile(s), keys: keys?.[`space${i + 1}`], at: "above", ms: spaceIdle }))} aria-label={s.title} style:--ink={ink[s.id]} style:translate={shift(s.id, i)} style:width={cells[i] ? `${cells[i]}px` : undefined} style:font-size={cells[i] ? `${iconSize(cells[i])}px` : undefined}
      onpointerenter={() => (hovered = s.id)} onpointerleave={() => (hovered = undefined)}
      onpointerdown={(e) => press(e, s.id, i)} oncontextmenu={(e) => { e.preventDefault(); menu(s, e.clientX, e.clientY); }}
      ondragover={(e) => over(e, s)} ondragleave={leave} ondrop={(e) => drop(e, s)}
      onclick={() => { if (just) just = false; else send({ do: "focusSpace", id: s.id }); }}>{#if !small(s) && (s.emoji || s.symbol || s.image)}<SpaceIcon icon={s} foot={{ open: !draft && s.id === space.id, dark: space.palette.dark }} size={cells[i] ? Math.min(11, iconSize(cells[i])) : 11} picture={cells[i] ? Math.min(16, Math.floor(cells[i])) : 16} />{/if}{#if atWork.spaces[s.id]}<i class="agent" role="img" aria-label={atWork.spaces[s.id]}><AgentFace side={8} still /></i>{/if}</button>
  {/each}
  {#if draft}{const icon = $derived(!!draft.chosen && !!(draft.emoji || draft.symbol || draft.image))}
    <span class={["space current", { dot: !icon, dark: space.palette.dark }]} style:width={cells.length ? `${cells.at(-1)}px` : undefined}>{#if icon}<SpaceIcon icon={draft} size={11} picture={16} />{/if}</span>{/if}
</div>

<style>
  .dock { display: flex; justify-content: safe center; flex: 1; min-width: 0; overflow-x: auto; scrollbar-width: none; }
  .space { display: grid; place-items: center; flex: none; width: var(--dockCellWidth); height: 32px; font-size: var(--dockIconSize); border-radius: 6px; --ink: 0; filter: saturate(calc(0.2 + 0.8 * var(--ink))); opacity: calc(0.45 + 0.55 * var(--ink));
    transition: background 0.25s, filter 0.25s, opacity 0.25s, scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  .space:hover { --ink: 1; background: rgb(0 0 0 / 0.05); }
  .space.dark:hover { background: rgb(255 255 255 / 0.078); }
  .space:active { scale: 0.92; }
  .space.current { --ink: 1; }
  .space.swiping { transition: none; }
  /* SpaceDock.dotAlpha. */
  .space.dot { filter: none; opacity: 1; }
  .dot::after { content: ""; width: 8px; height: 8px; border-radius: 50%; background: rgb(0 0 0 / calc(0.25 + 0.25 * var(--ink))); transition: background 0.25s; }
  .swiping::after { transition: none; }
  .small::after { width: 4px; height: 4px; }
  /* No fill under the pointer there: the cells slide. */
  .tight .space { transition: width 0.2s ease-out, scale 0.2s cubic-bezier(0.34, 1.7, 0.64, 1); }
  .tight .space:hover { background: none; }
  .dot.dark::after { background: rgb(255 255 255 / calc(0.18 + 0.32 * var(--ink))); }
  .agent { position: absolute; right: 0; bottom: 0; }
  .space:has(.agent) { position: relative; }
  .space.target { --ink: 1; background: var(--hover); }
  /* The ones it passes give their place in 0.2 s; let go, it slides into its own in 0.15. */
  .slides { transition: translate 0.2s ease-out; }
  .held { position: relative; z-index: 1; --ink: 1; scale: 1; transition: none; }
  .held.slides { transition: translate 0.15s ease-out; }
  @media (prefers-reduced-motion: reduce) { .slides, .held.slides { transition: none; } }
</style>
