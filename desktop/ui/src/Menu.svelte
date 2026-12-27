<script lang="ts">
  import { t } from "./l10n";
  import type { Command, IconOf } from "./host";
  import Favicon from "./Favicon.svelte";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import PluginMark from "./PluginMark.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import { blursPage } from "./glass";
  import { aimMs, aims, typedRow, type Point } from "./menuAim";
  import { away } from "./motion";
  import { picturePath } from "./splitPicture";
  import { tick } from "svelte";
  let { items, x, y, up = false, end = false, blurs = false, send, pick, colour, close }: { items: MenuItem[]; x: number; y: number; up?: boolean; /** `x` is its right edge. */ end?: boolean; /** The page can be blurred behind it. */ blurs?: boolean; send: (c: Command) => void; pick: (icon: { id: string; at: string }) => void; /** Opens the picker of a colour of its own for `id`. */ colour: (asked: { id: string; act: string; value?: string }) => void; /** `chosen`: by one of its rows. */ close: (chosen?: boolean) => void } = $props();
  type Item = Exclude<MenuItem, "line">;
  /** The open submenus, outermost first. */
  let open = $state.raw<Item[]>([]);
  /** It is on its way out: a click has nothing more to say. */
  let gone = false;
  let top = $state<HTMLElement>();
  /** Alt is held: some rows are another then. The key opens nothing of the system's here. */
  let alt = $state(false);
  const held = (e: KeyboardEvent) => { if (e.key !== "Alt" || gone) return; alt = e.type === "keydown"; e.preventDefault(); };
  const shownOf = (item: MenuItem): MenuItem => (alt && item !== "line" && item.alt) || item;
  function fit(node: HTMLElement): void {
    // Another one may take its place while it goes.
    void items;
    gone = false;
    node.closest<HTMLElement>(".veil")!.style.pointerEvents = "";
    open = [];
    clearTimeout(waiting);
    node.querySelectorAll(".chosen").forEach((e) => e.classList.remove("chosen"));
    const box = node.getBoundingClientRect();
    node.style.left = `${Math.max(6, Math.min(end ? x - box.width : x, innerWidth - box.width - 6))}px`;
    node.style.top = `${Math.max(6, Math.min(up ? y - box.height : y, innerHeight - box.height - 6))}px`;
    node.focus();
  }
  let clear: (() => void) | void;
  const blur = (node: HTMLElement) => { void items, void x, void y; clear = blursPage(() => blurs, () => 10, send)(node); return () => clear?.(); };
  const leave = (node: HTMLElement) => { gone = true; clearTimeout(waiting); clear?.(); return away(node); };
  /** A submenu beside its row, or on the other side, or up, where the window ends. It is out of what scrolls. */
  function beside(node: HTMLElement): void {
    const box = node.getBoundingClientRect(), row = node.parentElement!.getBoundingClientRect(), over = node.parentElement!.closest(".menu")!.getBoundingClientRect(), right = over.right - 4;
    const left = right + box.width > innerWidth - 6 && box.width < over.left ? over.left + 4 - box.width : right;
    node.style.left = `${left}px`;
    node.style.top = `${Math.max(6, Math.min(row.top - 5, innerHeight - box.height - 6))}px`;
  }
  function choose(item: Item, row: EventTarget | null) {
    if (gone || item.off || !(item.run || item.icon || item.pick)) return;
    (row as HTMLElement).classList.add("chosen");
    close(true); item.pick?.(); if (item.run) send(item.run); if (item.icon) pick(item.icon);
  }
  const paint = (id: string, name: string) => { close(true); send({ do: "act", id, title: `colour:${name}` }); };
  const custom = (c: { id: string; act: string; value?: string }) => { if (gone) return; close(true); colour(c); };

  /** Where the pointer was, the row it asks for on its way to the submenu that is open, and how long it may stop there. */
  let was: Point | undefined, wants: (() => void) | undefined, aimed = 0, waiting: ReturnType<typeof setTimeout> | undefined;
  const boxOf = (depth: number) => [...(top?.querySelectorAll(".under") ?? [])][depth]?.getBoundingClientRect();
  const soon = (at: Point, submenu?: DOMRect) => { clearTimeout(waiting); if (submenu && was && aims(was, at, submenu)) waiting = setTimeout(settle, aimMs); else settle(); };
  function settle() { clearTimeout(waiting); wants?.(); wants = undefined; }
  function over(e: PointerEvent, depth: number, item?: Item) {
    const row = e.currentTarget as HTMLElement, button = row.matches("button") ? row : row.querySelector<HTMLElement>(":scope > button"), at = { x: e.clientX, y: e.clientY };
    wants = () => { open = [...open.slice(0, depth), ...(item?.under ? [item] : [])]; (button && !button.matches(":disabled") ? button : row.closest<HTMLElement>(".menu"))?.focus({ preventScroll: true }); };
    aimed = depth;
    soon(at, open[depth] && open[depth] !== item ? boxOf(depth) : undefined);
    was = at;
  }
  function move(e: PointerEvent) {
    const at = { x: e.clientX, y: e.clientY };
    if (at.x === was?.x && at.y === was.y) return;
    if (wants) soon(at, boxOf(aimed));
    was = at;
  }
  /** Off the menus: no row is lit but the one whose submenu is open. */
  const off = () => { if (gone) return; settle(); if (top?.contains(document.activeElement)) top.focus({ preventScroll: true }); };

  const rowsOf = (menu: Element) => [...menu.querySelectorAll<HTMLButtonElement>(":scope > .rows > button:not(:disabled), :scope > .rows > .sub > button:not(:disabled)")];
  let typed = "", quiet = 0;
  function step(event: KeyboardEvent) {
    const here = document.activeElement as HTMLElement, menu = here.closest(".menu") ?? top!, rows = rowsOf(menu), at = rows.indexOf(here as HTMLButtonElement), key = event.key, typing = !!typed && event.timeStamp - quiet < 1000;
    // Its submenu, and out of it again.
    const into = here.matches(".sub > button") ? here : undefined, out = menu.matches(".under") ? menu.parentElement!.querySelector<HTMLElement>(":scope > button")! : undefined;
    if (key === "Escape") close();
    else if (key === "ArrowDown" || key === "ArrowUp") rows[(at + (key === "ArrowDown" ? 1 : rows.length - (at < 0 ? 0 : 1))) % rows.length]?.focus();
    else if (key === "Home" || key === "PageUp") rows[0]?.focus();
    else if (key === "End" || key === "PageDown") rows.at(-1)?.focus();
    else if ((key === "ArrowRight" || key === "Enter" || (key === " " && !typing)) && into) { into.click(); void tick().then(() => { const under = into.parentElement!.querySelector(".under"); if (under) rowsOf(under)[0]?.focus(); }); }
    else if (key === "ArrowLeft" && out) { let depth = 0; for (let m: Element | null | undefined = menu; m?.matches(".under"); m = m.parentElement!.closest(".menu")) depth++; open = open.slice(0, depth - 1); out.focus(); }
    else if (key === "ArrowRight" || key === "ArrowLeft") { /* Nowhere to go. */ }
    else if (key.length === 1 && !event.ctrlKey && !event.metaKey && !event.altKey && (key !== " " || typing)) {
      typed = typing ? typed + key : key;
      quiet = event.timeStamp;
      rows[typedRow(rows.map((r) => r.querySelector(".name")?.textContent ?? ""), typed, at)]?.focus();
    } else return;
    event.preventDefault();
    event.stopPropagation();
  }
</script>

{#snippet mark(icon?: IconOf)}{#if icon && (icon.emoji || icon.symbol || icon.image)}<i class="space"><SpaceIcon {icon} size={13} picture={16} /></i>{/if}{/snippet}
<!-- [GroupColorSwatches] a click on its own colour takes it off; the ring after them is for one that isn't there. -->
{#snippet swatches(c: NonNullable<Exclude<MenuItem, "line">["colours"]>, depth: number)}
  <div class="colours" role="group" onpointerenter={(e) => over(e, depth)} aria-label={t("Color")}>
    {#each c.swatches as s (s.id)}<button class={["swatch", { ringed: s.id === c.drawn, removes: s.id === c.drawn && c.own }]} role="menuitemradio" aria-checked={s.id === c.drawn} aria-label={s.id.startsWith("#") ? t("Custom color %@", s.id) : s.id.replace(/^./, (a) => a.toUpperCase())}
      onclick={() => paint(c.id, s.id)}><i style:background={s.css}></i></button>{/each}
    <button class="swatch wheel" role="menuitem" title={t("Custom Color")} aria-label={t("Custom Color")} onclick={() => custom({ id: c.id, act: "colour", value: c.drawn })}><i></i></button>
  </div>
{/snippet}
{#snippet rows(list: MenuItem[], depth: number)}
  <!-- NSMenu's ✓ are in a column of their own before the names, which is there with the first of them. -->
  {const ticks = $derived(list.some((i) => i !== "line" && i.on))}
  <div class={["rows", { ticks }]} role="presentation" onscroll={() => (open = open.slice(0, depth))}>
  {#each list as told}
    {const item = $derived(shownOf(told))}
    {#if item === "line"}<hr />
    {:else if item.under}
      <div class="sub" role="presentation" onpointerenter={(e) => over(e, depth, item)}>
        <button role="menuitem" aria-haspopup="menu" aria-expanded={open[depth] === item} title={item.tip} onclick={() => (open = [...open.slice(0, depth), item])}>{#if item.mark}<PluginMark plugin={item.mark} size={16} />{/if}{@render face(item)}<span class="name">{item.title}</span><span class="turn"><Icon name="chevron" size={11} line={1.6} /></span></button>
        {#if open[depth] === item}<div class={["menu", "under", { glass: blurs }]} role="menu" tabindex="-1" onpointerenter={() => { clearTimeout(waiting); wants = undefined; }} {@attach beside} {@attach blur}>{@render rows(item.under, depth + 1)}</div>{/if}
      </div>
    {:else if item.note}<p onpointerenter={(e) => over(e, depth)}>{item.title}</p>
    {:else if item.colours}{@render swatches(item.colours, depth)}
    {:else if item.colour}<button class="dotted" role="menuitem" onpointerenter={(e) => over(e, depth, item)} onclick={() => custom(item.colour!)}><span class="name">{item.title}</span></button>
    {:else}<button style:padding-left={item.depth ? `calc(${9 + item.depth * 16}px + var(--tick))` : undefined} class={{ indent: item.indent }} role="menuitem" disabled={item.off} title={item.tip} onpointerenter={(e) => over(e, depth, item)} onclick={(e) => choose(item, e.currentTarget)}>{@render face(item)}<span class="name">{item.title}</span>{#if item.on}<span class="on">✓</span>{/if}{#if item.keys}<span class="keys">{item.keys}</span>{/if}</button>{/if}
  {/each}
  </div>
{/snippet}
{#snippet face(item: Item)}{#if item.layout}<svg class="layout" width="20" height="14" viewBox="0 0 20 14" aria-hidden="true"><path fill="currentColor" fill-rule="evenodd" d={picturePath(item.layout)} /></svg>{/if}{#if item.dot !== undefined}<i class={["dot", { ringed: !item.disc }]} style:background={item.dot || undefined}></i>{/if}{#if item.page}<i class="space"><Favicon url={item.page} /></i>{:else if item.glyph}<i class="space"><Icon name={item.glyph} size={14} /></i>{/if}{@render mark(item.space)}{/snippet}

<svelte:window onkeydowncapture={held} onkeyupcapture={held} onblur={() => (alt = false)} onpointermove={(e) => { if (!gone && alt !== e.altKey) alt = e.altKey; }} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }} oncontextmenu={(e) => { e.preventDefault(); if (e.target === e.currentTarget) close(); }}>
  <div class={["menu", { glass: blurs }]} role="menu" tabindex="-1" bind:this={top} {@attach fit} {@attach blur} out:leave|global onkeydown={step} onpointermove={move} onpointerleave={off}>
    {@render rows(items, 0)}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .menu { --fill: light-dark(rgb(246 246 246), rgb(40 40 42)); --blue: light-dark(#2f7cf6, #2f6fe0); position: fixed; min-width: 190px; border-radius: 10px; outline: 0; isolation: isolate; color: light-dark(#1c1c1e, #ececec); font-size: 13px;
          background: var(--fill); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  /* macOS's menu material, about: what is behind shows as a tint, and the names stay easy to read over black and over white (small-looks.test.ts). On a layer of its own: a menu that blurs would hold its submenus in. */
  .glass { --fill: none; }
  .glass::before { content: ""; position: absolute; inset: 0; z-index: -1; border-radius: inherit; background: light-dark(rgb(246 246 246 / 0.9), rgb(40 40 42 / 0.9)); backdrop-filter: blur(30px) saturate(1.8); }
  @media (prefers-reduced-transparency: reduce) { .glass::before { background: light-dark(rgb(246 246 246), rgb(40 40 42)); } }
  /* A window too short for it: it scrolls, as at the screen's end. */
  .rows { --tick: 0px; max-height: calc(100vh - 12px); box-sizing: border-box; padding: 5px; overflow-y: auto; scrollbar-width: none; }
  button { display: flex; align-items: center; width: 100%; height: 24px; padding: 0 9px 0 calc(9px + var(--tick)); border-radius: 5px; white-space: nowrap; }
  .name { flex: 1; }
  .rows.ticks { --tick: 15px; }
  /* SidebarMenus.containerDot: a disc of 9 in a square of 12. */
  .dot { flex: none; width: 9px; height: 9px; margin: 0 7.5px 0 1.5px; border-radius: 50%; }
  button > :global(.plugin) { margin-right: 6px; }
  /* [SpaceMenuIcon] a 16 pt square. */
  .space { display: grid; place-items: center; flex: none; width: 16px; height: 16px; margin-right: 6px; font-style: normal; }
  /* [TileColor.swatch] */
  .dot.ringed { box-sizing: border-box; width: 12px; height: 12px; margin-right: 8px; border: 1px solid light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); border-radius: 50%; }
  /* Under names with a dot before them. */
  .dotted { padding-left: calc(29px + var(--tick)); }
  .layout { flex: none; margin-right: 6px; }
  .indent { padding-left: calc(25px + var(--tick)); }
  /* Read after the name, drawn before it. */
  .on { order: -1; flex: none; width: var(--tick); margin-left: calc(-1 * var(--tick)); }
  .keys { flex: none; padding-left: 28px; opacity: 0.66; }
  p { max-width: 320px; margin: 0; padding: 4px 9px 4px calc(9px + var(--tick)); font-size: 11px; font-weight: 600; opacity: 0.5; }
  .turn { rotate: -90deg; margin-left: 18px; opacity: 0.7; }
  /* One row is lit, the pointer's or the keys', and those the open submenus hang from. */
  button:focus:not(:disabled), button[aria-expanded="true"], button:global(.chosen) { background: var(--blue); color: #fff; outline: 0; }
  button:global(.chosen) { animation: blink 75ms step-end; }
  @keyframes blink { from { background: none; color: inherit; } 55% { background: var(--blue); color: #fff; } }
  button:disabled { opacity: 0.4; }
  .colours { display: flex; padding: 4px 5px; }
  button.swatch, .swatch { position: relative; display: grid; place-items: center; width: 26px; height: 26px; padding: 0; border-radius: 50%; }
  .swatch i { width: 18px; height: 18px; border-radius: 50%; box-shadow: inset 0 0 0 1px light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.15)); }
  .colours .swatch:focus { background: none; }
  .swatch:focus-visible i { outline: 1px solid; outline-offset: 1px; }
  .swatch.ringed::before { content: ""; position: absolute; inset: 0; border: 2px solid var(--blue); border-radius: 50%; box-sizing: border-box; width: 26px; height: 26px; }
  .swatch.removes:hover i { background-image: linear-gradient(45deg, transparent calc(50% - 0.75px), #fff 0 calc(50% + 0.75px), transparent 0), linear-gradient(-45deg, transparent calc(50% - 0.75px), #fff 0 calc(50% + 0.75px), transparent 0); background-size: 5px 5px; background-position: center; background-repeat: no-repeat; }
  .wheel i { background: conic-gradient(from 90deg, #f33, #fc3, #3c5, #3cc, #36f, #c3f, #f33); mask: radial-gradient(circle, transparent 5.5px, #000 6px); }
  hr { height: 1px; margin: 5px 9px; border: 0; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.13)); }
</style>
