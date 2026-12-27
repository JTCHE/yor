<!-- A Little Window (LittleToolbarView, LittleSpacesPopup, LittleExtensionsPopup, LittleDownloadCardPanel): its strip, and
     its page under it. Sizes are CraCore's (little.json, written by DesktopLittle.json); `card` is Ctrl+Alt+N's, only the
     command bar. -->
<script lang="ts">
  import { halves, t } from "./l10n";
  import type { Attachment } from "svelte/attachments";
  import Badge from "./DownloadBadge.svelte";
  import Easel from "./Easel.svelte";
  import type { Command, EaselState, LittleState, ShellState, Space } from "./host";
  import Hang from "./Hang.svelte";
  import Icon from "./Icon.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  import Lights from "./Lights.svelte";
  import LockedSpace from "./LockedSpace.svelte";
  import { captionsWidth } from "./captions.svelte";
  import look from "./little.json";
  import type { MenuItem } from "./menus";

  let { little, easel, locked, caption, back, bar, line = 0, float, page = $bindable(), cover, send, open }: {
    little: LittleState; /** In place of a page. */ easel?: EaselState; /** The space it came from, while that is locked: where the desktop couldn't hide the window. */ locked?: Space; /** Windows' buttons, at the right, not the Mac's circles. */ caption: boolean; back: boolean; /** The command bar is up. */ bar: boolean; /** The room of a line over the page (Agents.svelte). */ line?: number; /** Its strip's, when it hides until it is needed. */ float?: ShellState["floatBar"]; page?: HTMLElement;
    cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  const act = (title: string, url?: string) => send({ do: "little", title, ...(url ? { url } : {}) });
  const tones = $derived(little.tones);
  const colours = $derived(Object.entries(little.tones).filter(([k]) => k !== "light").map(([k, v]) => `--${k}: ${v}`).join("; "));
  /** Without the circles the strip starts as far in as it ends. */
  const shift = $derived(caption ? look.back - look.right : 0);
  const pillLeft = $derived(back ? look.pillLeftBack - shift : caption ? look.right : look.pillLeft);
  const right = $derived(caption ? captionsWidth() : 0);

  /** Arc's tip under a control, after 0.4 s. */
  let tip = $state<{ text: string; keys?: string; x: number; end?: boolean }>();
  let waiting: ReturnType<typeof setTimeout> | undefined;
  const unhover = () => { clearTimeout(waiting); tip = undefined; };
  function hover(event: PointerEvent, text: string, keys?: string, end?: boolean) {
    unhover();
    const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
    waiting = setTimeout(() => { if (!little.menu && !bar) tip = { text, keys, x: box.x + box.width / 2, end }; }, 400);
  }
  $effect(() => { if (bar || little.menu || little.extensionsOpen) unhover(); });
  $effect(() => unhover);

  /** The profile's chip [LittleProfileChip]: the address is clear of it on both sides. */
  let chipWidth = $state(0);
  const clear = $derived(Math.max(80, chipWidth ? 4 + chipWidth + 8 : 80));
  function pickProfile(event: MouseEvent) {
    event.stopPropagation();
    const box = (event.currentTarget as HTMLElement).getBoundingClientRect();
    open(little.profiles!.map((p) => ({ title: p.name, on: p.on, run: { do: "little", title: "profile", ...(p.id ? { url: p.id } : {}) } })), box.x, box.bottom + 4);
  }

  /** Two fingers across the strip [LittleBarSwipe]; the shell has their travel. */
  let fingers = false;
  export function wheeled(what: { phase: "began" | "ended"; touch: boolean }) {
    if (what.phase === "began" ? !what.touch : !fingers) return;
    fingers = what.phase === "began";
    act(fingers ? "swipeBegan" : "swipeEnded");
  }

  let asked = $state("");
  let selected = $state(0);
  let list = $state<HTMLElement>();
  const rows = $derived((little.menu ?? []).filter((r) => r.title.toLowerCase().includes(asked.trim().toLowerCase())));
  $effect(() => { if (little.menu) return () => { asked = ""; selected = 0; }; });
  $effect(() => { list?.children[selected]?.scrollIntoView?.({ block: "nearest" }); });
  function step(event: KeyboardEvent, count: number, pick: (n: number) => void) {
    const by = { ArrowDown: 1, ArrowUp: -1 }[event.key];
    if (by && count) selected = (selected + by + count) % count;
    else if (event.key === "Enter" && count) pick(selected);
    else if (event.key === "Escape") act("closeMenus");
    else return;
    event.preventDefault();
    event.stopPropagation();
  }
  const focus = (node: HTMLElement): void => { node.focus(); };

  let puzzle = $state<HTMLElement>();
  /** The popover centred under its button, within the window; its arrow under the button's middle [LittleExtensionsMenu.frame]. */
  const popover = $derived.by(() => {
    if (!little.extensionsOpen || !puzzle) return undefined;
    const r = puzzle.getBoundingClientRect(), middle = r.x + r.width / 2, x = Math.min(Math.max(middle - look.extWidth / 2, 0), Math.max(innerWidth - look.extWidth, 0));
    const edge = look.extCorner + look.extArrow;
    return { x, arrow: Math.min(Math.max(middle - x, edge), look.extWidth - edge) };
  });
  $effect(() => { if (little.extensionsOpen) selected = 0; });
  const down = $derived(little.download);
  let wide = $state(1400), tall = $state(900);
  const roomy = $derived(Math.min(look.downWidth, wide - 2 * look.edge - 2 * look.downInset) >= look.downMin && tall - look.bar >= look.downHeight + 2 * look.downInset);
</script>

<svelte:window bind:innerWidth={wide} bind:innerHeight={tall} />

<div class={["little", { card: little.card, light: tones.light }]} style={colours}>
  {#snippet strip()}
    <header data-drag onwheel={(e) => { if (fingers) send({ do: "little", title: "swipe", x: -e.deltaX, y: -e.deltaY }); }} style:height="{look.bar}px" style:padding-right={right ? `${right + look.right}px` : undefined}>
      {#if !caption}<div class="lights"><Lights {send} /></div>{/if}
      {#if back}<button class="icon back" data-control style:left="{look.back - shift}px" aria-label={t("Go Back")} onpointerenter={(e) => hover(e, t("Go Back"), little.backKeys)} onpointerleave={unhover}
        onclick={() => act("goBack")}><svg width="6" height="10" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5.200 0.800 0.900 5l4.300 4.200" /></svg></button>{/if}
      <div class="pill" data-control style:margin-left="{pillLeft}px" title={little.url} role="presentation" onclick={() => act("editURL")}>
        {#snippet padlock()}<svg width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" role="img" aria-label={t("Not secure")}><rect x="1.500" y="6.300" width="8" height="6" rx="1.300" /><path d="M7.500 6.200V4a2.300 2.300 0 0 1 4.600 0v1.300" /></svg>{/snippet}
        {#if little.profile}
          <button class="chip" bind:offsetWidth={chipWidth} aria-label={t("Change Profile")} aria-haspopup="menu" onclick={pickProfile}><svg width="14" height="14" viewBox="0 0 14 14" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" aria-hidden="true"><circle cx="7" cy="7" r="5.900" /><path d="M5 5.300v.6M9 5.300v.6M4.500 8.400a2.900 2.900 0 0 0 5 0" /></svg><b>{little.profile}</b><Icon name="chevron" size={8} line={2.2} /></button>
        {:else}<span class={["search", { insecure: little.insecure }]}>{#if little.insecure}{@render padlock()}{:else}<Icon name="search" size={15} line={1.6} />{/if}</span>{/if}
        <button class="address" style:left="{clear}px" style:right="{clear}px" aria-label={t("Edit address")}>{#if little.profile && little.insecure}<i class="lock">{@render padlock()}</i>{/if}{little.host ?? little.url}</button>
        {#if little.extensions.length}<button class={["icon", { on: little.extensionsOpen }]} data-sites bind:this={puzzle} aria-label={t("Extensions")} aria-expanded={little.extensionsOpen}
          onpointerenter={(e) => hover(e, t("Extensions"))} onpointerleave={unhover} onclick={(e) => { e.stopPropagation(); act("extensions"); }}><Icon name="puzzle" size={16} line={1.4} /></button>{/if}
        <button class="icon link" aria-label={t("Copy URL")} onpointerenter={(e) => hover(e, t("Copy URL"), little.copyKeys)} onpointerleave={unhover} onclick={(e) => { e.stopPropagation(); act("copyURL"); }}><Icon name="link" size={16} line={1.5} /></button>
      </div>
      <div class="open" data-control>
        <button class="in" title={t("Open this page in %@ as a tab", little.space) + (little.keys ? ` (${little.keys})` : "")} onclick={() => little.url && act("open")}><span>{halves("Open in %@")[0]}<b>{little.space}</b>{halves("Open in %@")[1]}</span>{#if little.keys}<kbd>{little.keys}</kbd>{/if}</button>
        {#if little.chevron}<button class="more" style:width="{look.chevron}px" aria-label={t("More Spaces")} aria-expanded={!!little.menu} onpointerenter={(e) => hover(e, t("More Spaces"), undefined, true)} onpointerleave={unhover}
          onclick={() => act("menu")}><span class={{ up: little.menu }}><Icon name="chevron" size={12} line={2} /></span></button>{/if}
      </div>
    </header>
  {/snippet}
  {#if !little.card && !little.floats}{@render strip()}{/if}
  <main class={{ whole: little.floats }} style:margin-top={line ? `${line}px` : undefined} bind:this={page}>{#if little.floats}<Hang bar={float} height={look.bar} {cover} {send}>{@render strip()}</Hang>{/if}{#if easel}<Easel {easel} over {send} {open} />{/if}{#if locked}<LockedSpace space={locked} page {send} />{/if}</main>

  {#if tip}<div class={["tip", { end: tip.end }]} role="tooltip" style:left={tip.end ? undefined : `${tip.x}px`} style:right={tip.end ? `${look.right + right}px` : undefined} {@attach cover(tip)}>{tip.text}{#if tip.keys}<span>{#each tip.keys.split("+") as key}<kbd>{key}</kbd>{/each}</span>{/if}</div>{/if}

  {#if little.menu || little.extensionsOpen}<div class="veil" role="presentation" onpointerdown={() => act("closeMenus")}></div>{/if}
  {#if little.menu}
    <div class="menu" role="dialog" aria-label={t("Open in")} style:width="{look.menuWidth}px" style:top="{look.menuTop}px" style:right="{look.menuRight + right}px" style:border-radius="{look.menuCorner}px">
      <div class="head" style:height="{look.menuHeader}px">
        <span class="glass"><Icon name="search" size={13} line={1.4} /></span>
        <input {@attach focus} bind:value={asked} oninput={() => (selected = 0)} placeholder={t("Search Spaces...")} aria-label={t("Search Spaces")} spellcheck="false" autocomplete="off" style:left="{look.menuTextX}px"
          onkeydown={(e) => step(e, rows.length, (n) => act("openIn", rows[n]!.id))} />
        <i></i><button aria-label={t("Close")} onclick={() => act("closeMenus")}><Icon name="chevron" size={13} line={1.8} /></button>
      </div>
      {#if rows.length}
        <div class="spaces" role="listbox" aria-label={t("Spaces")} bind:this={list} style:max-height="{look.menuList}px">
          {#each rows as row, i (row.id)}
            <button role="option" aria-selected={i === selected} class={{ selected: i === selected }} style:height="{look.menuRow}px" style:padding-left="{look.menuTileX}px" onpointermove={() => (selected = i)} onclick={() => act("openIn", row.id)}>
              <span class="tile" style:width="{look.menuTile}px" style:height="{look.menuTile}px" style:border-radius="{look.menuTileRadius}px" style:background={row.fill} style:color={row.ink}>{#if row.image || row.symbol}<SpaceIcon icon={row} size={11} />{:else}{row.emoji}{/if}</span><span class="name">{row.title}</span></button>
          {/each}
        </div>
      {:else}<p style:height="{look.menuNone}px">{t("No results")}</p>{/if}
    </div>
  {/if}
  {#if popover}
    <div class="extensions" role="menu" tabindex="-1" aria-label={t("Extensions")} {@attach focus} style:left="{popover.x}px" style:top="{look.bar + look.extGap + look.extArrow}px" style:width="{look.extWidth}px"
      onkeydown={(e) => step(e, little.extensions.length, (n) => send({ do: "extensionAct", title: "run", url: little.extensions[n]!.id }))}>
      <svg width={look.extArrow * 2} height={look.extArrow + 0.5} viewBox="0 0 {look.extArrow * 2} {look.extArrow + 0.5}" style:left="{popover.arrow - look.extArrow}px" style:top="{-look.extArrow}px" aria-hidden="true"><path d="M0 {look.extArrow + 0.5}L{look.extArrow} 0L{look.extArrow * 2} {look.extArrow + 0.5}Z" fill="currentColor" /></svg>
      <div class="list" bind:this={list} style:max-height="{look.extList}px">
        {#each little.extensions as it, i (it.id)}
          <button role="menuitem" class={{ selected: i === selected }} style:height="{look.extRow}px" onpointermove={() => (selected = i)} onclick={() => send({ do: "extensionAct", title: "run", url: it.id })}>
            <span class="art">{#if it.icon}<img src="data:image/png;base64,{it.icon}" alt="" />{:else}<Icon name="puzzle" size={18} />{/if}</span><span class="name">{it.name}</span></button>
        {/each}
      </div>
    </div>
  {/if}

  {#if down && roomy}
    <div class="down" role="group" aria-label={down.name} style:left="{look.edge + look.downInset}px" style:bottom="{look.edge + look.downInset}px" style:width="min({look.downWidth}px, 100vw - {2 * (look.edge + look.downInset)}px)"
      style:height="{look.downHeight}px" style:border-radius="{look.downCorner}px" {@attach cover(wide, tall)}>
      <span class="picture"><Badge progress={down.progress ?? 0} size={look.downBadge} /></span><span class="name">{down.name}</span><span class="line">{down.line}</span>
      <button aria-label={t("Cancel Download")} onclick={() => send({ do: "downloadAct", title: "cancel", url: down.id })}><Icon name="close" size={14} line={1.7} /></button>
    </div>
  {/if}
</div>

<style>
  .little { position: absolute; inset: 0; display: flex; flex-direction: column; }
  /* [LittlePalette] Behind a bar that shrank to its rows. */
  .card { background: linear-gradient(135deg, #0d0b1b, #1c0a20); }
  .card.light { background: linear-gradient(135deg, var(--left), var(--right)); }
  header { position: relative; flex: none; display: flex; gap: 10px; padding: 8px 7px 8px 0; background: linear-gradient(90deg, var(--left), var(--right)); }
  .lights { position: absolute; left: 0; top: 0; height: 46px; display: flex; align-items: center; }
  .icon { flex: none; display: grid; place-items: center; width: 26px; height: 26px; border-radius: 6px; color: var(--icon); }
  .icon:hover, .icon.on { color: var(--iconHot); background: var(--iconHover); }
  .back { position: absolute; top: 8px; width: 30px; height: 30px; }
  .pill { position: relative; flex: 1; min-width: 0; display: flex; align-items: center; justify-content: flex-end; gap: 5px; height: 30px; padding-right: 2px; border-radius: 8px; background: var(--pill); }
  .pill:hover { background: var(--pillHover); }
  .pill:has(.icon:hover), .pill:has(.chip:hover) { background: var(--pill); }
  .search { position: absolute; left: 0; top: 0; display: grid; place-items: center; width: 34px; height: 30px; color: var(--icon); }
  .search.insecure { left: 4px; top: 4px; width: 22px; height: 22px; border-radius: 5px; color: var(--padlock); background: var(--padlockTile); }
  .chip { position: absolute; left: 4px; top: 4px; display: flex; align-items: center; height: 22px; padding: 0 6px; border-radius: 11px; font-size: 11px; color: var(--text); background: var(--chip); }
  .chip:hover { color: var(--iconHot); background: var(--chipHover); }
  .chip b { margin: 0 4px 0 3px; font-weight: 500; white-space: nowrap; }
  .lock { display: inline-block; margin-right: 4px; vertical-align: -2px; color: var(--padlock); }
  .address { position: absolute; height: 30px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; text-align: center; font-size: 13px; color: var(--text); }
  .open { flex: none; display: flex; height: 30px; overflow: hidden; border: 1px solid var(--buttonBorder); border-radius: 7px; background: var(--button); }
  .in { display: flex; align-items: center; gap: 6px; padding: 0 7px 0 9px; white-space: nowrap; font-size: 13px; font-weight: 500; color: var(--label); }
  .in span { max-width: 260px; overflow: hidden; text-overflow: ellipsis; }
  .in b { font-weight: 700; color: var(--spaceName); }
  .in:hover, .more:hover { background: var(--buttonHover); }
  .in kbd { height: 16px; padding: 0 5px; border-radius: 4px; font: 500 11px/16px var(--font); color: var(--badgeText); background: var(--badge); }
  .more { display: grid; place-items: center; border-left: 1px solid var(--buttonBorder); color: var(--label); }
  .more span { display: grid; }
  .up { rotate: 180deg; }
  /* The window's light rim round the page. */
  main { flex: 1; min-height: 0; margin: 0 1px 1px; box-shadow: 0 0 0 1px var(--left); }
  main { position: relative; }
  main.whole { margin-top: 1px; }
  .card main { box-shadow: none; }

  .tip { position: absolute; z-index: 3; top: 44px; display: flex; align-items: center; height: 28px; padding: 0 10px; border: 1px solid rgb(34 37 93); border-radius: 10px; translate: -50% 0; white-space: nowrap; font-size: 14px; font-weight: 600; color: rgb(222 223 253); background: rgb(10 13 75); pointer-events: none; }
  .tip.end { translate: none; }
  .tip span { display: flex; gap: 4px; margin: 0 -4px 0 8px; }
  .tip kbd { min-width: 20px; height: 20px; padding: 0 5px; border-radius: 5px; text-align: center; font: 600 12px/20px var(--font); color: rgb(40 46 252); background: rgb(211 212 253); }

  .veil { position: absolute; inset: 0; z-index: 3; }
  .menu { position: absolute; z-index: 4; overflow: hidden; border: 0.5px solid var(--buttonBorder); background: var(--button); box-shadow: 0 2px 10px rgb(0 0 0 / 0.2); }
  .head { position: relative; }
  .glass { position: absolute; left: 16px; top: 0; bottom: 0; display: grid; place-items: center; width: 14px; color: var(--menuGlyph); }
  .head input { position: absolute; top: 0; right: 46px; width: calc(100% - 92px); height: 100%; padding: 0; border: 0; outline: 0; background: none; font: 400 13px var(--font); color: rgb(255 255 255 / 0.9); }
  .light .head input { color: var(--menuTitle); }
  .head input::placeholder { color: var(--menuPlaceholder); opacity: 1; }
  .head i { position: absolute; right: 37px; top: 14px; width: 1px; height: 18px; background: var(--buttonBorder); }
  .head button { position: absolute; right: 14px; top: 15px; display: grid; place-items: center; width: 16px; height: 16px; rotate: 180deg; color: var(--menuGlyph); }
  .spaces, .list { overflow-y: auto; scrollbar-width: none; }
  .spaces button { display: flex; align-items: center; gap: 10px; width: 100%; padding-right: 14px; outline: 0; }
  .spaces .selected { background: var(--buttonHover); }
  .tile { flex: none; display: grid; place-items: center; font-size: 12px; }
  .name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .spaces .name { font-size: 13px; font-weight: 600; color: var(--menuTitle); }
  .menu p { display: grid; place-items: center; margin: 0; font-size: 13px; color: var(--menuGlyph); }

  .extensions { position: absolute; z-index: 4; padding: 8px; border-radius: 12px; outline: 0; background: var(--button); filter: drop-shadow(0 2px 6px rgb(0 0 0 / 0.25)); }
  .extensions svg:first-child { position: absolute; color: var(--button); }
  .list button { display: flex; align-items: center; gap: 7px; width: 100%; padding: 0 8px; border-radius: 8px; font-size: 13px; font-weight: 500; color: #fff; outline: 0; }
  .light .list button { color: var(--menuTitle); }
  .list .selected { background: var(--highlight); }
  .art { flex: none; display: grid; place-items: center; width: 24px; height: 24px; }
  .art img { width: 28px; height: 28px; margin: -2px; max-width: none; }

  .down { position: absolute; z-index: 2; display: grid; grid-template: 17px 15px / 1fr; align-content: center; gap: 3px; padding: 0 34px 0 57px; border: 1px solid rgb(255 255 255 / 0.08); color: rgb(255 255 255 / 0.9); background: rgb(28 28 28 / 0.97); box-shadow: 0 4px 14px rgb(0 0 0 / 0.3); }
  .down .picture { position: absolute; left: 7px; top: 7px; display: grid; place-items: center; width: 40px; height: 40px; }
  .down .name { font-size: 14px; line-height: 17px; }
  .line { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-size: 12px; line-height: 15px; color: rgb(255 255 255 / 0.55); }
  .down button { position: absolute; right: 5px; top: 15px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; opacity: 0; color: rgb(255 255 255 / 0.55); }
  .down:hover button, .down button:focus-visible { opacity: 1; background: rgb(255 255 255 / 0.1); }
</style>
