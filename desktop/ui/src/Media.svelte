<!-- Library ▸ Media: the grid, and the card until Show Media is pressed (LibraryMedia.swift; its measures). -->
<script lang="ts">
  import ScrollEdge from "./ScrollEdge.svelte";
  import { t } from "./l10n";
  import type { Command, LibraryState, MediaFile, MediaState } from "./host";
  import { fileMenu, icon, inTile, look, overhang, tileSide, type Size } from "./media";
  import { takesFile } from "./fileDrag";
  import Icon from "./Icon.svelte";
  import MediaPicture from "./MediaPicture.svelte";
  import type { MenuItem } from "./menus";

  let { library, media, dark, send, open, show, scrolled }: {
    library: LibraryState; media: MediaState; dark: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
    show: (path: string, from: DOMRect) => void; scrolled: (event: Event) => void;
  } = $props();
  const G = look.grid;
  let width = $state(304), high = $state(600);
  const side = $derived(tileSide(width)), room = $derived(overhang(side));
  /** Each picture's own size once it is there, and those the engine couldn't draw: its icon, then nothing. */
  const sizes = $state<Record<string, Size>>({}), bare = $state<Record<string, number>>({});
  const key = (file: MediaFile) => `${file.stamp} ${file.path}`;
  function menu(event: MouseEvent, file: MediaFile) { event.preventDefault(); open(fileMenu(file, media), event.clientX, event.clientY); }
  const picked = (event: MouseEvent, file: MediaFile) => show(file.path, (event.currentTarget as HTMLElement).querySelector("[data-media]")!.getBoundingClientRect());
  let list = $state<HTMLElement>();
</script>

{#if !media.enabled && !media.closed}
  <div class={["welcome", { dark }]} bind:clientHeight={high}>
    <div class="rows" aria-hidden="true">
      <b>{t("Today")}</b>{#each { length: 5 } as _, i (i)}<i></i>{/each}
      <b>{t("Yesterday")}</b>{#each { length: Math.max(0, Math.trunc(high / 60) - 5) } as _, i (i)}<i></i>{/each}
    </div>
    <div class="card">
      <button class="shut" aria-label={t("Close")} onclick={() => send({ do: "library", title: "mediaClosed" })}><Icon name="close" size={13} line={2} /></button>
      <svg class="photos" width="43" height="36" viewBox="0 0 43 36" fill="none" stroke="url(#photos)" stroke-width="3.2" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true">
        <defs><linearGradient id="photos" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="43" y2="36"><stop stop-color="rgb(178 135 204)" /><stop offset="1" stop-color="rgb(122 120 232)" /></linearGradient></defs>
        <path d="M7.200 28 5.900 28.200Q4.500 28.200 4.200 26.800L1.700 10.500Q1.500 8 4 7.400L28 1.900Q31 1.400 31.800 4.200L32.400 7" />
        <rect x="11.600" y="10.600" width="29.800" height="23.800" rx="3.200" /><circle cx="21.300" cy="18.600" r="3.300" fill="url(#photos)" stroke="none" />
        <path d="M13 33V29.500L19 24.500 22.500 27 31.500 20 40 27V33Z" fill="url(#photos)" stroke="none" /></svg>
      <strong>{t("Your Media in the Library")}</strong>
      <p>{t("Quickly grab screenshots, images, and videos from your computer by showing them in the Cra Library!")}</p>
      <button class="show" onclick={() => send({ do: "library", title: "mediaOn", on: true })}>{t("Show Media")}</button>
      <small><svg width="11" height="13" viewBox="0 0 11 13" aria-hidden="true"><path d="M5.500.6Q7.500 2 10.400 2.200V6.500Q10.400 10.800 5.500 12.400.6 10.800.6 6.500V2.200Q3.500 2 5.500.6Z" fill="none" stroke="currentColor" /><path d="M4.300 6V5a1.200 1.200 0 0 1 2.400 0V6" fill="none" stroke="currentColor" stroke-width=".8" /><rect x="3.300" y="5.700" width="4.400" height="3.500" rx=".7" fill="currentColor" /></svg>
        <span>{t("Media never leaves your computer and is not viewable by anyone but you.")}</span></small>
    </div>
  </div>
{:else}
  <div class="scroll" bind:this={list} bind:clientWidth={width} onscroll={scrolled} style:margin-top="{14 - room}px" style:margin-left="-{G.viewportOffset}px">
    <div class="grid" style:padding="{room}px {G.inset}px {G.bottomPadding}px" style:grid-template-columns="{side}px {side}px" style:column-gap="{G.gap}px" style:row-gap="{G.rowGap}px"
      style:--grow={G.hoverScale} style:--time="{G.hoverDuration}s">
      {#each media.files as file (file.path)}
        {const box = $derived(inTile(side, sizes[key(file)]))}
        <button class="tile" title={file.name} aria-label={file.name} style:height="{side}px" draggable="true" ondragstart={(e) => takesFile(e, e.currentTarget.querySelector(".picture"), 0, send, file.cloud ? undefined : { do: "library", title: "mediaDrag", url: file.path })} onclick={(e) => picked(e, file)} oncontextmenu={(e) => menu(e, file)}>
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
  <ScrollEdge {list} {dark} told={media} />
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
  /* [MediaOptInCard, MediaWelcomeLook] A preview's rows, never the person's files, and the card over them. */
  .welcome { --w: 0 0 0; position: relative; flex: 1; min-height: 0; overflow: auto; scrollbar-width: none; display: flex; }
  .welcome.dark { --w: 255 255 255; }
  .rows { position: absolute; left: 11px; right: 11px; top: 0; height: 100%; overflow: hidden; pointer-events: none; }
  .rows b { display: block; height: 27px; font-size: 12px; line-height: 15px; font-weight: 600; color: rgb(var(--w) / 0.38); }
  .rows i { display: block; height: 48px; margin-bottom: 12px; border-radius: 12px; background: rgb(var(--w) / 0.05); }
  .card { position: relative; flex: none; margin: auto; box-sizing: border-box; display: flex; flex-direction: column; align-items: center; width: 249px; padding: 31px 13.5px 14px; border-radius: 16px; color: rgb(var(--w) / 0.85);
    background: linear-gradient(to bottom right, rgb(224 145 186 / 0.08), rgb(66 102 250 / 0.08)), #fff; box-shadow: -9px -12px 22px rgb(245 140 163 / 0.5), 10px 13px 21px rgb(56 94 255 / 0.56), inset 0 0 0 0.5px rgb(145 124 218 / 0.5); }
  .dark .card { background: linear-gradient(to bottom right, rgb(224 145 186 / 0.08), rgb(66 102 250 / 0.08)), rgb(18 18 18); }
  .photos { flex: none; }
  .card strong { margin-top: 10px; font-size: 13px; line-height: 16px; font-weight: 700; }
  .card p { margin: 8px 0 0; font-size: 12.5px; line-height: 17px; letter-spacing: -0.2px; text-align: left; }
  .show { width: 100%; height: 41px; margin-top: 11px; border-radius: 8px; font-size: 14px; text-align: center; color: #fff; background: linear-gradient(100deg, rgb(224 145 186), rgb(66 102 250));
    box-shadow: 0 2px 5px rgb(0 0 255 / 0.18), inset 0 0 0 1px rgb(255 255 255 / 0.2); }
  .card small { display: flex; align-items: flex-start; gap: 6px; margin: 11px -2px 0; font-size: 11px; line-height: 14px; text-align: left; color: rgb(var(--w) / 0.425); }
  .card small svg { flex: none; }
  .shut { position: absolute; right: 14px; top: 14px; display: grid; place-items: center; width: 28px; height: 28px; }
  .none { position: absolute; left: 16px; right: 16px; top: calc(50% - 39px); display: flex; flex-direction: column; align-items: center; pointer-events: none; color: rgb(var(--i) / 0.25);
    animation: rise 0.36s linear(0, 0.109 8%, 0.339 16%, 0.587 24%, 0.796 32%, 0.943 40%, 1.044 50%, 1.076 60%, 1.068 70%, 1.046 80%, 1.023 90%, 1.007), show 0.14s cubic-bezier(0.33, 0, 0.3, 1); }
  .none strong { margin-top: 12px; font-size: 17px; line-height: 21px; font-weight: 600; color: rgb(var(--i) / 0.9); }
  .none p { max-width: 248px; margin: 7px 0 0; font-size: 14px; line-height: 17px; text-align: center; color: rgb(var(--i) / 0.7); }
  @keyframes rise { from { transform: translateY(18px); } }
  @keyframes show { from { opacity: 0; } }
  @media (prefers-reduced-motion: reduce) { .none { animation: none; } .tile { transition: none; } }
</style>
