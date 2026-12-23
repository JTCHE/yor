<!-- The Library button that comes in over the page's bottom corner for a download to land on while the sidebar, with its own, is
     hidden (DownloadLandingPanel.swift). The page keeps its width. -->
<script lang="ts">
  import { onMount } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import DownloadFlight from "./DownloadFlight.svelte";
  import { landing as look } from "./flight";
  import type { Command, DownloadFlight as Flight } from "./host";
  import { t } from "./l10n";
  import LibraryButton from "./LibraryButton.svelte";
  import { moves } from "./motion";

  let { flight, page, right, cover, send, gone }: {
    flight?: Flight; /** The page's frame. */ page: DOMRect; right: boolean; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; gone: () => void;
  } = $props();
  const away = $derived((look.inset + look.size + 16) * (right ? 1 : -1));
  let node = $state<HTMLElement>();
  let badged = $state(false), hovering = false;
  let leaving: ReturnType<typeof setTimeout> | undefined;
  function slide(coming: boolean, then?: () => void): void {
    const way = [{ translate: `${away}px 0` }, { translate: "0 0" }];
    const run = moves() ? node?.animate?.(coming ? way : way.reverse(), { duration: look.slide, easing: coming ? "ease-out" : "ease-in", fill: "forwards" }) : undefined;
    if (!then) return;
    if (run) run.onfinish = then; else then();
  }
  // Under the pointer it waits: someone is about to click it.
  const leave = (after: number) => { clearTimeout(leaving); leaving = setTimeout(() => { if (hovering) leave(500); else slide(false, gone); }, after); };
  const landed = () => { badged = true; leave(look.stays); };
  onMount(() => { slide(true); return () => clearTimeout(leaving); });
  // Another on its way keeps the button; the same one told again does not.
  const n = $derived(flight?.n);
  $effect.pre(() => { if (n) clearTimeout(leaving); });
  const centre = $derived({ x: right ? page.right - look.inset - look.size + look.badgeX : page.left + look.inset + look.size - look.badgeX, y: page.bottom - look.inset - look.size + look.badgeY });
</script>

<div class="landing" bind:this={node} style:left="{right ? page.right - look.inset - look.size : page.left + look.inset}px" style:top="{page.bottom - look.inset - look.size}px" style:width="{look.size}px" style:height="{look.size}px"
  style:border-radius="{look.corner}px" style:background={look.fill} role="presentation" {@attach cover(page.left, page.bottom, right)} onpointerenter={() => (hovering = true)} onpointerleave={() => (hovering = false)}>
  <LibraryButton dark label={t("View Library")} press={() => { gone(); send({ do: "library", title: "show", url: "downloads" }); }} />
  {#if badged}<svg class="badge" style:left="{right ? look.badgeX : look.size - look.badgeX}px" style:top="{look.badgeY}px" width={look.badge} height={look.badge} viewBox="0 0 48 48" fill="none" aria-hidden="true"><circle cx="24" cy="24" r="22.300" fill="rgb(4 7 42)" stroke="rgb(239 239 255)" stroke-width="3.400" /><path d="M24 14v19M15.500 25l8.500 8.500 8.500-8.500" stroke="#fff" stroke-width="4.500" stroke-linecap="round" stroke-linejoin="round" /></svg>{/if}
</div>
{#if flight}{#key flight.n}<DownloadFlight {flight} {cover} to={centre} size={look.badge} {landed} />{/key}{/if}

<style>
  .landing { position: absolute; z-index: 6; display: grid; place-items: center; box-shadow: 0 0 6px rgb(0 0 0 / 0.25); }
  .landing > :global(button) { position: absolute; inset: 0; width: 100%; height: 100%; display: grid; place-items: center; }
  .badge { position: absolute; translate: -50% -50%; pointer-events: none; }
</style>
