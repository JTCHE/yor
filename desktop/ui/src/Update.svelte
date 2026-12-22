<!-- The updater's window (UpdaterWindow.swift), over Cra's: its sizes and words, which come from the shell (CraCore's DesktopUpdate.window). -->
<script lang="ts">
  import { t } from "./l10n";
  import icon from "../../../resources/app-icons/original.png?url";
  import type { Command, UpdateState } from "./host";
  let { update, send }: { update: UpdateState; send: (c: Command) => void } = $props();
  const act = (title: string) => send({ do: "update", title });
  const focus = (node: HTMLElement): void => node.focus();
  function key(event: KeyboardEvent) {
    if (event.isComposing || event.ctrlKey || event.altKey || event.shiftKey || event.metaKey || (event.key !== "Enter" && event.key !== "Escape")) return;
    // A button the keyboard is on takes its own Return.
    if (event.key === "Enter" && event.target instanceof HTMLButtonElement) return;
    const button = event.key === "Escape" ? update.plain : update.button ?? update.plain;
    event.preventDefault();
    event.stopPropagation();
    if (button) act(button.action);
  }
</script>

<svelte:window onkeydowncapture={key} />
<div class="veil" role="presentation">
  <div class="card" role="dialog" aria-modal="true" aria-label={t("Software Update")} tabindex="-1" {@attach focus}>
    <div class="controls">
      <img src={icon} alt="" />
      <h2>Cra</h2>
      <p class="version">{update.version}</p>
      <p class="status" role="status">{update.status}</p>
      {#if update.progress !== undefined}
        <div class={["bar", { unknown: update.progress < 0 }]} role="progressbar" aria-label={update.status} aria-valuenow={update.progress < 0 ? undefined : Math.round(update.progress * 100)}><i style:width={update.progress < 0 ? undefined : `${update.progress * 100}%`}></i></div>
        {#if update.label}<p class="label">{update.label}</p>{/if}
      {/if}
      {#if update.button}<button class="main" onclick={() => act(update.button!.action)}>{update.button.title}</button>{/if}
      {#if update.plain}<button class={update.button ? "plain" : "main"} onclick={() => act(update.plain!.action)}>{update.plain.title}</button>{/if}
    </div>
    {#if update.notes}
      <section aria-label={t("Release notes")}>
        <h3>{t("New Version Available")}</h3>
        <div class="notes">
          {#if update.notes.length}<ul>{#each update.notes as note, i (i)}<li>{note}</li>{/each}</ul>{:else}{t("Release notes are unavailable.")}{/if}
          <button class="link" onclick={() => act("page")}>{t("Full Release Notes")}</button>
        </div>
      </section>
    {/if}
  </div>
</div>

<style>
  .veil { --quiet: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.5)); --face: light-dark(#fff, #000); position: absolute; inset: 0; z-index: 11; display: grid; place-items: center; background: light-dark(rgb(0 0 0 / 0.2), rgb(0 0 0 / 0.4)); animation: veil 0.2s ease-out; }
  .card { display: flex; max-width: 100vw; border-radius: 12px; outline: 0; color: light-dark(#000, #fff); background: light-dark(#ececec, #282828); box-shadow: 0 16px 60px rgb(0 0 0 / 0.4), 0 0 0 0.5px rgb(0 0 0 / 0.2); animation: drop 0.2s ease-out; }
  @keyframes veil { from { opacity: 0; } }
  @keyframes drop { from { opacity: 0; transform: translateY(-8px); } }
  .controls { display: flex; flex-direction: column; align-items: center; box-sizing: border-box; width: 270px; padding: 53px 0 38px; }
  img { width: 64px; height: 64px; margin: 10px; }
  h2 { margin: 10px 0 0; font-size: 24px; line-height: 30px; font-weight: 700; }
  p { margin: 0; color: var(--quiet); text-align: center; }
  .version { margin-top: -2px; font-size: 11px; line-height: 16px; }
  .status { width: 208px; min-height: 18px; margin: 18px 0 10px; font-size: 13px; line-height: 16px; }
  .label { margin-top: 6px; font-size: 11px; font-variant-numeric: tabular-nums; }
  .bar { width: 170px; height: 4px; border-radius: 2px; overflow: hidden; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.15)); }
  .bar i { display: block; height: 100%; border-radius: 2px; background: #3a7bf7; }
  .unknown i { width: 40%; animation: along 1.2s ease-in-out infinite alternate; }
  @keyframes along { from { transform: translateX(0); } to { transform: translateX(150%); } }
  .main { width: 170px; height: 48px; margin-top: 19px; border-radius: 6px; font-size: 13px; font-weight: 700; text-align: center; background: var(--face); box-shadow: 0 0 10px rgb(0 0 0 / 0.1); }
  .main:active { opacity: 0.75; }
  .plain { margin: 12px 0 -12px; font-size: 13px; color: var(--quiet); }
  section { box-sizing: border-box; display: flex; flex-direction: column; gap: 22px; width: 398px; height: 394px; margin: 12px 12px 12px 0; padding: 22px 32px; border-radius: 10px; background: var(--face); box-shadow: 0 0 12px rgb(0 0 0 / 0.15); }
  h3 { margin: 0; font-size: 15px; font-weight: 700; }
  .notes { flex: 1; min-height: 0; overflow: hidden auto; font-size: 12px; line-height: 18px; user-select: text; }
  ul { margin: 0; padding: 0 0 0 16px; }
  li { margin-bottom: 7px; overflow-wrap: anywhere; }
  .link { display: block; margin-top: 6px; color: #458aff; }
  @media (prefers-reduced-motion: reduce) { .veil, .card, .unknown i { animation: none; } }
</style>
