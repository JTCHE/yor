<!-- Settings ▸ Behavior ▸ Air Traffic Control… (AirTrafficControlView.swift, 508 × 440, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import { tick, untrack } from "svelte";
  import type { Command, RoutesState, RouteTarget } from "./host";
  import Menu from "./Menu.svelte";
  import type { MenuItem } from "./menus";
  import { dropIndex, restOffset, shiftOf } from "./routeDrag";
  import { dim, drop, undim } from "./sheets";

  let { routes, spaces, send }: { routes: RoutesState; spaces: { id: string; title: string }[]; send: (c: Command) => void } = $props();
  let list = $state<HTMLElement>();
  const act = (title: string, id?: string, url?: string) => send({ do: "routes", title, ...(id ? { id } : {}), ...(url === undefined ? {} : { url }) });
  const focus = (node: HTMLElement): void => { node.focus(); };
  // Any of a route's addresses will do. − takes its own out; the last one takes the route with it, as in Arc.
  type Route = RoutesState["routes"][number];
  let menu = $state.raw<{ items: MenuItem[]; x: number; y: number }>();
  /** The field that has the keys once the shell has told of it. */
  let next: { id: string; n: number } | undefined;
  const add = (r: Route) => { next = { id: r.id, n: (r.more?.length ?? 0) + 1 }; act("addAddress", r.id); };
  const takeOut = (r: Route, n: number) => { if (!r.more) return act("remove", r.id); next = { id: r.id, n: 0 }; send({ do: "routes", title: "removeAddress", id: r.id, n }); };
  $effect(() => {
    const now = routes.routes, to = next, i = to ? now.findIndex((r) => r.id === to.id) : -1;
    if (!to || i < 0 || (now[i]!.more?.length ?? 0) < to.n) return;
    next = undefined;
    void tick().then(() => list?.querySelectorAll(".route")[i]?.querySelectorAll("input")[to.n]?.focus());
  });
  function context(event: MouseEvent, r: Route) {
    if ((event.target as Element).closest?.("input")) return;
    event.preventDefault();
    menu = { items: [{ title: t("Add Address"), pick: () => add(r) }, { title: t("Remove Route"), pick: () => act("remove", r.id) }], x: event.clientX, y: event.clientY };
  }
  // The first match wins, so a route is dragged by the handle left of it (RouteDrag.swift, RouteHandleView.swift).
  const GAP = 24, SLOP = 2, EDGE = 24, STEP = 160;
  let press: { id: string; y: number; top: number; at: number; most: number } | undefined;
  let held = $state<{ id: string; from: number; to: number; y: number; pitches: number[]; let?: boolean }>();
  let scrolling = 0, slides: ReturnType<typeof setTimeout> | undefined;
  const still = (): boolean => matchMedia("(prefers-reduced-motion: reduce)").matches;
  const lift = (event: PointerEvent, id: string): void => {
    if (event.button || held) return;
    event.preventDefault();
    (event.currentTarget as HTMLElement).setPointerCapture?.(event.pointerId);
    press = { id, y: event.clientY, top: list!.scrollTop, at: event.clientY, most: list!.scrollHeight - list!.clientHeight };
  };
  const move = (event: PointerEvent): void => {
    if (!press || held?.let) return;
    press.at = event.clientY;
    if (!held) {
      if (Math.abs(press.at - press.y) < SLOP) return;
      const from = routes.routes.findIndex((r) => r.id === press!.id);
      if (from < 0) { press = undefined; return; }
      held = { id: press.id, from, to: from, y: 0, pitches: [...list!.querySelectorAll<HTMLElement>(".route")].map((r) => r.offsetHeight + GAP) };
    }
    follow();
    const box = list!.getBoundingClientRect(), way = press.at < box.top + EDGE ? -1 : press.at > box.bottom - EDGE ? 1 : 0;
    if (way !== scrolling) { scrolling = way; void scroll(way); }
  };
  // In the content, so the row stays under the pointer while the list scrolls; and in it, or it would make the list longer.
  const follow = (): void => {
    if (!press || !held || held.let) return;
    const before = restOffset(held.from, 0, held.pitches), after = restOffset(held.from, held.pitches.length - 1, held.pitches);
    held.y = Math.min(after + 8, Math.max(before - 8, press.at - press.y + list!.scrollTop - press.top));
    held.to = dropIndex(held.from, held.y, held.pitches);
  };
  const scroll = async (way: number): Promise<void> => {
    while (way && way === scrolling && held && press && list) {
      list.scrollTop = Math.min(press.most, Math.max(0, list.scrollTop + way * held.pitches[held.to]!));
      follow();
      await new Promise((done) => setTimeout(done, STEP));
    }
  };
  // The held row slides the last bit into its place; the others are where the new order puts them.
  const end = (dropped: boolean): void => {
    press = undefined;
    scrolling = 0;
    if (!held || held.let) return;
    const { id, from } = held, to = dropped ? held.to : from;
    held = { ...held, to, y: restOffset(from, to, held.pitches), let: true };
    slides = setTimeout(() => {
      if (to === from) held = undefined;
      else {
        send({ do: "routes", title: "move", id, n: to });
        slides = setTimeout(() => { held = undefined; }, 1000);   // the answer clears it
      }
    }, still() ? 0 : 150);
  };
  const order = $derived(routes.routes.map((r) => r.id).join());
  $effect.pre(() => { order; untrack(() => { clearTimeout(slides); press = undefined; scrolling = 0; held = undefined; }); });
  const place = (id: string, i: number): string | undefined => {
    const by = !held ? 0 : held.id === id ? held.y : shiftOf(i, held.from, held.to, held.pitches);
    return by ? `translate: 0 ${by}px` : undefined;
  };
  // A new one has the keys, and is in view.
  let had: number | undefined;
  $effect(() => {
    const n = routes.routes.length, before = had;
    had = n;
    if (before !== undefined && n > before) void tick().then(() => { const field = [...list!.querySelectorAll("input")].at(-1); field?.focus(); field?.scrollIntoView({ block: "end" }); });
  });
</script>

{#snippet address(r: Route, n: number)}
  <input aria-label={n ? t("Link URL %@", n + 1) : t("URL")} placeholder="yorbrowser.com" value={n ? r.more![n - 1] : r.text} oninput={(e) => (n ? send({ do: "routes", title: "text", id: r.id, url: e.currentTarget.value, n }) : act("text", r.id, e.currentTarget.value))} spellcheck="false" />
  <button class="remove" aria-label={r.more ? t("Remove Address") : t("Remove")} title={r.more ? t("Remove Address") : t("Remove")} onclick={() => takeOut(r, n)}><svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.5" fill="currentColor" /><path d="M4 7h6" stroke="light-dark(#fff, #282828)" stroke-width="1.4" stroke-linecap="round" /></svg></button>
{/snippet}
{#snippet target(to: RouteTarget, id?: string)}
  <div class="to">
    <select aria-label={t("Open in")} value={to.opens} onchange={(e) => act("opens", id, e.currentTarget.value)}>
      <optgroup label={t("Open in Space")}><option value="recent">{t("Most Recent Space")}</option>{#each spaces as s (s.id)}<option value={s.id}>{s.title}</option>{/each}</optgroup>
      <hr /><option value="little">{t("Little Window")}</option>
    </select>
    {#if to.little}
      <select aria-label={t("Little Window space")} title={t("The space the Little Window opens in: the page loads with its sign-ins, and Ctrl+O moves it there")} value={to.little} onchange={(e) => act("little", id, e.currentTarget.value)}>
        <optgroup label={t("Little Window in")}><option value="recent">{t("Most Recent Space")}</option>{#each spaces as s (s.id)}<option value={s.id}>{s.title}</option>{/each}</optgroup>
      </select>
    {/if}
  </div>
{/snippet}

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape" && !menu) { e.preventDefault(); e.stopPropagation(); if (held) end(false); else act("close"); } }} />

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={t("Air Traffic Control")} tabindex="-1" {@attach focus}>
    <header><b>{t("Air Traffic Control")}</b><button class="new" onclick={() => act("add")}>{t("New Route")}</button>
      <button class="close" aria-label={t("Close")} title={t("Close")} onclick={() => act("close")}><svg width="15" height="15" viewBox="0 0 15 15" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" aria-hidden="true"><path d="m2 2 11 11M13 2 2 13" /></svg></button></header>
    <div class="scroll" bind:this={list}>
      {#each routes.routes as r, i (r.id)}
        <div class={["route", { slides: held && held.id !== r.id, held: held?.id === r.id, let: held?.id === r.id && held.let }]} style={place(r.id, i)} role="group" aria-label={r.text || t("Route")} oncontextmenu={(e) => context(e, r)}>
          {#if routes.routes.length > 1}<span class="handle" role="presentation" title={t("Drag to change the order. The first route that matches is used.")} onpointerdown={(e) => lift(e, r.id)} onpointermove={move} onpointerup={() => end(true)} onpointercancel={() => end(false)}><svg width="15" height="11" viewBox="0 0 15 11" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" aria-hidden="true"><path d="M1 1h13M1 5.500h13M1 10h13" /></svg></span>{/if}
          <div><i><svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" aria-hidden="true"><path d="M6.7 9.3 9.3 6.7M7 5l1.5-1.5a2.8 2.8 0 0 1 4 4L11 9M9 11l-1.5 1.5a2.8 2.8 0 0 1-4-4L5 7" /></svg>{t("URL")}</i>
            <select class="match" aria-label={t("Match")} value={r.match} onchange={(e) => act("match", r.id, e.currentTarget.value)}><option value="equals">{t("Is equal to")}</option><option value="contains">{t("Contains")}</option><option value="host">{t("Host equals")}</option></select>
            {@render address(r, 0)}
            <button class="remove" aria-label={t("Add Address")} title={t("Add Address")} onclick={() => add(r)}><svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.5" fill="currentColor" /><path d="M4 7h6M7 4v6" stroke="light-dark(#fff, #282828)" stroke-width="1.4" stroke-linecap="round" /></svg></button></div>
          {#each r.more ?? [] as _, n (n)}<div class="also">{@render address(r, n + 1)}</div>{/each}
          <div class="where"><i><svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 3v5a2 2 0 0 0 2 2h8M10 7l3 3-3 3" /></svg>{t("Open in")}</i>{@render target(r.to, r.id)}</div>
        </div>
      {:else}<p class="none">{t("Add a route to open matching links from other apps in a chosen space.")}</p>{/each}
    </div>
    <footer><span>{t("Default")}</span>{@render target(routes.usual)}</footer>
  </div>
</div>
{#if menu}<Menu {...menu} {send} pick={() => {}} colour={() => {}} close={() => (menu = undefined)} />{/if}

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; box-sizing: border-box; width: min(508px, 100% - 32px); height: min(440px, 100% - 32px); padding: 0 24px; border-radius: 10px; outline: 0; font-size: 13px; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  header { display: flex; align-items: center; flex: none; height: 76px; padding-top: 8px; border-bottom: 1px solid var(--line); }
  b { flex: 1; font-weight: 700; }
  .new { text-align: center; width: 110px; height: 28px; border-radius: 6px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  .close, .remove { display: grid; place-items: center; flex: none; width: 32px; height: 32px; padding: 0; color: var(--dim); background: none; box-shadow: none; }
  .close { margin-left: 24px; }
  .remove { width: 14px; height: 14px; }
  .scroll { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: thin; padding: 24px 0 16px 31px; }
  .route + .route { margin-top: 24px; }
  .route { position: relative; }
  .route::before { content: ""; position: absolute; inset: -8px 0 -8px -31px; border-radius: 5.5px; opacity: 0; pointer-events: none; transition: opacity 0.15s ease-out;
    background: linear-gradient(light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)) 0 0), light-dark(#ececec, #282828); box-shadow: 0 1.5px 8px rgb(0 0 0 / 0.25); }
  .route.slides, .route.let { transition: translate 0.15s ease-out; }
  .route.held { z-index: 1; }
  .route.held::before { opacity: 1; }
  .route > * { position: relative; }
  .route > .handle { position: absolute; top: 0; bottom: 0; left: -31px; display: grid; place-items: center; width: 28px; color: var(--dim); opacity: 0; cursor: grab; touch-action: none; transition: opacity 0.1s; }
  .handle::before { content: ""; position: absolute; width: 22px; height: 30px; border-radius: 7px; opacity: 0; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); transition: opacity 0.1s; }
  .scroll:not(:has(.held)) .route:hover > .handle, .route.held > .handle, .handle:active { opacity: 1; }
  .handle:active { cursor: grabbing; }
  .handle:is(:hover, :active) { color: inherit; }
  .route:not(.held) > .handle:is(:hover, :active)::before { opacity: 1; }
  @media (prefers-reduced-motion: reduce) { .route.slides, .route.let, .route::before, .handle, .handle::before { transition: none; } }
  .route > div { display: flex; align-items: center; gap: 8px; }
  .route > .where { align-items: baseline; margin-top: 4px; padding-left: 57px; }
  i { display: flex; align-items: center; gap: 6px; flex: none; width: 49px; font-style: normal; color: var(--dim); }
  /* The others under the first one's field. */
  .route > .also { margin-top: 4px; padding-left: 175px; }
  .where i { width: 70px; }
  select, input { box-sizing: border-box; height: 24px; padding: 0 6px; border: 0; border-radius: 5.5px; outline: 0; color: inherit; font: 13px var(--font); background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  input { flex: 1; min-width: 0; max-width: 210px; user-select: text; }
  input:focus { box-shadow: 0 0 0 3px color-mix(in srgb, var(--accent) 50%, transparent); }
  option, optgroup { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  .match { width: 110px; }
  .to { display: flex; flex-direction: column; gap: 4px; }
  .to select { width: 165px; }
  .none { display: grid; place-content: center; height: 100%; max-width: 300px; margin: 0 auto; font-size: 12px; text-align: center; color: var(--dim); }
  footer { display: flex; align-items: center; flex: none; height: 90px; padding-left: 36px; border-top: 1px solid var(--line); }
  footer span { width: 104px; }
</style>
