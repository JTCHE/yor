<!-- The coloured band a page of Settings starts with, its foot in scallops [LinksHero, AgentsBanner, SettingsScallopedBand]. -->
<script lang="ts">
  import AgentFace from "./AgentFace.svelte";
  import { t } from "./l10n";
  let { name }: { name: "little" | "agents" } = $props();
  /** How far from the middle, how large and how turned. */
  const faces = [[-300, -14, 34, -12], [-238, 30, 22, 8], [-190, -34, 18, -20], [-150, 22, 40, 14], [170, -26, 26, 10], [222, 26, 38, -10], [290, -20, 22, 18], [340, 30, 30, -6]] as const;
</script>

<div class={["band", name]} aria-hidden="true">
  {#if name === "little"}
    <div><div><i></i><i></i><i></i><em>{t("Work")}</em><span><svg width="5" height="6" viewBox="0 0 5 6"><path d="M1.300 2.500V1.700a1.200 1.200 0 0 1 2.400 0v.8M.5 2.500h4V6h-4Z" fill="currentColor" stroke="currentColor" stroke-width=".5" /></svg>yorbrowser.com</span><b>{t("Open in Work ⌘O").replace("⌘", `${t("Ctrl")}+`)}</b></div><p></p></div>
  {:else}
    {#each faces as [x, y, size, turn] (x)}<span class="face" style:translate="{x}px {y}px" style:rotate="{turn}deg"><AgentFace side={size} fill="#1c1c1f" outline="#fff" still /></span>{/each}
    <strong><AgentFace side={54} fill="#1c1c1f" outline="#fff" still />{t("Agents")}</strong>
  {/if}
</div>

<style>
  /* Across the page, over its margins: from edge to edge, or to the scroll bar. A scallop every 17 points, 4 high. */
  .band { position: relative; display: grid; place-items: center; overflow: hidden; margin: -20px -64px 24px;
    mask: linear-gradient(#000 0 0) top / 100% calc(100% - 4px) no-repeat, radial-gradient(9.600px 4px at 50% 0, #000 96%, #0000) bottom / 17px 4px repeat-x; }
  :global(.body):has(> .band) { scrollbar-gutter: auto !important; padding-inline: 64px !important; }
  .band.little { height: 135px; background: light-dark(rgb(255 161 163), rgb(222 125 133)); }
  .band.agents { height: 125px; margin-bottom: 20px; background: rgb(97 79 219); }
  .band > * { grid-area: 1 / 1; }
  .little > div { align-self: end; box-sizing: border-box; display: flex; flex-direction: column; gap: 4px; width: min(562px, 100% - 64px); height: 88px; margin-bottom: -8px; border-radius: 6px; overflow: hidden; background: rgb(255 255 255 / 0.4); }
  .little > div > div { display: flex; align-items: center; gap: 6px; height: 22px; padding: 0 8px; font-size: 7.5px; color: rgb(0 0 0 / 0.55); }
  .little i { width: 6px; height: 6px; margin-right: -1px; border-radius: 50%; background: rgb(255 255 255 / 0.55); }
  .little em { padding: 2px 5px; border-radius: 6px; font-size: 6.5px; font-style: normal; background: rgb(255 255 255 / 0.5); }
  .little span { flex: 1; display: flex; align-items: center; justify-content: center; gap: 3px; }
  .little b { padding: 3px 6px; border-radius: 3px; font-size: 6.5px; font-weight: 400; background: rgb(255 255 255 / 0.75); }
  .little p { flex: 1; margin: 0; background: rgb(255 255 255 / 0.28); }
  .face { display: block; }
  strong { display: flex; align-items: center; gap: 12px; margin-top: -6px; font: 900 50px/1 var(--font); color: #fff; text-shadow: 2px 2px 0 rgb(0 0 0 / 0.18); }
</style>
