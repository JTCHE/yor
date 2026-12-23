<!-- Settings ▸ Behavior ▸ Air Traffic Control… (AirTrafficControlView.swift, 508 × 440, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import { tick } from "svelte";
  import type { Command, RoutesState, RouteTarget } from "./host";

  let { routes, spaces, send }: { routes: RoutesState; spaces: { id: string; title: string }[]; send: (c: Command) => void } = $props();
  let list = $state<HTMLElement>();
  const act = (title: string, id?: string, url?: string) => send({ do: "routes", title, ...(id ? { id } : {}), ...(url === undefined ? {} : { url }) });
  const focus = (node: HTMLElement): void => { node.focus(); };
  // A new one has the keys, and is in view.
  let had: number | undefined;
  $effect(() => {
    const n = routes.routes.length, before = had;
    had = n;
    if (before !== undefined && n > before) void tick().then(() => { const field = [...list!.querySelectorAll("input")].at(-1); field?.focus(); field?.scrollIntoView({ block: "end" }); });
  });
</script>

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

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); act("close"); } }} />

<div class="veil" role="presentation">
  <div class="sheet" role="dialog" aria-label={t("Air Traffic Control")} tabindex="-1" {@attach focus}>
    <header><b>{t("Air Traffic Control")}</b><button class="new" onclick={() => act("add")}>{t("New Route")}</button>
      <button class="close" aria-label={t("Close")} title={t("Close")} onclick={() => act("close")}><svg width="15" height="15" viewBox="0 0 15 15" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" aria-hidden="true"><path d="m2 2 11 11M13 2 2 13" /></svg></button></header>
    <div class="scroll" bind:this={list}>
      {#each routes.routes as r (r.id)}
        <div class="route" role="group" aria-label={r.text || t("Route")}>
          <div><i><svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" aria-hidden="true"><path d="M6.7 9.3 9.3 6.7M7 5l1.5-1.5a2.8 2.8 0 0 1 4 4L11 9M9 11l-1.5 1.5a2.8 2.8 0 0 1-4-4L5 7" /></svg>{t("URL")}</i>
            <select class="match" aria-label={t("Match")} value={r.match} onchange={(e) => act("match", r.id, e.currentTarget.value)}><option value="equals">{t("Is equal to")}</option><option value="contains">{t("Contains")}</option><option value="host">{t("Host equals")}</option></select>
            <input aria-label={t("URL")} placeholder="yorbrowser.com" value={r.text} oninput={(e) => act("text", r.id, e.currentTarget.value)} spellcheck="false" />
            <button class="remove" aria-label={t("Remove")} title={t("Remove")} onclick={() => act("remove", r.id)}><svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.5" fill="currentColor" /><path d="M4 7h6" stroke="light-dark(#fff, #282828)" stroke-width="1.4" stroke-linecap="round" /></svg></button></div>
          <div class="where"><i><svg width="13" height="13" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 3v5a2 2 0 0 0 2 2h8M10 7l3 3-3 3" /></svg>{t("Open in")}</i>{@render target(r.to, r.id)}</div>
        </div>
      {:else}<p class="none">{t("Add a route to open matching links from other apps in a chosen space.")}</p>{/each}
    </div>
    <footer><span>{t("Default")}</span>{@render target(routes.usual)}</footer>
  </div>
</div>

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
  .route > div { display: flex; align-items: center; gap: 8px; }
  .route > .where { align-items: baseline; margin-top: 4px; padding-left: 57px; }
  i { display: flex; align-items: center; gap: 6px; flex: none; width: 49px; font-style: normal; color: var(--dim); }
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
