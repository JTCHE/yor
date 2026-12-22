<!-- Windows' own minimise, maximise and close at the window's top right (CraCore's DesktopWindowButtons): Windows 11's sizes,
     fills and glyphs. On Windows the engine has a button of its own over each (window_buttons.cc), so that the system knows
     them (its snap layouts open from the middle one): it says which one the pointer is on, and presses them itself. -->
<script lang="ts">
  import type { Command, WindowTold } from "./host";
  let { dark, told, send }: { dark: boolean; told: WindowTold; send: (c: Command) => void } = $props();
  const buttons = $derived([
    { name: "minimize", label: "Minimize", does: "minimizeWindow", path: "M0 5.5H10" },
    { name: "maximize", label: told.maximized ? "Restore" : "Maximize", does: "zoomWindow",
      path: told.maximized ? "M2.5 2.5V2A1.5 1.5 0 0 1 4 .5H8A1.5 1.5 0 0 1 9.5 2V6A1.5 1.5 0 0 1 8 7.5H7.5M2 2.5H6A1.5 1.5 0 0 1 7.5 4V8A1.5 1.5 0 0 1 6 9.5H2A1.5 1.5 0 0 1 .5 8V4A1.5 1.5 0 0 1 2 2.5Z"
        : "M2 .5H8A1.5 1.5 0 0 1 9.5 2V8A1.5 1.5 0 0 1 8 9.5H2A1.5 1.5 0 0 1 .5 8V2A1.5 1.5 0 0 1 2 .5Z" },
    { name: "close", label: "Close", does: "closeWindow", path: "M.35 .35 9.65 9.65M9.65 .35 .35 9.65" },
  ] as const);
</script>

<div class={["caption", { dark, away: !told.active }]} data-control>
  {#each buttons as b (b.name)}
    <button class={[b.name, { hovered: told.hovered === b.name, pressed: told.pressed === b.name }]} data-caption={b.name} tabindex="-1" aria-label={b.label} onclick={() => send({ do: b.does })}>
      <svg width="10" height="10" viewBox="0 0 10 10" fill="none" stroke="currentColor" aria-hidden="true"><path d={b.path} /></svg></button>
  {/each}
</div>

<style>
  .caption { --glyph: 0 0 0; --ink: rgb(var(--glyph) / 0.9); position: absolute; z-index: 20; top: 0; right: 0; display: flex; }
  .dark { --glyph: 255 255 255; --ink: rgb(var(--glyph)); }
  .away { --ink: rgb(var(--glyph) / 0.36); }
  button { display: grid; place-items: center; width: var(--captionWidth); height: var(--captionHeight); border-radius: 0; color: var(--ink); }
  button:hover, .hovered { color: rgb(var(--glyph) / 0.9); background: rgb(var(--glyph) / 0.037); }
  .dark button:hover, .dark .hovered { color: #fff; background: rgb(var(--glyph) / 0.06); }
  button:active, .pressed { color: rgb(var(--glyph) / 0.61); background: rgb(var(--glyph) / 0.024); }
  .dark button:active, .dark .pressed { color: rgb(var(--glyph) / 0.79); background: rgb(var(--glyph) / 0.04); }
  .caption .close:hover, .caption .close.hovered { color: #fff; background: #c42b1c; }
  .caption .close:active, .caption .close.pressed { color: rgb(255 255 255 / 0.7); background: rgb(196 43 28 / 0.9); }
</style>
