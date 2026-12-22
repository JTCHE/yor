<!-- Settings ▸ Sites installed as apps ▸ Apps… (InstalledAppsView.swift, 508 × 440, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import Sheet from "./Sheet.svelte";
  import type { AppsState, Command } from "./host";

  let { apps, send }: { apps: AppsState; send: (c: Command) => void } = $props();
  const say = (title: string, n?: number) => send({ do: "apps", title, ...(n === undefined ? {} : { n }) });
</script>

<Sheet title={t("Apps")} subtitle={t("Sites you installed as apps, each with its own window and icon.")} close={() => say("close")}
  footer={t("Apps open on the profile you installed them from, so you stay signed in. They are also in your computer’s menu of apps.")}>
  {#each apps.rows as r, n (`${n} ${r.name}`)}
    <div class="row">
      <span><i>{r.name}</i><small>{r.host}</small></span>
      <button onclick={() => say("open", n)}>{t("Open")}</button>
      <button class="remove" aria-label={t("Remove %@", r.name)} title={t("Remove the app")} onclick={() => say("remove", n)}>
        <svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.500" fill="currentColor" /><path d="M4 7h6" stroke="light-dark(#fff, #282828)" stroke-width="1.400" stroke-linecap="round" /></svg></button>
    </div>
  {:else}<p class="none">{t("Use Install Page as App… in Cra’s menu on any site to give it a window and an icon of its own.")}</p>{/each}
</Sheet>
