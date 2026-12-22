<!-- The bar under the page while Zap is on (ZapShelf.swift, CraCore's BoostZap): a cell for each thing zapped. -->
<script lang="ts">
  import { halves, t } from "./l10n";
  import { boost, look } from "./boosts";
  import BoostGlyph from "./BoostGlyph.svelte";
  import type { BoostState, Command } from "./host";
  let { shelf, zapped, send }: { shelf: NonNullable<BoostState["shelf"]>; zapped: string[]; send: (c: Command) => void } = $props();
  let hovered = $state<number>();
  function over(i?: number) {
    // The page dims once, whatever cell it is.
    if ((i === undefined) !== (hovered === undefined)) send(boost("dim", { on: i !== undefined }));
    hovered = i;
  }
  /** [BoostZap.hintX] */
  const end = $derived(look.inset + zapped.length * (look.cell + look.cellGap) - look.cellGap);
  const vars = $derived(Object.entries(shelf).map(([k, v]) => `--${k}: ${v}`).join("; "));
</script>

<div class="shelf" role="toolbar" aria-label={t("Zap")} style="{vars}; --shelf: {look.shelf}px; --cell: {look.cell}px; --corner: {look.cellCorner}px">
  <div class="cells" style:left="{look.inset}px" style:gap="{look.cellGap}px">
    {#each zapped as selector, n (selector)}
      <button title={selector} aria-label={t("Restore %@", selector)} onpointerenter={() => over(n)} onpointerleave={() => over()} onclick={() => { over(); send(boost("unzap", { n })); }}><BoostGlyph name="slash" size={look.glyph} line={1.2} /></button>
    {/each}
  </div>
  {#if hovered !== undefined && zapped[hovered]}<span class="pill" style:left="{end + look.pillGap}px" style:height="{look.pill}px"><b>{t("Restore")}</b>{" "}{zapped[hovered]}</span>
  {:else if zapped.length}<span class="hint" style:left="{end + look.unzapGap}px"><BoostGlyph name="back" size={11} line={1.6} />{t("Click to unzap")}</span>
  {:else}<p style:left="{look.inset}px" style:right="{look.inset + look.doneWidth}px">{halves("Click elements on the page to %@ them")[0]}<b>{t("Zap")}</b>{halves("Click elements on the page to %@ them")[1]}</p>{/if}
  <button class="end" style:right="{look.inset}px" style:width="{look.doneWidth}px" onclick={() => send(boost("zap"))}>{t("Done")}</button>
</div>

<style>
  /* It goes on behind the page's round corners. */
  .shelf { position: absolute; left: 0; right: 0; top: calc(100% - 6px); height: calc(var(--shelf) + 6px); padding-top: 6px; border-radius: 0 0 var(--contentCornerRadius) var(--contentCornerRadius); overflow: hidden; color: var(--text); background: linear-gradient(var(--separator) 0 0) 0 6px / 100% 1px no-repeat, var(--bar); }
  .shelf > * { position: absolute; top: calc(6px + var(--shelf) / 2); translate: 0 -50%; }
  .cells { display: flex; }
  button { display: grid; place-items: center; width: var(--cell); height: var(--cell); border-radius: var(--corner); color: var(--ink); background: var(--cream); }
  .cells button:hover { background: var(--creamHover); }
  .end { font-size: 14px; font-weight: 600; }
  p { margin: 0; font-size: 13px; font-weight: 500; text-align: center; white-space: nowrap; }
  p b { color: var(--cream); }
  .hint { display: flex; align-items: center; gap: 4px; font-size: 13px; font-weight: 600; white-space: nowrap; }
  .pill { display: block; max-width: 60%; padding: 0 10px; border-radius: 15px; font-size: 13px; line-height: 28px; font-weight: 500; overflow: hidden; text-overflow: ellipsis; white-space: pre; background: var(--ink); box-shadow: inset 0 0 0 0.5px rgb(255 255 255 / 0.08); }
</style>
