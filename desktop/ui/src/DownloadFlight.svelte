<!-- A download's glyph thrown from the pointer at the Library button (DownloadFlight.swift): a navy disc with a light ring and
     an arrow, over the page, which keeps the pointer. -->
<script lang="ts">
  import { onMount } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import { bin as stands, flight as look, thrown } from "./flight";
  import type { DownloadFlight } from "./host";
  import { moves } from "./motion";

  let { flight, cover, to, size, landed }: { flight: DownloadFlight; cover: (...moves: unknown[]) => Attachment<HTMLElement>; /** In the Library button's place, and its diameter there. */ to?: { x: number; y: number }; size?: number; landed?: () => void } = $props();
  let node = $state<HTMLElement>();
  let flies = $state(moves());
  onMount(() => {
    const bin = to ? undefined : document.querySelector("[data-library]")?.getBoundingClientRect();
    const at = to ?? (bin && { x: bin.x + bin.width / 2 + stands.x, y: bin.y + bin.height / 2 + stands.y });
    if (!flies || !at || !node) { flies = false; landed?.(); return; }
    const path = thrown(flight, at, size), from = performance.now();
    let frame = 0;
    const step = () => {
      const p = (performance.now() - from) / 1000 / path.duration;
      if (p >= 1 || !node) { flies = false; landed?.(); return; }
      const it = path.at(p);
      node.style.opacity = `${it.opacity}`;
      node.style.transform = `translate(${it.x - look.top / 2}px, ${it.y - look.top / 2}px) scale(${it.size / look.top}) rotate(${it.turn}deg)`;
      frame = requestAnimationFrame(step);
    };
    step();
    return () => cancelAnimationFrame(frame);
  });
</script>

{#if flies}<i class="cover" {@attach cover()}></i>
  <div class="flight" bind:this={node} aria-hidden="true"><svg width={look.top} height={look.top} viewBox="0 0 48 48" fill="none"><circle cx="24" cy="24" r="22.750" fill="rgb(4 7 42)" stroke="rgb(239 239 255)" stroke-width={look.ring} /><path d="M24 15v17.500M16.800 25.500l7.200 7.200 7.200-7.200" stroke="rgb(239 239 255)" stroke-width="2.800" stroke-linecap="round" stroke-linejoin="round" /></svg></div>{/if}

<style>
  .cover { position: absolute; width: 0; height: 0; }
  .flight { position: absolute; z-index: 7; left: 0; top: 0; width: 48px; height: 48px; opacity: 0; pointer-events: none; filter: drop-shadow(0 0 9px rgb(26 107 217 / 0.55)); }
</style>
