<!-- A picture or video of Library ▸ Media, or a picture of its downloads, over the dimmed window (MediaPreviewWindow.swift; CraCore's MediaPreview). -->
<script lang="ts">
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import type { Command, LibraryState, MediaFile } from "./host";
  import Icon from "./Icon.svelte";
  import { closeEase, fileMenu, inPanel, look, onto, openEase, panelIn, thumbnail, whole, type Box, type Size } from "./media";
  import MediaPicture from "./MediaPicture.svelte";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { library, path, from, width, height, still, send, open, close }: {
    library: LibraryState | undefined; path: string; from: DOMRect; width: number; height: number;
    /** A menu is over it and has the keys. */
    still: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void; close: () => void;
  } = $props();
  const P = look.preview, boxOf = (r: DOMRect): Box => ({ x: r.x, y: r.y, w: r.width, h: r.height });
  const files = $derived((library?.page === "downloads" ? library.pictures : library?.media?.files) ?? []);
  /** A downloaded one is anywhere: the engine draws it, as in its row, and gives the files of Media's folders alone. */
  const source = (f: MediaFile) => (library?.page === "downloads" ? thumbnail(f, 1024) : whole(f));
  // svelte-ignore state_referenced_locally
  const first = path;
  let shown = $state(first), last = 0;
  const at = $derived(files.findIndex((f) => f.path === shown)), found = $derived(files[at]);
  /** The last one it had, for the way out. */
  let file = $state.raw<MediaFile>();
  // svelte-ignore state_referenced_locally
  let size = $state<Size>({ w: from.width, h: from.height });
  const panel = $derived(panelIn(width, height)), media = $derived(inPanel(size, panel));
  let sheet = $state<HTMLElement>(), dim = $state<HTMLElement>();
  /** Nothing to blur of it. */
  let unseen = $state("");
  let closing = false, entrance: Animation | undefined;

  $effect.pre(() => {
    if (found) { file = found; last = at; return; }
    // Hidden: the next one shows, or nothing is left.
    const next = files[Math.min(last, files.length - 1)];
    if (next) shown = next.path; else untrack(leave);
  });
  function step(by: number) {
    const next = files[at + by];
    if (next) shown = next.path;
    if (library?.more && at + by > files.length - 10) send({ do: "library", title: "more" });
  }
  function openInApp() { send({ do: "library", title: "mediaOpen", url: file!.path }); leave(); }

  $effect(() => untrack(() => {
    if (!sheet?.animate) return;
    const grow = moves() ? onto(boxOf(from), panel, media) : undefined, how = { duration: P.open * 1000, easing: openEase };
    dim!.animate([{ opacity: 0 }, { opacity: 1 }], how);
    entrance = sheet.animate([{ opacity: grow ? 0.6 : 0, ...(grow ? { transform: grow } : {}) }, { opacity: 1, ...(grow ? { transform: "none" } : {}) }], how);
  }));
  /** Back onto its tile when the picture is the one it opened with and the tile is in sight; else it shrinks a little. */
  function leave() {
    if (closing) return;
    closing = true;
    if (!sheet?.animate) return close();
    const tile = shown === first ? [...document.querySelectorAll<HTMLElement>("[data-media]")].find((e) => e.dataset.media === first) : undefined;
    const r = tile?.getBoundingClientRect(), list = tile?.closest(".scroll, .list")?.getBoundingClientRect(), seen = r && list && r.bottom > list.top && r.top < list.bottom;
    const back = moves() && seen ? onto(boxOf(r), panel, media) : undefined, ms = P.close * 1000, travel = back ? 0.8 : 1, keep = { fill: "forwards" as const };
    entrance?.cancel();
    sheet.animate([{ transform: "none", clipPath: "inset(0px)" }, { transform: back ?? (moves() ? "scale(0.96)" : "none"),
      clipPath: back ? `inset(${media.y}px ${panel.w - media.x - media.w}px ${panel.h - media.y - media.h}px ${media.x}px)` : "inset(0px)" }], { ...keep, duration: ms * travel, easing: closeEase });
    sheet.animate([{ opacity: 1 }, { opacity: 0 }], { ...keep, delay: back ? ms * travel : 0, duration: back ? ms * (1 - travel) : ms });
    dim!.animate([{ opacity: 1 }, { opacity: 0 }], { ...keep, duration: ms }).onfinish = close;
  }
  /** Space closes a picture, as Quick Look; a video keeps it for play and pause. */
  function key(event: KeyboardEvent) {
    if (still || closing || event.ctrlKey || event.altKey || event.metaKey) return;
    if (event.key === "Escape") leave();
    else if (event.key === "ArrowLeft") step(-1);
    else if (event.key === "ArrowRight") step(1);
    else if (event.key === " " && !file?.video) leave();
    else return;
    event.preventDefault();
    event.stopPropagation();
  }
  function more(event: MouseEvent) {
    const r = (event.currentTarget as HTMLElement).getBoundingClientRect();
    open(fileMenu(file!, library!.media!), r.left, r.bottom + 4);
  }
  const ready = (w: number, h: number) => { if (w && h) size = { w, h }; };
  /** Blurred as the Mac blurs it: by 24 points of a copy 256 wide. */
  const blur = $derived(24 * Math.max(panel.w, (panel.h * size.w) / size.h) / 256);
</script>

<svelte:window onkeydowncapture={key} />
<div class="over" role="dialog" aria-modal="true" aria-label={file?.name}>
  <div class="dim" role="presentation" bind:this={dim} onpointerdown={leave}></div>
  {#if file}
    <div class="panel" bind:this={sheet} style:left="{panel.x}px" style:top="{panel.y}px" style:width="{panel.w}px" style:height="{panel.h}px" style:border-radius="{P.corner}px">
      {#key `${file.stamp} ${file.path}`}{#if unseen !== file.path}<div class="back" style:filter="blur({blur}px)"><MediaPicture {file} failed={() => (unseen = file!.path)} /></div>{/if}{/key}
      <div class="wash"></div>
      <header style:height="{P.header}px">
        <button class="leave" style:left="9px" style:width="30px" aria-label={t("Close")} onclick={leave}><Icon name="close" size={17} line={2} /></button>
        <button class="turn" style:left="46px" style:width="28px" aria-label={t("Previous")} disabled={at <= 0} onclick={() => step(-1)}><Icon name="chevron" size={18} line={2} /></button>
        <button class="turn next" style:left="78px" style:width="28px" aria-label={t("Next")} disabled={at >= files.length - 1} onclick={() => step(1)}><Icon name="chevron" size={18} line={2} /></button>
        <strong>{file.name}</strong><span>{file.age}</span>
        <div>
          <button class="filled" style:width="36px" aria-label={t("More")} onclick={more}><Icon name="more" size={17} /></button>
          <button class="filled open" onclick={openInApp}>{t("Open")}<svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M2 10 10 2M3.8 2H10v6.2" /></svg></button>
        </div>
      </header>
      {#key `${file.stamp} ${file.path}`}
        {#if file.video}<!-- svelte-ignore a11y_media_has_caption, a11y_autoplay --><video src={whole(file)} autoplay controls style:left="{media.x}px" style:top="{media.y}px" style:width="{media.w}px" style:height="{media.h}px"
          onloadedmetadata={(e) => ready(e.currentTarget.videoWidth, e.currentTarget.videoHeight)}></video>
        {:else}<img class="picture" src={source(file)} alt={file.name} draggable="false" style:left="{media.x}px" style:top="{media.y}px" style:width="{media.w}px" style:height="{media.h}px"
          onload={(e) => { const i = e.currentTarget as HTMLImageElement; ready(i.naturalWidth, i.naturalHeight); }} />{/if}
      {/key}
    </div>
  {/if}
</div>

<style>
  .over { position: absolute; inset: 0; z-index: 4; }
  .dim { position: absolute; inset: 0; background: rgb(0 0 0 / 0.45); }
  .panel { position: absolute; overflow: hidden; background: rgb(209 209 209); }
  .back { position: absolute; inset: 0; --fit: cover; }
  .wash { position: absolute; inset: 0; background: rgb(255 255 255 / 0.28); }
  header { position: absolute; inset: 0 0 auto; box-sizing: border-box; display: flex; align-items: center; gap: 8px; padding: 0 7px 0 112px; font-size: 13px; line-height: 17px; color: rgb(255 255 255 / 0.55); background: rgb(46 56 66 / 0.42); }
  header strong { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; font-weight: 600; color: rgb(255 255 255 / 0.92); }
  header span { flex: none; }
  header div { display: flex; flex: none; gap: 8px; margin-left: auto; }
  header button { display: grid; place-items: center; height: 30px; border-radius: 8px; color: rgb(255 255 255 / 0.9); }
  header > button { position: absolute; top: 8px; }
  :global(.rightClose) header { padding: 0 45px 0 75px; }
  :global(.rightClose) .leave { left: auto !important; right: 7px; }
  :global(.rightClose) .turn { left: 9px !important; }
  :global(.rightClose) .turn.next { left: 41px !important; }
  header button:disabled { opacity: 0.35; }
  header button:hover:not(:disabled) { background: rgb(255 255 255 / 0.1); }
  header .filled { background: rgb(255 255 255 / 0.14); }
  header .filled:hover { background: rgb(255 255 255 / 0.24); }
  header .open { display: flex; align-items: center; gap: 6px; padding: 0 12px; font-weight: 600; }
  .turn :global(svg) { rotate: 90deg; }
  .next :global(svg) { rotate: -90deg; }
  .picture, video { position: absolute; border-radius: 4px; }
</style>
