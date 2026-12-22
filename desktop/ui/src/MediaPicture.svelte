<!-- A file of Library ▸ Media, small: a picture from the engine, a video's own first frame, which it has while it is near the window. -->
<script lang="ts">
  import type { MediaFile } from "./host";
  import { thumbnail, whole } from "./media";

  let { file, sized, failed }: { file: MediaFile; sized?: (w: number, h: number) => void; failed: () => void } = $props();
  let near = $state(false);
  function watch(node: HTMLElement) {
    if (!("IntersectionObserver" in window)) { near = true; return; }
    const eye = new IntersectionObserver((all) => (near = all.at(-1)!.isIntersecting), { rootMargin: "200px" });
    eye.observe(node);
    return () => eye.disconnect();
  }
</script>

{#if file.video}<span {@attach watch}>{#if near}<!-- svelte-ignore a11y_media_has_caption --><video src={whole(file)} muted preload="metadata" tabindex="-1" disablepictureinpicture
    onloadedmetadata={(e) => { const { videoWidth: w, videoHeight: h } = e.currentTarget; if (w && h) sized?.(w, h); else failed(); }} onerror={failed}></video>{/if}</span>
{:else}<img src={thumbnail(file)} alt="" draggable="false" loading="lazy" onerror={failed}
    onload={(e) => { const { naturalWidth: w, naturalHeight: h } = e.currentTarget as HTMLImageElement; if (w && h) sized?.(w, h); }} />{/if}

<style>
  span, img, video { display: block; width: 100%; height: 100%; pointer-events: none; object-fit: var(--fit, fill); }
</style>
