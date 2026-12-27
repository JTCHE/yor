<!-- Arc's empty Favorites (SpaceColumnView's FavoritesEmptyCard): its sizes, inks and three looks, at rest, under a drag and with the pointer over it. -->
<script lang="ts">
  import { t } from "./l10n";
  let { dragging, over, dark, width, close, drag }: { /** A tab the favorites take is being dragged. */ dragging: boolean; over: boolean; dark: boolean; width: number; close: () => void; drag: (e: DragEvent) => void } = $props();
  const height = 93.5;
  /** FavoritesEmptyCardDrop.borderPattern: whole dash and gap pairs around the outline. */
  const dashes = $derived.by(() => {
    const w = width - 1, r = Math.min(11.5, w / 2), round = 2 * (w + height - 1) - (8 - 2 * Math.PI) * r, period = round / Math.max(1, Math.round(round / 10));
    return `${0.55 * period} ${0.45 * period}`;
  });
  /** [FavoritesEmptyCardDrop.subtitleWidth] A language whose text needs a third line at Arc's 150 has the whole card. */
  let words = $state<HTMLElement>();
  $effect(() => {
    void width;
    words!.style.width = "";
    if (words!.scrollHeight > 30) words!.style.width = "calc(100% - 20px)";
  });
</script>

<div class={["card", { dark, over, dragging }]} role="presentation" ondragover={drag}>
  <svg class="line" aria-hidden="true"><rect x="0.5" y="0.5" width={Math.max(0, width - 1)} height={height - 1} rx="11.5" fill="none" stroke="var(--cardInk)" stroke-dasharray={over ? undefined : dashes} /></svg>
  <div class="inside">
    <svg class="badge" width="20" height="20" viewBox="0 0 20 20" aria-hidden="true"><circle cx="10" cy="10" r="9.500" fill="var(--cardInk)" /><path fill="var(--cardStar)" d="m10 4.200 1.750 3.550 3.920.57-2.840 2.760.67 3.900L10 13.140l-3.500 1.840.67-3.900-2.840-2.760 3.920-.57Z" /></svg>
    <strong>{t("Drag to add Favorites")}</strong>
    <p bind:this={words}>{t("Favorites keep your most used sites and apps close")}</p>
  </div>
  {#if !dragging}<button aria-label={t("Dismiss")} onclick={close}><svg width="8" height="8" viewBox="0 0 8 8" stroke="currentColor" stroke-width="1.300" stroke-linecap="round" aria-hidden="true"><path d="M.7.7 7.300 7.300M7.300.7.7 7.300" /></svg></button>{/if}
</div>

<style>
  .card { position: relative; flex: none; height: 93.500px; margin-bottom: 12px; border-radius: 12px; background: rgb(255 255 255 / 0.14); --words: var(--ink); }
  .dark { background: rgb(0 0 0 / 0.135); --words: rgb(255 255 255 / 0.85); }
  .over { background: rgb(255 255 255 / 0.32); }
  .dark.over { background: none; }
  .line { position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; }
  .line rect { stroke-opacity: 0.3; }
  /* The space's colour just inside the line, faint at the top. */
  .dragging::before { content: ""; position: absolute; inset: 1px; padding: 1px; border-radius: 11px; opacity: 0.85; background: linear-gradient(rgb(from var(--cardEdge) r g b / 0.235), var(--cardEdge)); mask: linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0); pointer-events: none; }
  .inside { position: absolute; inset: 0; color: var(--words); text-align: center; pointer-events: none; }
  .over .inside { opacity: 0.5; }
  .badge { position: absolute; left: calc(50% - 10px); top: 9.750px; }
  .dark .badge { filter: drop-shadow(0 0 3px var(--cardStar)); }
  strong { position: absolute; left: 10px; right: 10px; top: 33.500px; font-size: 13px; line-height: 16px; font-weight: 600; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  p { position: absolute; left: 50%; top: 53px; width: min(150px, 100% - 20px); max-height: 30px; margin: 0; translate: -50%; overflow: hidden; font-size: 11px; line-height: 15px; opacity: 0.7; }
  button { position: absolute; right: 8px; top: 8px; display: grid; place-items: center; width: 14px; height: 14px; color: var(--words); opacity: 0.7; }
</style>
