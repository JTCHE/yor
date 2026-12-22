<!-- "Download renamed to:", over the sidebar's foot with its tail on the Library button (DownloadRenameCard.swift, whose measures,
     colours and times these are). -->
<script lang="ts">
  import { onMount } from "svelte";
  import type { Command, DownloadRenamed } from "./host";
  import { t } from "./l10n";
  import { moves, springAt } from "./motion";

  let { card, dark, library, send }: { card: DownloadRenamed; dark: boolean; /** The button. */ library?: HTMLElement; send: (c: Command) => void } = $props();
  const press = (title: "undo" | "open" | "close") => send({ do: "downloadRenamed", title, n: card.n });
  let node = $state<HTMLElement>();
  let tail = $state(33);
  let leaving: ReturnType<typeof setTimeout> | undefined;
  /** It goes 8 s later, but never from under the pointer. */
  const wait = () => { clearTimeout(leaving); leaving = setTimeout(() => press("close"), 8000); };
  onMount(() => {
    const at = library?.getBoundingClientRect(), box = node!.getBoundingClientRect();
    if (at?.width) tail = Math.min(Math.max(at.x + at.width / 2 - box.x, 16), box.width - 16);
    wait();
    return () => clearTimeout(leaving);
  });
  const grow = (_: HTMLElement) => ({ duration: moves() ? 900 : 0, css: (p: number) => `scale: ${p >= 1 ? 1 : 0.55 + 0.45 * springAt([162, 14.4, 0], p * 0.9)}; opacity: ${Math.min(1, p * 9)}` });
  const shrink = (_: HTMLElement) => ({ duration: moves() ? 120 : 0, css: (p: number) => { const u = 1 - (1 - p) ** 2; return `scale: ${0.55 + 0.45 * u}; opacity: ${u}`; } });
  /** Where, how large and how bright each star is. */
  const stars = [[92, 9, 5, 0.6], [205, 30, 4, 0.5], [168, 57, 10, 0.8], [13, 60, 8, 0.6], [68, 44, 4, 0.45]] as const;
</script>

<div class={["card", { dark }]} role="group" aria-label={`${t("Download renamed to:")} ${card.new}`} style:--tail="{tail}px" bind:this={node} in:grow|global out:shrink|global onpointerenter={() => clearTimeout(leaving)} onpointerleave={wait}>
  <button class="open" onclick={() => press("open")}><small>{t("Download renamed to:")}</small><b>{card.new}</b><s><span>{card.old}</span></s></button>
  <button class="mark" style:right="34px" aria-label={t("Revert to original name")} title={t("Revert to original name")} onclick={() => press("undo")}><svg width="13" height="13" viewBox="0 0 13 13" fill="none" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4.300 1.500 1.500 4.300l2.800 2.800M1.700 4.300h6a3.500 3.500 0 0 1 0 7H5" /></svg></button>
  <button class="mark" style:right="8px" aria-label={t("Close")} title={t("Close")} onclick={() => press("close")}><svg width="13" height="13" viewBox="0 0 13 13" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" aria-hidden="true"><path d="m2.500 2.500 8 8M10.500 2.500l-8 8" /></svg></button>
  {#each stars as [x, y, size, peak], i (x)}<i style:left="{x - size / 2}px" style:top="{y - size / 2}px" style:width="{size}px" style:height="{size}px" style:--peak={peak} style:animation-duration="{1.4 + i * 0.23}s" style:animation-delay="{0.1 * i}s"></i>{/each}
</div>

<style>
  .card { --blue: #343bd1; position: absolute; z-index: 3; left: 8px; right: 8px; bottom: 0; height: 71px; margin-bottom: 9px; border-radius: 12px; background: #fff; transform-origin: var(--tail) 80px; filter: drop-shadow(0 1px 6px rgb(0 0 0 / 0.12)); }
  .dark { --blue: #929bff; background: #03061f; filter: none; }
  .card::after { content: ""; position: absolute; left: calc(var(--tail) - 7px); top: 70.500px; border: 7px solid transparent; border-top: 9.500px solid #fff; border-bottom: 0; }
  .dark::after { border-top-color: #03061f; }
  .open { position: absolute; inset: 0; display: block; padding: 0 13px; border-radius: inherit; text-align: left; }
  .open > * { position: absolute; left: 13px; right: 13px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  small { top: 9px; right: 64px !important; font-size: 12px; line-height: 15px; color: var(--blue); }
  b { top: 27.500px; font-size: 14px; line-height: 17px; font-weight: 600; color: #000; }
  .dark b { color: rgb(240 240 240); }
  s { top: 46.500px; font-size: 12px; line-height: 15px; color: var(--blue); text-decoration: none; }
  s span { background: linear-gradient(var(--blue), var(--blue)) 0 60% / 100% 1px no-repeat; animation: strike 0.15s 0.5s ease-in-out backwards; }
  @keyframes strike { from { background-size: 0 1px; } }
  .mark { position: absolute; top: 4px; display: grid; place-items: center; width: 26px; height: 26px; border-radius: 6px; color: rgb(128 128 128); }
  .dark .mark { color: rgb(140 140 140); }
  .mark:hover { background: rgb(128 128 128 / 0.18); }
  i { position: absolute; background: rgb(153 153 153); clip-path: polygon(50% 0, 56% 44%, 100% 50%, 56% 56%, 50% 100%, 44% 56%, 0 50%, 44% 44%); opacity: 0; pointer-events: none; animation: twinkle infinite alternate both; }
  .dark i { background: rgb(217 217 217); }
  @keyframes twinkle { 0% { opacity: 0; } 30%, 100% { opacity: var(--peak); } 65% { opacity: calc(var(--peak) * 0.35); } }
  @media (prefers-reduced-motion: reduce) { s span, i { animation: none; } }
</style>
