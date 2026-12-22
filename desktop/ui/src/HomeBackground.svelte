<!-- What is behind the home page (HomeBackgroundView): one of Cra's pictures, drawn, or the person's own, and the veil over it. -->
<script lang="ts" module>
  /** The last picture the shell gave, by its file. */
  let kept: { file: string; data: string } | undefined;
</script>
<script lang="ts">
  import { density } from "./density.svelte";
  import { draw, home, mean } from "./home";
  import type { Command, HomeState } from "./host";

  let { background, veil, send }: { background: NonNullable<HomeState["background"]>; veil?: string; send: (c: Command) => void } = $props();
  let canvas = $state<HTMLCanvasElement>();
  let width = $state(0), height = $state(0);
  let grain = $state.raw<HTMLImageElement>();
  let data = $state<string>();
  const image = new Image();
  image.onload = () => (grain = image);
  image.src = "./grain/sand.png";

  let told = "";
  const tell = (what: string, colour?: number[]) => {
    if (!colour || told === (told = what)) return;
    send(home("mean", { x: colour[0], y: colour[1], width: colour[2] }));
  };
  const drawn = $derived(!background.file);
  $effect(() => {
    if (!drawn || !canvas || !width || !height) return;
    const { kind, colors } = background, pen = canvas.getContext("2d"), scale = density();
    if (!pen) return;
    Object.assign(canvas, { width: Math.round(width * scale), height: Math.round(height * scale) });
    pen.setTransform(scale, 0, 0, scale, 0, 0);
    draw(kind, colors, pen, width, height, grain);
    tell(`${kind} ${colors}`, mean(width, height, (p) => draw(kind, colors, p, width, height)));
  });
  // The bytes come once, when asked for.
  $effect(() => {
    const { file, data: given } = background;
    if (!file) return;
    if (given) { kept = { file, data: given }; send(home("havePicture")); }
    if (kept?.file === file) data = kept.data; else { data = undefined; send(home("wantPicture")); }
  });
  function shown(event: Event) {
    const img = event.currentTarget as HTMLImageElement, { naturalWidth: w, naturalHeight: h } = img;
    tell(background.file!, mean(w, h, (p) => p.drawImage(img, 0, 0, w, h)));
  }
</script>

<div class="background" bind:clientWidth={width} bind:clientHeight={height} data-background={background.kind}>
  {#if drawn}<canvas bind:this={canvas}></canvas>{:else if data}<img src="data:image/jpeg;base64,{data}" alt="" onload={shown} />{/if}
  {#if veil}<i style:background={veil}></i>{/if}
</div>

<style>
  .background { position: absolute; inset: 0; overflow: hidden; border-radius: inherit; pointer-events: none; }
  canvas, img, i { position: absolute; inset: 0; width: 100%; height: 100%; }
  img { object-fit: cover; }
</style>
