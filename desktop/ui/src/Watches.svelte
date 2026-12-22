<!-- Settings ▸ Notify Me ▸ Pages… (NotifyMeWatchList.swift): each watched page, what it is watched for and how its last check went; edited in its row. -->
<script lang="ts">
  import { t } from "./l10n";
  import Sheet from "./Sheet.svelte";
  import type { Command, WatchesState } from "./host";

  let { watches, send }: { watches: WatchesState; send: (c: Command) => void } = $props();
  let editing = $state<string>(), text = $state(""), often = $state("daily");
  const say = (title: string, id?: string) => send({ do: "notifyMe", title, ...(id ? { id } : {}) });
  function save(id: string) {
    send({ do: "notifyMe", title: "save", id, text, url: often });
    editing = undefined;
  }
</script>

<Sheet title={t("Watched Pages")} subtitle={t("What each is watched for, and how its last check went.")} close={() => say("closeList")}
  footer={t("Pages are compared on this computer; what they say is sent nowhere.")}>
  {#each watches.rows as r (r.id)}
    {#if editing === r.id}
      <form class="row edit" onsubmit={(e) => { e.preventDefault(); save(r.id); }}>
        <i>{r.name}</i>
        <!-- svelte-ignore a11y_autofocus -->
        <input bind:value={text} maxlength="300" autofocus placeholder={t("What should Cra look for?")} aria-label={t("What should Cra look for?")} />
        <small>{t("Leave empty to be told about any change.")}</small>
        <div><select bind:value={often} aria-label={t("Frequency")}>{#each watches.often as o (o.id)}<option value={o.id}>{o.title}</option>{/each}</select>
          <button type="button" onclick={() => (editing = undefined)}>{t("Cancel")}</button><button>{t("Done")}</button></div>
      </form>
    {:else}
      <div class="row">
        <span><i>{r.name}</i><small>{r.what}</small><small>{r.status}</small></span>
        <button disabled={r.checking} onclick={() => say("checkNow", r.id)}>{t("Check Now")}</button>
        <button onclick={() => { editing = r.id; text = r.lookFor; often = r.interval; }}>{t("Edit")}</button>
        <button onclick={() => say("remove", r.id)}>{t("Remove")}</button>
      </div>
    {/if}
  {:else}<p class="none">{t("Right-click a tab and choose Notify Me When This Page Changes… to watch its page.")}</p>{/each}
</Sheet>

<style>
  .edit { flex-direction: column; align-items: stretch !important; gap: 6px !important; }
  .edit div { display: flex; gap: 8px; }
  select { margin-right: auto; }
  i { font-style: normal; }
</style>
