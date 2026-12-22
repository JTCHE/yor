<!-- "An update is ready!" above the sidebar's foot (UpdateBanner.swift's ReadyCard): its sizes, fills and entrance, and its heart, whose arrow goes down once. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, ShellState } from "./host";
  let { card, dark, send }: { card: NonNullable<ShellState["updateCard"]>; dark: boolean; send: (c: Command) => void } = $props();
  const act = (title: string) => send({ do: "update", title });
</script>

<div class={["card", { dark }]} data-control>
  <button class="does" onclick={() => act("banner")}>
    <strong>{card.title}</strong><small>{card.subtitle}</small>
    <svg width="40" height="37" viewBox="0 0 247 229" aria-hidden="true"><mask id="update-arrow"><path fill="#fff" d="M0 0H247V229H0Z" /><path class="arrow" d="M123.500 73V150M85 123.500 123.500 155 162 123.500" fill="none" stroke="#000" stroke-width="17" stroke-linecap="round" stroke-linejoin="round" /></mask>
      <path mask="url(#update-arrow)" fill="currentColor" d="M123.500 229C62 184 0 136 0 72 0 30 28 0 66 0c28 0 48 16 57.500 36C133 16 153 0 181 0c38 0 66 30 66 72 0 64-62 112-123.500 157Z" /></svg>
  </button>
  <button class="close" aria-label={t("Dismiss")} title={t("Dismiss")} onclick={() => act("dismiss")}><svg width="8" height="8" viewBox="0 0 8 8" stroke="currentColor" stroke-width="1.300" stroke-linecap="round" aria-hidden="true"><path d="M.7.7 7.300 7.300M7.300.7.7 7.300" /></svg></button>
</div>

<style>
  .card { position: relative; flex: none; height: 56px; margin: 8px 8px 0; border-radius: 11px; overflow: hidden; background: linear-gradient(108deg, rgb(255 255 255 / var(--from, 0.94)), rgb(255 255 255 / var(--to, 0.58))); animation: up 0.35s cubic-bezier(0.2, 0.9, 0.3, 1); }
  .card:hover { --from: 0.96; --to: 0.66; }
  .dark { --from: 0.12; --to: 0.07; }
  .dark:hover { --from: 0.16; --to: 0.11; }
  @keyframes up { from { opacity: 0; transform: translateY(14px); } }
  .does { position: absolute; inset: 0; width: 100%; padding: 11.500px 56px 0 10px; text-align: left; }
  strong, small { display: block; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  strong { font-size: 13px; line-height: 17px; font-weight: 600; }
  small { margin-top: 2px; font-size: 11px; line-height: 15px; opacity: 0.7; }
  .does svg { position: absolute; right: 10px; top: 9.500px; opacity: 0.45; }
  .arrow { animation: dip 2s 0.25s; }
  .card:hover .arrow { animation: dip 2s infinite; }
  @keyframes dip { 12.500% { transform: translateY(-10px); } 37.500% { transform: translateY(17.500px); } 67%, to { transform: none; } }
  .close { position: absolute; right: 4px; top: 4px; display: grid; place-items: center; width: 14px; height: 14px; opacity: 0; }
  .card:hover .close, .close:focus-visible { opacity: 0.5; }
  @media (prefers-reduced-motion: reduce) { .card, .arrow, .card:hover .arrow { animation: none; } }
</style>
