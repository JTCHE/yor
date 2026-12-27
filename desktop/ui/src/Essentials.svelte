<!-- Help ▸ Essential Keyboard Shortcuts (EssentialShortcutsWindow.swift), 475 × 462 at the top right; here over the window, not one of its own: its ground moves it there. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, ShellState } from "./host";
  import { settle, unsettle } from "./sheets";

  let { rows, send }: { rows: NonNullable<ShellState["essentials"]>; send: (c: Command) => void } = $props();
  const close = () => send({ do: "essentials" });
  const focus = (node: HTMLElement): void => { node.focus(); };
  /** [isMovableByWindowBackground] As far as the window goes. */
  let moved = $state.raw({ x: 0, y: 0 });
  function carry(e: PointerEvent) {
    const panel = e.currentTarget as HTMLElement;
    if (e.button || (e.target as Element).closest("button")) return;
    const at = panel.getBoundingClientRect(), from = moved, x = e.clientX, y = e.clientY;
    panel.setPointerCapture?.(e.pointerId);
    const within = (by: number, least: number, most: number) => Math.min(Math.max(by, least), Math.max(least, most));
    const go = (e: PointerEvent) => { moved = { x: from.x + within(e.clientX - x, -at.left, innerWidth - at.right), y: from.y + within(e.clientY - y, -at.top, innerHeight - at.bottom) }; };
    const end = () => { panel.removeEventListener("pointermove", go); panel.removeEventListener("pointerup", end); panel.removeEventListener("pointercancel", end); };
    panel.addEventListener("pointermove", go);
    panel.addEventListener("pointerup", end);
    panel.addEventListener("pointercancel", end);
  }
</script>

<div class="panel" role="dialog" aria-label={t("Essential Keyboard Shortcuts")} tabindex="-1" style:translate="{moved.x}px {moved.y}px" in:settle out:unsettle {@attach focus} onpointerdown={carry} onkeydown={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }}>
  <button class="close" aria-label={t("Close")} title={t("Close")} onclick={close}><svg width="10" height="10" viewBox="0 0 10 10" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" aria-hidden="true"><path d="m1 1 8 8M9 1 1 9" /></svg></button>
  <header><h2>{t("Essential Keyboard Shortcuts")}</h2>
    <button class="all" onclick={() => send({ do: "essentials", title: "all" })}>{t("View All")} <svg width="10" height="10" viewBox="0 0 10 10" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1.5 8.5l7-7M3 1.5h5.5V7" /></svg></button></header>
  {#each rows as row (row.title)}
    <div class="row"><span><b>{row.title}</b><small>{row.detail}</small></span>
      <i>{#each row.keys as key}<kbd class={{ long: key.length > 1 }}><u>{key.length > 1 ? key.toUpperCase() : key}</u></kbd>{/each}</i></div>
  {/each}
</div>

<style>
  .panel { position: absolute; right: 10px; top: 42px; z-index: 6; box-sizing: border-box; width: min(475px, 100% - 20px); height: 462px; padding: 0 30px; border-radius: 10px; outline: 0; overflow: hidden; color: #fff; background: #161c2f;
    box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px rgb(255 255 255 / 0.2); }
  .close { position: absolute; right: 10px; top: 10px; display: grid; place-items: center; width: 22px; height: 22px; border-radius: 6px; color: rgb(255 255 255 / 0.62); }
  .close:hover { background: rgb(255 255 255 / 0.1); }
  header { display: flex; align-items: center; justify-content: space-between; gap: 8px; height: 68.5px; padding: 37.5px 0 3px; }
  h2 { margin: 0; font-size: 20.5px; font-weight: 800; letter-spacing: -0.3px; white-space: nowrap; }
  .all { display: flex; align-items: center; justify-content: center; gap: 8px; width: 96px; height: 28px; flex: none; border-radius: 6px; font-size: 14px; color: rgb(255 255 255 / 0.92); background: #282d3f; box-shadow: inset 0 0 0 1px rgb(255 255 255 / 0.1); }
  .all:hover { background: rgb(40 45 63 / 0.8); }
  .row { display: flex; align-items: center; gap: 12px; height: 72px; }
  .row + .row { border-top: 1px solid #212739; }
  span { flex: 1; min-width: 0; }
  b { display: block; font-size: 15px; font-weight: 400; }
  small { display: block; margin-top: 2.5px; font-size: 12px; color: rgb(255 255 255 / 0.62); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  i { display: flex; gap: 3px; font-style: normal; }
  /* [KeyCap]: a light blue face in a blue rim, on a darker blue lip. */
  kbd { box-sizing: border-box; min-width: 28px; height: 29px; padding-bottom: 3px; border-radius: 6px; background: #2b60c4; }
  .long { min-width: 34px; }
  u { display: grid; place-items: center; box-sizing: border-box; height: 26px; padding: 0 5px; border: 1.5px solid #2f6fe8; border-radius: 6px; text-decoration: none; font: 700 15px ui-rounded, var(--font); color: #2f6fe8;
    background: linear-gradient(#eef3fb, #cfddf5); box-shadow: inset 0 0 0 0.75px rgb(255 255 255 / 0.7); }
  .long u { font-size: 10.5px; }
</style>
