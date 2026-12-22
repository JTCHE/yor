<!-- ProfilesPane: the profiles on the left with + − and rename under them, the chosen one's cards on the right. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Snippet } from "svelte";
  import type { Command, ProfilesState } from "./host";

  let { profiles, send, cards }: { profiles: ProfilesState; send: (c: Command) => void; cards: Snippet } = $props();
  const chosen = $derived(profiles.list.find((p) => p.id === profiles.chosen) ?? profiles.list[0]!);
  const act = (title: string, url?: string, id = profiles.chosen) => send({ do: "profile", title, ...(id ? { id } : {}), ...(url ? { url } : {}) });
  // Phosphor's, for the Mac's symbols.
  const glyphs: Record<string, string> = {
    "lock.fill": "M208,80H176V56a48,48,0,0,0-96,0V80H48A16,16,0,0,0,32,96V208a16,16,0,0,0,16,16H208a16,16,0,0,0,16-16V96A16,16,0,0,0,208,80ZM96,56a32,32,0,0,1,64,0V80H96Z",
    "key.fill": "M216.57,39.43A80,80,0,0,0,83.91,120.78L28.69,176A15.86,15.86,0,0,0,24,187.31V216a16,16,0,0,0,16,16H72a8,8,0,0,0,8-8V208H96a8,8,0,0,0,8-8V184h16a8,8,0,0,0,5.66-2.34l9.56-9.57A79.73,79.73,0,0,0,160,176h.1A80,80,0,0,0,216.57,39.43ZM180,92a16,16,0,1,1,16-16A16,16,0,0,1,180,92Z",
    "creditcard.and.123": "M224,48H32A16,16,0,0,0,16,64V192a16,16,0,0,0,16,16H224a16,16,0,0,0,16-16V64A16,16,0,0,0,224,48ZM136,176H120a8,8,0,0,1,0-16h16a8,8,0,0,1,0,16Zm64,0H168a8,8,0,0,1,0-16h32a8,8,0,0,1,0,16ZM32,88V64H224V88Z",
    "bell.fill": "M221.8,175.94C216.25,166.38,208,139.33,208,104a80,80,0,1,0-160,0c0,35.34-8.26,62.38-13.81,71.94A16,16,0,0,0,48,200H88.81a40,40,0,0,0,78.38,0H208a16,16,0,0,0,13.8-24.06ZM128,216a24,24,0,0,1-22.62-16h45.24A24,24,0,0,1,128,216Z",
    "trash.fill": "M216,48H176V40a24,24,0,0,0-24-24H104A24,24,0,0,0,80,40v8H40a8,8,0,0,0,0,16h8V208a16,16,0,0,0,16,16H192a16,16,0,0,0,16-16V64h8a8,8,0,0,0,0-16ZM112,168a8,8,0,0,1-16,0V104a8,8,0,0,1,16,0Zm48,0a8,8,0,0,1-16,0V104a8,8,0,0,1,16,0Zm0-120H96V40a8,8,0,0,1,8-8h48a8,8,0,0,1,8,8Z",
  };
</script>

<div class="pane">
  <p>{profiles.intro}</p>
  <div class="halves">
    <div class="list">
      <h3>{t("Your Profiles")}</h3>
      <div class="rows" role="listbox" aria-label={t("Your Profiles")}>
        {#each profiles.list as p (p.id)}
          <button role="option" aria-selected={p.id === profiles.chosen} onclick={() => send({ do: "profile", title: "choose", ...(p.id ? { id: p.id } : {}) })}><span>{p.name}</span><small>{p.count}</small></button>
        {/each}
      </div>
      <div class="tools">
        <button aria-label={t("Create Profile…")} title={t("Create Profile…")} onclick={() => send({ do: "profileDialog", on: true })}><svg width="13" height="13" viewBox="0 0 13 13" aria-hidden="true"><path d="M6.5 1.5v10M1.5 6.5h10" /></svg></button>
        <button aria-label={t("Delete Profile…")} title={profiles.chosen ? t("Delete “%@”…", chosen.name) : t("The default Profile cannot be deleted.")} disabled={!profiles.canDelete} onclick={() => act("delete")}><svg width="13" height="13" viewBox="0 0 13 13" aria-hidden="true"><path d="M1.5 6.5h10" /></svg></button>
        <button class="wide" aria-label={t("Rename Profile…")} title={t("Rename “%@”…", chosen.name)} onclick={() => act("rename")}><svg width="18" height="14" viewBox="0 0 18 14" aria-hidden="true"><path d="M8.5 3H3a1.5 1.5 0 0 0-1.5 1.5v5A1.5 1.5 0 0 0 3 11h10.5A1.5 1.5 0 0 0 15 9.5V7M10 7.200l.4-1.700 4.300-4.300 1.3 1.300-4.300 4.300ZM4 7h.1M6.300 7h.1" /></svg></button>
      </div>
    </div>
    <div class="cards">
      {@render cards()}
      <h4>{t("Your Data and Settings")}</h4>
      <div class="data">
        {#each profiles.pages as page (page.url)}
          <button onclick={() => act("page", page.url)}>
            <i style:background={page.colour}><svg width="14" height="14" viewBox="0 0 256 256" fill="currentColor" aria-hidden="true"><path d={glyphs[page.symbol]} /></svg></i>
            <span>{page.title}</span>
            <svg class="arrow" width="12" height="11" viewBox="0 0 12 11" aria-hidden="true"><path d="M1 5.5h10M6.800 1.3 11 5.5 6.800 9.700" /></svg>
          </button>
        {/each}
      </div>
    </div>
  </div>
</div>

<style>
  /* SettingsMetrics: 64 in, 20 down; the list 205 wide, 10 from the cards. */
  .pane { flex: 1; min-width: 0; min-height: 0; box-sizing: border-box; display: flex; flex-direction: column; gap: 20px; padding: 20px 64px; }
  p { margin: 0; line-height: 16px; }
  .halves { flex: 1; min-height: 0; display: flex; gap: 10px; }
  .list { flex: none; display: flex; flex-direction: column; width: 205px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  h3 { flex: none; margin: 0; padding-left: 12px; font-size: 13px; line-height: 28px; font-weight: 600; color: var(--dim); border-bottom: 1px solid var(--line); }
  .rows { flex: 1; min-height: 0; overflow-y: auto; padding: 10px 10px 0; }
  .rows button { display: flex; align-items: center; gap: 8px; width: 100%; height: 40px; padding: 0 12px; border-radius: 6px; }
  .rows [aria-selected=true] { background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); }
  .rows span { flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  small { font-size: 11px; color: var(--dim); }
  .tools { flex: none; display: flex; height: 33px; border-top: 1px solid var(--line); }
  .tools button { display: grid; place-items: center; width: 29px; height: 33px; border-right: 1px solid var(--line); }
  .tools .wide { width: 38px; border-right: 0; }
  .tools button:disabled { opacity: 0.35; }
  .tools path, .arrow path { fill: none; stroke: currentColor; stroke-width: 1.3; stroke-linecap: round; stroke-linejoin: round; }
  /* The scroll bar goes in the margin, where a Mac's floats. */
  .cards { flex: 1; min-width: 0; overflow-y: auto; margin-right: -16px; padding: 0 16px 1px 0; scrollbar-width: thin; }
  .cards :global(.card) { margin-bottom: 9px; }
  .cards :global(.setting b) { white-space: nowrap; }
  h4 { margin: 14px 0 6px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .data { border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .data button { display: flex; align-items: center; gap: 10px; width: 100%; height: 34px; padding: 0 10px; }
  .data button + button { height: 35px; background: linear-gradient(var(--line), var(--line)) 10px 0 / calc(100% - 20px) 1px no-repeat; }
  .data span { flex: 1; }
  i { display: grid; place-items: center; width: 24px; height: 24px; border-radius: 5.5px; color: #fff; }
  .arrow { color: var(--accent); }
</style>
