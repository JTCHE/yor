<!-- Settings ▸ Tabs & Links ▸ Containers (ContainersPage.swift): the switch, then each profile's containers with their colour, name, Clear Data… and Remove. -->
<script lang="ts">
  import type { Snippet } from "svelte";
  import { t } from "./l10n";
  import type { Command, ContainersPage } from "./host";

  let { page, send, cards }: { page: ContainersPage; send: (c: Command) => void; cards: Snippet } = $props();
  const act = (title: string, id?: string, text?: string) => send({ do: "containers", title, ...(id ? { id } : {}), ...(text === undefined ? {} : { text }) });
  /** The one whose colours are open. */
  let open = $state<string>();
  const focus = (node: HTMLElement): void => node.focus();
  const pick = (id: string, colour: string) => { open = undefined; act("colour", id, colour); };
  function away(e: PointerEvent) { if (open && !(e.target as Element).closest?.(".colour")) open = undefined; }
  function key(e: KeyboardEvent) {
    if (!open) return;
    if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); open = undefined; return; }
    if (e.key !== "ArrowDown" && e.key !== "ArrowUp") return;
    e.preventDefault();
    const rows = [...document.querySelectorAll<HTMLElement>(".colour [role=menuitemradio]")], at = rows.indexOf(document.activeElement as HTMLElement);
    rows[(at + (e.key === "ArrowDown" ? 1 : rows.length - (at < 0 ? 0 : 1))) % rows.length]?.focus();
  }
</script>

<svelte:window onpointerdowncapture={away} onkeydowncapture={key} />

<div class="body">
  <p>{page.intro}</p>
  {@render cards()}
  {#each page.cards as card (card.profile ?? "")}
    {#if card.title}<h3>{card.title}</h3>{/if}
    <div class="card" role="group" aria-label={card.title ?? t("Containers")}>
      {#each card.rows as c (c.id)}
        <div class="line">
          <div class="colour">
            <button aria-label="{t('Colour')}: {c.name}" title={t("Colour")} aria-haspopup="menu" aria-expanded={open === c.id} onclick={() => (open = open === c.id ? undefined : c.id)}><i style:background={c.color}></i></button>
            {#if open === c.id}
              <div class="menu" role="menu" tabindex="-1" aria-label={t("Colour")} {@attach focus}>
                {#each page.colours as o (o.id)}<button role="menuitemradio" aria-checked={o.color === c.color} onclick={() => pick(c.id, o.id)}><i style:background={o.color}></i>{o.title}</button>{/each}
              </div>
            {/if}
          </div>
          <input value={c.name} placeholder={t("Name")} aria-label={t("Name")} spellcheck="false" autocomplete="off" onchange={(e) => act("name", c.id, e.currentTarget.value)} />
          <button class="plain" aria-label="{t('Clear Data…')} {c.name}" title={t("Choose what to delete from this container, such as its cookies and cached files. The container and its tabs stay.")} onclick={() => act("clear", c.id)}>{t("Clear Data…")}</button>
          <button class="plain" aria-label={t("Remove %@", c.name)} title={t("Its tabs go back to their space’s profile; its cookies and site data are deleted.")} onclick={() => act("remove", c.id)}>{t("Remove")}</button>
        </div>
      {/each}
      <div class="line"><button class="plain" aria-label={card.add} onclick={() => act("add", card.profile)}>{t("Add Container")}</button></div>
    </div>
  {/each}
</div>

<style>
  /* SettingsMetrics: cards 64 in and 20 down, rows 10 in; the switch 16 under the text, the first list 16 under it, a profile's name 20. */
  .body { flex: 1; min-width: 0; min-height: 0; box-sizing: border-box; overflow-y: auto; scrollbar-width: thin; scrollbar-gutter: stable both-edges; padding: 20px 54px; }
  p { margin: 0 10px 16px; line-height: 16px; }
  .body > :global(.card) { margin-bottom: 16px; }
  h3 { margin: 20px 0 8px 10px; font-size: 11px; font-weight: 400; color: var(--dim); }
  .card { border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .line { display: flex; align-items: center; gap: 8px; min-height: 42px; margin: 0 10px; }
  .line + .line { border-top: 1px solid var(--line); }
  .colour { position: relative; flex: none; }
  .colour > button { display: grid; place-items: center; width: 20px; height: 22px; }
  i { display: block; flex: none; width: 11px; height: 11px; border-radius: 50%; }
  .menu { position: absolute; left: 0; top: 24px; z-index: 2; min-width: 130px; padding: 5px; border-radius: 7px; outline: 0; background: light-dark(#f6f6f6, #323234); box-shadow: 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)), 0 8px 24px rgb(0 0 0 / 0.25); }
  .menu button { display: flex; align-items: center; gap: 8px; width: 100%; height: 22px; padding: 0 10px; border-radius: 4px; text-align: left; }
  .menu button:is(:hover, :focus-visible) { color: #fff; background: var(--accent); }
  .menu [aria-checked=true] { font-weight: 600; }
  input { flex: 1; min-width: 0; height: 22px; padding: 0; border: 0; outline: 0; font: inherit; color: inherit; background: none; }
  .plain { flex: none; height: 22px; padding: 0 10px; border-radius: 5.5px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.08); }
</style>
