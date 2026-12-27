<!-- Settings ▸ Privacy ▸ Translation ▸ Languages…: the languages on this computer, and what to always or never translate, over the pane. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, TranslationRow, TranslationSettings } from "./host";
  import { dim, drop, undim } from "./sheets";

  let { translation, send }: { translation: TranslationSettings; send: (c: Command) => void } = $props();
  const say = (title: string, more: { text?: string; on?: boolean } = {}) => send({ do: "translate", title: `list:${title}`, ...more });
  const focus = (node: HTMLElement): void => { node.focus(); };
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); say("close"); } }} />

{#snippet list(name: string, rows: TranslationRow[], none: string, remove: (r: TranslationRow) => void, adds?: "always" | "never")}
  <h3>{name}</h3>
  <div class="card" role="group" aria-label={name}>
    {#each rows as r (r.id)}
      <div class="row"><span class="fill">{r.title}</span>{#if r.detail}<span class="dim">{r.detail}</span>{/if}<button aria-label={t("Remove %@", r.title)} onclick={() => remove(r)}>{t("Remove")}</button></div>
    {:else}{#if !adds}<div class="row dim">{none}</div>{/if}{/each}
    {#if adds}
      <div class="row"><select aria-label="{name}: {t("Add a Language…")}" value="" onchange={(e) => { const text = e.currentTarget.value; e.currentTarget.value = ""; if (text) say(adds, { text, on: true }); }}>
        <option value="">{t("Add a Language…")}</option>{#each translation.languages.filter((l) => !rows.some((r) => r.id === l.id)) as l (l.id)}<option value={l.id}>{l.title}</option>{/each}</select></div>
    {/if}
  </div>
{/snippet}

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={t("Translation")} tabindex="-1" {@attach focus}>
    <h2>{t("Translation")}</h2>
    <div class="scroll">
      <p class="top">{translation.note}</p>
      {@render list(t("On this computer"), translation.installed, t("None yet. The first page you translate asks to download its language."), (r) => say("remove", { text: r.id }))}
      {@render list(t("Always translate"), translation.always, "", (r) => say("always", { text: r.id, on: false }), "always")}
      {@render list(t("Never translate"), translation.never, "", (r) => say("never", { text: r.id, on: false }), "never")}
      {@render list(t("Sites never translated"), translation.sites, t("None"), (r) => say("site", { text: r.id, on: false }))}
    </div>
    <footer><button class="main" onclick={() => say("close")}>{t("Done")}</button></footer>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; width: min(480px, 100% - 32px); height: min(480px, 100% - 32px); border-radius: 10px; overflow: hidden; outline: 0; background: light-dark(#ececec, #2b2b2b);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  h2 { margin: 0; padding: 18px 24px 10px; font-size: 13px; font-weight: 600; border-bottom: 1px solid var(--line); }
  .scroll { flex: 1; min-height: 0; overflow-y: auto; padding: 16px 24px 24px; }
  h3 { margin: 20px 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .card { border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .row { display: flex; align-items: center; gap: 8px; box-sizing: border-box; margin: 0 10px; padding: 7px 0; min-height: 38px; }
  .row + .row { border-top: 1px solid var(--line); }
  .fill { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; }
  .dim { color: var(--dim); font-variant-numeric: tabular-nums; }
  p { margin: 0 10px; font-size: 11px; color: var(--dim); }
  button, select { height: 24px; padding: 0 10px; border: 0; border-radius: 5.5px; font: inherit; color: inherit; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.1); }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #2b2b2d); }
  .main { color: #fff; background: var(--accent); }
  footer { display: flex; justify-content: flex-end; padding: 16px; border-top: 1px solid var(--line); }
</style>
