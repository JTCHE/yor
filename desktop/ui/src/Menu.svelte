<script lang="ts">
  import type { Command, IconOf } from "./host";
  import Favicon from "./Favicon.svelte";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import PluginMark from "./PluginMark.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";
  let { items, x, y, up = false, end = false, send, pick, close }: { items: MenuItem[]; x: number; y: number; up?: boolean; /** `x` is its right edge. */ end?: boolean; send: (c: Command) => void; pick: (icon: { id: string; at: string }) => void; /** `chosen`: by one of its rows. */ close: (chosen?: boolean) => void } = $props();
  /** The open submenus, outermost first. */
  let open = $state.raw<MenuItem[]>([]);
  function fit(node: HTMLElement): void {
    const box = node.getBoundingClientRect();
    node.style.left = `${Math.max(6, Math.min(end ? x - box.width : x, innerWidth - box.width - 6))}px`;
    node.style.top = `${Math.max(6, Math.min(up ? y - box.height : y, innerHeight - box.height - 6))}px`;
    node.focus();
  }
  /** A submenu goes to the other side, or up, where the window ends. */
  function beside(node: HTMLElement): void {
    const box = node.getBoundingClientRect();
    if (box.right > innerWidth - 6 && box.width < node.parentElement!.getBoundingClientRect().left) node.classList.add("left");
    if (box.bottom > innerHeight - 6) node.style.top = `${-5 - Math.min(box.bottom - innerHeight + 6, box.top - 6)}px`;
  }
  function choose(item: Exclude<MenuItem, "line">) { if (item.off || !(item.run || item.icon || item.pick)) return; close(true); item.pick?.(); if (item.run) send(item.run); if (item.icon) pick(item.icon); }
  const step = (event: KeyboardEvent) => {
    if (event.key === "Escape") { event.stopPropagation(); close(); return; }
    if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return;
    event.preventDefault();
    const rows = [...(event.currentTarget as HTMLElement).querySelectorAll<HTMLButtonElement>(":scope > button:not(:disabled), :scope > .sub > button:not(:disabled)")];
    const at = rows.indexOf(document.activeElement as HTMLButtonElement);
    rows[(at + (event.key === "ArrowDown" ? 1 : rows.length - (at < 0 ? 0 : 1))) % rows.length]?.focus();
  };
</script>

{#snippet mark(icon?: IconOf)}{#if icon && (icon.emoji || icon.symbol || icon.image)}<i class="space"><SpaceIcon {icon} size={13} picture={16} /></i>{/if}{/snippet}
{#snippet rows(list: MenuItem[], depth: number)}
  {#each list as item}
    {#if item === "line"}<hr />
    {:else if item.under}
      <div class="sub" role="presentation" onpointerenter={() => (open = [...open.slice(0, depth), item])} onpointerleave={() => (open = open.slice(0, depth))}>
        <button role="menuitem" title={item.tip} onclick={() => (open = [...open.slice(0, depth), item])}>{#if item.mark}<PluginMark plugin={item.mark} size={16} />{/if}<span class="name">{item.title}</span><span class="turn"><Icon name="chevron" size={11} line={1.6} /></span></button>
        {#if open[depth] === item}<div class={["menu", "under", { long: !item.under.some((i) => i !== "line" && i.under) }]} role="menu" {@attach beside}>{@render rows(item.under, depth + 1)}</div>{/if}
      </div>
    {:else if item.note}<p>{item.title}</p>
    {:else}<button class={{ indent: item.indent }} role="menuitem" disabled={item.off} title={item.tip} onclick={() => choose(item)}>{#if item.page}<i class="space"><Favicon url={item.page} /></i>{:else if item.glyph}<i class="space"><Icon name={item.glyph} size={14} /></i>{/if}{@render mark(item.space)}{item.title}{#if item.on}<span class="on">✓</span>{/if}{#if item.keys}<span class="keys">{item.keys}</span>{/if}</button>{/if}
  {/each}
{/snippet}

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }} oncontextmenu={(e) => { e.preventDefault(); if (e.target === e.currentTarget) close(); }}>
  <div class="menu" role="menu" tabindex="-1" {@attach fit} onkeydown={step}>
    {@render rows(items, 0)}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .menu { position: absolute; min-width: 190px; padding: 5px; border-radius: 10px; outline: 0; color: light-dark(#1c1c1e, #ececec); font-size: 13px;
          background: light-dark(rgb(246 246 246 / 0.98), rgb(40 40 42 / 0.98)); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .under { left: calc(100% - 4px); top: -5px; }
  .under:global(.left) { left: auto; right: calc(100% - 4px); }
  .long { max-height: calc(100vh - 12px); box-sizing: border-box; overflow-y: auto; }
  .sub { position: relative; }
  button { display: flex; align-items: center; width: 100%; height: 24px; padding: 0 9px; border-radius: 5px; white-space: nowrap; }
  .name { flex: 1; }
  button > :global(.plugin) { margin-right: 6px; }
  /* [SpaceMenuIcon] a 16 pt square. */
  .space { display: grid; place-items: center; flex: none; width: 16px; height: 16px; margin-right: 6px; font-style: normal; }
  .indent { padding-left: 25px; }
  .on { margin-left: auto; padding-left: 18px; }
  .keys { margin-left: auto; padding-left: 28px; opacity: 0.55; }
  p { max-width: 320px; margin: 0; padding: 4px 9px; font-size: 11px; font-weight: 600; opacity: 0.5; }
  .turn { rotate: -90deg; margin-left: 18px; opacity: 0.7; }
  button:hover:not(:disabled), button:focus-visible { background: light-dark(#2f7cf6, #2f6fe0); color: #fff; outline: 0; }
  button:disabled { opacity: 0.4; }
  hr { height: 1px; margin: 5px 9px; border: 0; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.13)); }
</style>
