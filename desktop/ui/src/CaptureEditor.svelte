<!-- Capture ▸ Edit (CaptureEditor.swift): the page dark, the capture in a card in the middle with an easel's tools over it. A press beside the
     card puts the drawing into the capture and takes the card back to it; Escape leaves it open. -->
<script lang="ts">
  import { onMount, untrack } from "svelte";
  import type { Box } from "./capture";
  import look from "./capture.json";
  import { card, flattened, glide, glideMs, over } from "./captureEditor";
  import Easel from "./Easel.svelte";
  import type { Command, EaselState } from "./host";
  import { t } from "./l10n";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { editor, image, from, page, send, open, done }: {
    editor: EaselState; image: HTMLCanvasElement; /** Where the capture shows. */ from: Box; page: Box; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
    /** With what was drawn; nothing: the capture as it was. */ done: (drawn?: HTMLCanvasElement) => void;
  } = $props();
  const e = look.editor, url = untrack(() => image.toDataURL("image/png"));
  const at = $derived(card({ w: image.width, h: image.height }, page));
  let veil: HTMLElement, sheet: HTMLElement, closing = $state(false);
  let running: Animation[] = [];

  /** The card between the capture and the middle, and the veil with it; interrupted, each goes on from where it is. */
  function slide(out: boolean) {
    const there = running.length ? [getComputedStyle(sheet).transform, getComputedStyle(veil).opacity] : out ? [over(at, from), "0"] : ["none", "1"];
    const to = out ? ["none", "1"] : [over(at, from), "0"];
    for (const each of running) each.cancel();
    const how = { duration: glideMs, easing: glide, fill: out ? "none" as const : "forwards" as const };
    running = [sheet.animate({ transform: [there[0]!, to[0]!] }, how), veil.animate({ opacity: [there[1]!, to[1]!] }, how)];
    for (const each of running) each.onfinish = () => { if (out) running = []; };
  }
  async function finish() {
    if (closing) return;
    closing = true;
    // What was being typed is told before it is drawn.
    if (document.activeElement instanceof HTMLElement) document.activeElement.blur();
    const items = editor.board.items.filter((i) => i.kind !== "text" || i.text);
    const drawn = items.length ? await flattened(image, items, at, editor.folder, sheet) : undefined;
    if (moves()) {
      slide(false);
      await new Promise((later) => setTimeout(later, e.seconds * 1000));
    }
    done(drawn);
  }
  onMount(() => { if (moves()) slide(true); });
</script>

<!-- svelte-ignore a11y_no_static_element_interactions -->
<div class={["editor", { closing }]} role="dialog" aria-label={t("Edit Capture")} tabindex="-1" onpointerdown={(ev) => { ev.stopPropagation(); if (ev.button === 0 && !sheet.contains(ev.target as Node)) void finish(); }} onpointermove={(ev) => ev.stopPropagation()} onpointerup={(ev) => ev.stopPropagation()}
  onwheel={(ev) => { ev.preventDefault(); ev.stopPropagation(); }}>
  <div class="dark" bind:this={veil!} style:opacity={closing && !moves() ? 0 : undefined} style:background="rgb(0 0 0 / {e.veil})"></div>
  <div class="card" bind:this={sheet!} style:left="{at.x}px" style:top="{at.y}px" style:width="{at.w}px" style:height="{at.h}px" style:border-radius="{e.radius}px">
    <img src={url} alt="" draggable="false" />
    <Easel easel={editor} flat {send} {open} />
  </div>
</div>

<style>
  .editor, .dark { position: absolute; inset: 0; outline: 0; }
  .editor { cursor: default; }
  .closing { pointer-events: none; }
  .card { position: absolute; overflow: hidden; transform-origin: 0 0; }
  img { position: absolute; inset: 0; width: 100%; height: 100%; }
</style>
