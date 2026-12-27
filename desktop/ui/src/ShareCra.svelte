<!-- "Share Cra with a friend" (ShareCraSheet): the mark, a big title and a ticket with the link. -->
<script lang="ts">
  import mark from "../../brand/yor-mark.svg?url";
  import { t } from "./l10n";
  import { dim, drop, undim } from "./sheets";
  import type { Command, ShellState } from "./host";
  import Icon from "./Icon.svelte";

  let { share, send }: { share: NonNullable<ShellState["shareCra"]>; send: (c: Command) => void } = $props();
  let copied = $state(false);
  const close = () => send({ do: "shareCra" });
  const focus = (node: HTMLElement): void => { node.focus(); };
  async function copy() {
    await navigator.clipboard.writeText(share.link);
    copied = true;
    setTimeout(() => (copied = false), 2000);
  }
  /** [TicketEdges] Teeth 9 wide and 4 deep, across the top and the bottom. */
  const W = 340, n = Math.round(W / 9), w = W / n;
  let height = $state(150);
  const edge = $derived.by(() => {
    let d = "M0 4";
    for (let i = 0; i < n; i++) d += `L${(i + 0.5) * w} 0L${(i + 1) * w} 4`;
    d += `L${W} ${height - 4}`;
    for (let i = 0; i < n; i++) d += `L${W - (i + 0.5) * w} ${height}L${W - (i + 1) * w} ${height - 4}`;
    return `${d}Z`;
  });
</script>

<div class="veil" role="presentation" in:dim out:undim={true} onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class="sheet" role="dialog" in:drop aria-modal="true" aria-label={t("Share Cra with a friend")} tabindex="-1" {@attach focus} onkeydown={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); close(); } }}>
    <button class="shut" aria-label={t("Close")} title={t("Close")} onclick={close}><Icon name="close" size={16} line={1.6} /></button>
    <img src={mark} alt="" width="64" height="64" />
    <h2>{t("Share Cra\nwith a friend")}</h2>
    <p>{t("Thanks for sharing Cra!")}</p>
    <div class="ticket" bind:clientHeight={height} style:clip-path="path('{edge}')">
      <div class="words"><span>{share.message}</span><a href={share.link} draggable="false" onclick={(e) => e.preventDefault()}>{share.link}</a></div>
      <div class="foot"><button onclick={() => void copy()}>{copied ? t("COPIED!") : t("COPY LINK")}</button></div>
      <svg width={W} {height} aria-hidden="true"><path d={edge} /></svg>
    </div>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 11; display: grid; place-items: center; overflow: auto; background: light-dark(rgb(0 0 0 / 0.2), rgb(0 0 0 / 0.4)); }
  .sheet { position: relative; display: flex; flex-direction: column; align-items: center; box-sizing: border-box; width: min(470px, 100vw - 20px); padding: 44px 28px 34px; border-radius: 12px; outline: 0; color: #fff; background: rgb(28 28 31); box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px rgb(255 255 255 / 0.2); }
  .shut { position: absolute; left: 24px; top: 18px; display: grid; place-items: center; width: 26px; height: 26px; border-radius: 6px; color: rgb(255 255 255 / 0.8); }
  .shut:hover { background: rgb(255 255 255 / 0.1); }
  :global(.rightClose) .shut { left: auto; right: 24px; }
  h2 { margin: 14px 0 0; font: 900 44px/46px ui-rounded, var(--font); text-align: center; white-space: pre-line; }
  p { margin: 14px 0 0; font-size: 15px; color: rgb(255 255 255 / 0.85); }
  .ticket { position: relative; width: 340px; margin-top: 26px; background: rgb(33 48 51); }
  .words { display: flex; flex-direction: column; gap: 16px; padding: 28px 16px 24px; font-size: 14px; line-height: 17px; }
  a { color: inherit; text-decoration: none; overflow-wrap: anywhere; user-select: text; cursor: text; }
  .foot { padding: 8px 8px 12px; background: rgb(79 190 126 / 0.75); }
  .foot button { width: 100%; height: 30px; border-radius: 6px; font-size: 13px; font-weight: 700; text-align: center; background: rgb(79 190 126); }
  svg { position: absolute; inset: 0; pointer-events: none; }
  path { fill: none; stroke: rgb(79 190 126); stroke-width: 3; }
</style>
