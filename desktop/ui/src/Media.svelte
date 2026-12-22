<!-- Library ▸ Media: the grid, and the card until Show Media is pressed (LibraryMedia.swift; its measures). -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, LibraryState, MediaFile, MediaState } from "./host";
  import { fileMenu, icon, inTile, look, overhang, tileSide, type Size } from "./media";
  import MediaPicture from "./MediaPicture.svelte";
  import type { MenuItem } from "./menus";

  let { library, media, dark, send, open, show, scrolled }: {
    library: LibraryState; media: MediaState; dark: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
    show: (path: string, from: DOMRect) => void; scrolled: (event: Event) => void;
  } = $props();
  const G = look.grid;
  let width = $state(304);
  const side = $derived(tileSide(width)), room = $derived(overhang(side));
  /** Each picture's own size once it is there, and those the engine couldn't draw: its icon, then nothing. */
  const sizes = $state<Record<string, Size>>({}), bare = $state<Record<string, number>>({});
  const key = (file: MediaFile) => `${file.stamp} ${file.path}`;
  function menu(event: MouseEvent, file: MediaFile) { event.preventDefault(); open(fileMenu(file, media), event.clientX, event.clientY); }
  const picked = (event: MouseEvent, file: MediaFile) => show(file.path, (event.currentTarget as HTMLElement).querySelector("[data-media]")!.getBoundingClientRect());
</script>

{#if !media.enabled}
  <div class={["card", { dark }]}>
    <svg class="photos" width="35" height="29" viewBox="0 0 35 29" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">
      <path d="m7 21.2-1.8.3a2.6 2.6 0 0 1-3-2.200L1.3 7.400a2.6 2.6 0 0 1 2.2-3l16.8-2.500a2.6 2.6 0 0 1 3 2.200l.2 1.3" />
      <rect x="10.2" y="8.8" width="22.8" height="18.2" rx="2.9" /><circle cx="16" cy="14.3" r="1.9" fill="currentColor" stroke="none" /><path d="m11 24 5.8-5.2 3.2 2.8 5.3-5.2 7 6.4" /></svg>
    <strong>{t("Your Media in the Library")}</strong>
    <p>{t("Quickly grab screenshots, images, and videos from your computer by showing them in the Cra Library!")}</p>
    <button onclick={() => send({ do: "library", title: "mediaOn", on: true })}>{t("Show Media")}</button>
    <small><svg width="7" height="9" viewBox="0 0 7 9" aria-hidden="true"><path d="M1.5 4V2.600a2 2 0 0 1 4 0V4" fill="none" stroke="currentColor" /><rect y="3.8" width="7" height="5.2" rx="1.2" fill="currentColor" /></svg>
      <span>{t("Media never leaves your computer and is not viewable by anyone but you.")}</span></small>
  </div>
{:else}
  <div class="scroll" bind:clientWidth={width} onscroll={scrolled} style:margin-top="{14 - room}px" style:margin-left="-{G.viewportOffset}px">
    <div class="grid" style:padding="{room}px {G.inset}px {G.bottomPadding}px" style:grid-template-columns="{side}px {side}px" style:column-gap="{G.gap}px" style:row-gap="{G.rowGap}px"
      style:--grow={G.hoverScale} style:--time="{G.hoverDuration}s">
      {#each media.files as file (file.path)}
        {const box = $derived(inTile(side, sizes[key(file)]))}
        <button class="tile" title={file.name} aria-label={file.name} style:height="{side}px" onclick={(e) => picked(e, file)} oncontextmenu={(e) => menu(e, file)}>
          <span class="rim" style:left="{box.x - G.frame}px" style:top="{box.y - G.frame}px" style:width="{box.w + 2 * G.frame}px" style:height="{box.h + 2 * G.frame}px" style:border-radius="{G.rimRadius}px"></span>
          <span class="picture" data-media={file.path} style:left="{box.x}px" style:top="{box.y}px" style:width="{box.w}px" style:height="{box.h}px">
            {#key key(file)}
              {#if !bare[key(file)] && !file.cloud}<MediaPicture {file} sized={(w, h) => (sizes[key(file)] = { w, h })} failed={() => (bare[key(file)] = 1)} />
              {:else if bare[key(file)] !== 2}<img src={icon(file)} alt="" draggable="false" loading="lazy"
                onload={(e) => { const { naturalWidth: w, naturalHeight: h } = e.currentTarget as HTMLImageElement; if (w && h) sizes[key(file)] = { w, h }; }} onerror={() => (bare[key(file)] = 2)} />{/if}
            {/key}
          </span>
          {#if file.video}<svg class="play" width="24" height="24" viewBox="0 0 24 24" fill="#fff" role="img" aria-label={t("Video")}><path d="M4.2 3.300c0-1.1 1.2-1.8 2.2-1.300l14 8.600c.9.6.9 1.9 0 2.500l-14 8.800c-1 .6-2.2-.1-2.2-1.200Z" /></svg>{/if}
        </button>
      {/each}
    </div>
  </div>
  {#if library.empty}
    <div class="none"><svg width="56" height="46" viewBox="0 0 56 46" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="M6 35.500H5A3.5 3.5 0 0 1 1.5 32V5A3.5 3.5 0 0 1 5 1.500h37A3.5 3.5 0 0 1 45.5 5v3" /><rect x="10" y="10" width="44.5" height="34" rx="4" /><circle cx="20.5" cy="20" r="3.4" /><path d="m11 40 11-10 6.5 5.500L39 25l15 13.5" /></svg>
      <strong>{library.empty.title}</strong>{#if library.empty.detail}<p>{library.empty.detail}</p>{/if}</div>
  {/if}
{/if}

<style>
  .scroll { flex: 1; min-height: 0; overflow-y: auto; scrollbar-width: none; }
  .grid { display: grid; }
  .tile { position: relative; border-radius: 12px; background: rgb(var(--i) / 0.04); transition: background var(--time) ease-out, scale var(--time) ease-out; }
  .tile:hover { z-index: 1; scale: var(--grow); background: rgb(var(--i) / 0.13); }
  .rim { position: absolute; background: #fff; box-shadow: 0 1px 6px rgb(0 0 0 / 0.18); }
  .picture { position: absolute; }
  .picture img { display: block; width: 100%; height: 100%; }
  .play { position: absolute; left: calc(50% - 12px); top: calc(50% - 12px); filter: drop-shadow(0 0 2px rgb(0 0 0 / 0.35)); }
  /* [MediaOptInCard] */
  .card { position: absolute; left: 50%; top: max(56px, calc(50% - 115px)); translate: -50% 0; box-sizing: border-box; display: flex; flex-direction: column; align-items: center; gap: 8px; width: 222px; padding: 16px;
    border-radius: 12px; text-align: center; color: rgb(0 0 0 / 0.85); background: #fff; box-shadow: 0 3px 20px rgb(0 0 0 / 0.15); }
  .card.dark { color: rgb(255 255 255 / 0.85); background: rgb(46 46 46); }
  .photos { margin-top: 4px; color: rgb(140 120 237); }
  .card strong { font-size: 13px; line-height: 16px; font-weight: 600; }
  .card p { margin: 0; font-size: 11.500px; line-height: 14px; opacity: 0.8; }
  .card button { width: 100%; height: 32px; margin-top: 4px; border-radius: 8px; font-size: 13px; font-weight: 500; text-align: center; color: #fff; background: linear-gradient(to right, rgb(217 140 204), rgb(102 107 242)); }
  .card small { display: flex; align-items: flex-start; gap: 4px; font-size: 10px; line-height: 13px; text-align: left; opacity: 0.6; }
  .card small svg { flex: none; margin-top: 1px; }
  .none { position: absolute; left: 16px; right: 16px; top: calc(50% - 39px); display: flex; flex-direction: column; align-items: center; pointer-events: none; color: rgb(var(--i) / 0.25);
    animation: rise 0.36s linear(0, 0.109 8%, 0.339 16%, 0.587 24%, 0.796 32%, 0.943 40%, 1.044 50%, 1.076 60%, 1.068 70%, 1.046 80%, 1.023 90%, 1.007), show 0.14s cubic-bezier(0.33, 0, 0.3, 1); }
  .none strong { margin-top: 12px; font-size: 17px; line-height: 21px; font-weight: 600; color: rgb(var(--i) / 0.9); }
  .none p { max-width: 248px; margin: 7px 0 0; font-size: 14px; line-height: 17px; text-align: center; color: rgb(var(--i) / 0.7); }
  @keyframes rise { from { transform: translateY(18px); } }
  @keyframes show { from { opacity: 0; } }
  @media (prefers-reduced-motion: reduce) { .none { animation: none; } .tile { transition: none; } }
</style>
