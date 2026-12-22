<script lang="ts">
  import type { Command, IconOf } from "./host";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import SpaceIcon from "./SpaceIcon.svelte";
  let { items, x, y, up = false, send, pick, close }: { items: MenuItem[]; x: number; y: number; up?: boolean; send: (c: Command) => void; pick: (icon: { id: string; at: string }) => void; close: () => void } = $props();
  let open = $state.raw<MenuItem>();
  function fit(node: HTMLElement): void {
    const box = node.getBoundingClientRect();
    node.style.left = `${Math.max(6, Math.min(x, innerWidth - box.width - 6))}px`;
    node.style.top = `${Math.max(6, Math.min(up ? y - box.height : y, innerHeight - box.height - 6))}px`;
    node.focus();
  }
  function choose(item: Exclude<MenuItem, "line">) { if (item.off || !(item.run || item.icon)) return; close(); if (item.run) send(item.run); if (item.icon) pick(item.icon); }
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

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }} oncontextmenu={(e) => { e.preventDefault(); if (e.target === e.currentTarget) close(); }}>
  <div class="menu" role="menu" tabindex="-1" {@attach fit} onkeydown={step}>
    {#each items as item}
      {#if item === "line"}<hr />
      {:else if item.under}
        <div class="sub" role="presentation" onpointerenter={() => (open = item)} onpointerleave={() => (open = undefined)}>
          <button role="menuitem" title={item.tip} onclick={() => (open = item)}><span>{item.title}</span><span class="turn"><Icon name="chevron" size={11} line={1.6} /></span></button>
          {#if open === item}
            <div class="menu under" role="menu">
              {#each item.under as inner}{#if inner === "line"}<hr />{:else}<button role="menuitem" disabled={inner.off} title={inner.tip} onclick={() => choose(inner)}>{@render mark(inner.space)}{inner.title}{#if inner.on}<span class="on">✓</span>{/if}</button>{/if}{/each}
            </div>
          {/if}
        </div>
      {:else if item.note}<p>{item.title}</p>
      {:else}<button role="menuitem" disabled={item.off} title={item.tip} onclick={() => choose(item)}>{@render mark(item.space)}{item.title}{#if item.on}<span class="on">✓</span>{/if}</button>{/if}
    {/each}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .menu { position: absolute; min-width: 190px; padding: 5px; border-radius: 10px; outline: 0; color: light-dark(#1c1c1e, #ececec); font-size: 13px;
          background: light-dark(rgb(246 246 246 / 0.98), rgb(40 40 42 / 0.98)); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .under { left: calc(100% - 4px); top: -5px; }
  .sub { position: relative; }
  button { display: flex; align-items: center; width: 100%; height: 24px; padding: 0 9px; border-radius: 5px; white-space: nowrap; }
  button span:first-child { flex: 1; }
  /* [SpaceMenuIcon] a 16 pt square. */
  .space { display: grid; place-items: center; flex: none; width: 16px; height: 16px; margin-right: 6px; font-style: normal; }
  .on { margin-left: auto; padding-left: 18px; }
  p { margin: 0; padding: 4px 9px; font-size: 11px; font-weight: 600; opacity: 0.5; }
  .turn { rotate: -90deg; margin-left: 18px; opacity: 0.7; }
  button:hover:not(:disabled), button:focus-visible { background: light-dark(#2f7cf6, #2f6fe0); color: #fff; outline: 0; }
  button:disabled { opacity: 0.4; }
  hr { height: 1px; margin: 5px 9px; border: 0; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.13)); }
</style>
