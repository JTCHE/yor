<!-- DownloadProgressBadgeView: a pale disc under a 2 px ring in Arc's blue, with an arrow. Colours are DownloadBin's. -->
<script lang="ts">
  import { t } from "./l10n";
  let { progress, size = 20 }: { progress: number; size?: number } = $props();
  const r = $derived(size / 2 - 1);
</script>

<svg class="badge" width={size} height={size} viewBox="0 0 {size} {size}" fill="none" stroke="#2A2EFF" stroke-width="2" stroke-linecap="round" role="progressbar" aria-label={t("Downloads")} aria-valuenow={Math.round(progress * 100)}>
  <circle cx={size / 2} cy={size / 2} r={size / 2} fill="#E5E9FC" stroke="none" />
  <circle cx={size / 2} cy={size / 2} {r} stroke-opacity="0.3" />
  <circle class="ring" cx={size / 2} cy={size / 2} {r} pathLength="1" stroke-dasharray="1" stroke-dashoffset={1 - Math.min(1, Math.max(0, progress))} transform="rotate(-90 {size / 2} {size / 2})" />
  <path d="M{size / 2} {size * 0.3}v{size * 0.38}m{-size * 0.15} {-size * 0.15} {size * 0.15} {size * 0.15} {size * 0.15} {-size * 0.15}" stroke-linejoin="round" />
</svg>

<style>
  .badge { overflow: visible; filter: drop-shadow(0 0.5px 1.5px rgb(0 0 0 / 0.18)); }
  .ring { transition: stroke-dashoffset 0.2s; }
</style>
