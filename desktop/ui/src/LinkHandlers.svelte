<!-- Settings ▸ Websites that open links ▸ Websites… (LinkHandlersView.swift, 508 × 440, over the pane). -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, LinkHandlersState } from "./host";
  import { dim, drop, undim } from "./sheets";

  let { sites, send }: { sites: LinkHandlersState; send: (c: Command) => void } = $props();
  const close = () => send({ do: "linkHandlers", title: "close" });
  const focus = (node: HTMLElement): void => { node.focus(); };
  const glyphs: Record<string, string> = {
    mailto: "M2 4.500h12v8H2ZM2 5l6 4.500L14 5", webcal: "M2.500 3.500h11v10h-11ZM2.500 6.500h11M5.500 2v2.500M10.500 2v2.500",
    tel: "M4.200 2.500 6 2.300l1 3-1.500 1.200a8 8 0 0 0 4 4L10.700 9l3 1-.2 1.800a1.700 1.700 0 0 1-1.900 1.500A10.300 10.300 0 0 1 2.700 4.400a1.700 1.700 0 0 1 1.500-1.900Z",
    sms: "M2.500 3.500h11v7.500H7L4.500 13.500V11h-2Z", link: "M6.700 9.300 9.300 6.700M7 5l1.500-1.500a2.800 2.800 0 0 1 4 4L11 9M9 11l-1.500 1.500a2.800 2.800 0 0 1-4-4L5 7",
  };
  const alike: Record<string, string> = { callto: "tel", smsto: "sms", mms: "sms" };
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }} />

<div class="veil" role="presentation" in:dim out:undim>
  <div class="sheet" role="dialog" in:drop aria-label={t("Websites that open links")} tabindex="-1" {@attach focus}>
    <header><span><b>{t("Websites that open links")}</b><small>{t("Sites you let open email and other links, instead of an app on your computer.")}</small></span>
      <button aria-label={t("Close")} title={t("Close")} onclick={close}><svg width="15" height="15" viewBox="0 0 15 15" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" aria-hidden="true"><path d="m2 2 11 11M13 2 2 13" /></svg></button></header>
    <div class="scroll">
      {#each sites.groups as g (g.id)}
        <section>
          {#if g.name}<h3>{g.name}</h3>{/if}
          {#each g.rows as r (`${r.host} ${r.detail}`)}
            <div class="row">
              <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.200" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d={glyphs[alike[r.scheme] ?? r.scheme] ?? glyphs.link} /></svg>
              <span><i>{r.host}</i><small>{r.detail}</small></span>
              <button aria-label={t("Remove %@", r.host)} title={r.tip} onclick={() => send({ do: "linkHandlers", title: "remove", url: g.id, n: r.n })}>
                <svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><circle cx="7" cy="7" r="6.500" fill="currentColor" /><path d="M4 7h6" stroke="light-dark(#fff, #282828)" stroke-width="1.400" stroke-linecap="round" /></svg></button>
            </div>
          {/each}
        </section>
      {:else}<p class="none">{t("When a website like Gmail asks to open email links and you allow it, it’s listed here.")}</p>{/each}
    </div>
    <footer>{t("A site asks when you visit it, as Gmail does for email links. Allowing it also makes Cra your computer’s app for those links. The same list is at chrome://settings/handlers.")}</footer>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 1; display: grid; place-items: center; background: rgb(0 0 0 / 0.2); }
  .sheet { display: flex; flex-direction: column; box-sizing: border-box; width: min(508px, 100% - 32px); height: min(440px, 100% - 32px); padding: 0 24px; border-radius: 10px; outline: 0; font-size: 13px; background: light-dark(#ececec, #282828);
    box-shadow: 0 16px 50px rgb(0 0 0 / 0.4), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  header { display: flex; align-items: center; height: 76px; padding-top: 8px; border-bottom: 1px solid var(--line); }
  span { flex: 1; min-width: 0; }
  b, i, small { display: block; font-style: normal; }
  small { margin-top: 2px; font-size: 11px; color: var(--dim); }
  button { display: grid; place-items: center; width: 32px; height: 32px; padding: 0; color: var(--dim); background: none; box-shadow: none; }
  .scroll { flex: 1; min-height: 0; overflow-y: auto; padding: 20px 0 20px 8px; }
  section + section { margin-top: 16px; }
  h3 { margin: 0 0 10px; font-size: 11px; font-weight: 600; color: var(--dim); }
  .row { display: flex; align-items: center; gap: 10px; padding-right: 8px; }
  .row + .row { margin-top: 10px; }
  .row > svg { flex: none; width: 18px; color: var(--dim); }
  .row button { width: 20px; height: 20px; }
  .none { display: grid; place-content: center; height: 100%; max-width: 300px; margin: 0 auto; font-size: 12px; text-align: center; color: var(--dim); }
  footer { padding: 14px 0; border-top: 1px solid var(--line); font-size: 11px; color: var(--dim); }
</style>
