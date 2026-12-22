<!-- Capture in Portrait Mode's popover (PortraitCapturePopover.swift), hung off the page's left edge, and the image it makes. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import mono from "../../../resources/brand/cra-mark-mono.png?url";
  import { framed, knobAt, png, previewed, slid } from "./capture";
  import look from "./capture.json";
  import type { Command, PortraitState } from "./host";
  import { t } from "./l10n";

  let { portrait, at, width, height, send }: { portrait: PortraitState; at: { x: number; y: number; w: number; h: number }; width: number; height: number; send: (c: Command) => void } = $props();
  const p = look.portrait, [wide = 0, tall = 0] = p.size, tail = 13;
  const does = (title: "website" | "color" | "watermark" | "close", x?: number) => send({ do: "portrait", title, n: portrait.n, ...(x === undefined ? {} : { x }) });
  const colours = $derived(portrait.look), page = $derived({ w: portrait.size[0], h: portrait.size[1] }), small = $derived(previewed(page));
  /** On the page's left, else just inside it. */
  const outside = $derived(at.x - wide - tail >= 8), left = $derived(Math.min(outside ? at.x - wide - tail : at.x + tail, width - wide - 8));
  const top = $derived(Math.max(8, Math.min(at.y + at.h / 2 - tall / 2, height - tall - 8)));
  /** Its axis is 12° under the horizontal, from corner to corner. */
  const ground = $derived(`linear-gradient(${90 + p.angle}deg, ${colours.leading}, ${colours.trailing})`);
  let slides = $state(false), node = $state<HTMLElement>(), image = $state<HTMLImageElement>();
  const slide = (e: PointerEvent) => does("color", slid(e.clientX - node!.getBoundingClientRect().x));

  const words = () => t("Captured with Cra"), font = () => getComputedStyle(document.body).fontFamily;
  /** The mark and the words, white: 32 px tall in its own size. */
  async function watermark(height: number) {
    const canvas = document.createElement("canvas"), ctx = canvas.getContext("2d")!, k = height / 32, type = `600 ${22 * k}px ${font()}`;
    ctx.font = type;
    [canvas.width, canvas.height] = [Math.ceil(41 * k + ctx.measureText(words()).width), height];
    const mark = new Image();
    mark.src = mono;
    await mark.decode();
    ctx.drawImage(mark, 0, 0, height, height);
    Object.assign(ctx, { font: type, textBaseline: "middle", fillStyle: "#000" });
    ctx.fillText(words(), 40 * k, height / 2);
    Object.assign(ctx, { globalCompositeOperation: "source-atop", fillStyle: "#fff" });
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    return canvas;
  }
  /** [PortraitCaptureRenderer.render]. */
  async function draw(image: HTMLImageElement, c: PortraitState["look"], size: { w: number; h: number }): Promise<HTMLCanvasElement> {
    await image.decode();
    const mark = c.mark ? await watermark(p.mark) : undefined, laid = framed(size, mark && mark.width / mark.height);
    const canvas = document.createElement("canvas"), ctx = canvas.getContext("2d")!, { w, h } = laid.canvas, a = (p.angle * Math.PI) / 180, length = w * Math.cos(a) + h * Math.sin(a), at = laid.page;
    [canvas.width, canvas.height] = [w, h];
    const ends = ctx.createLinearGradient(0, 0, length * Math.cos(a), length * Math.sin(a));
    ends.addColorStop(0, c.leading);
    ends.addColorStop(1, c.trailing);
    ctx.fillStyle = ends;
    ctx.fillRect(0, 0, w, h);
    const round = (by: number, r: number) => { ctx.beginPath(); ctx.roundRect(at.x - by, at.y - by, at.w + 2 * by, at.h + 2 * by, r); };
    ctx.fillStyle = `rgb(255 255 255 / ${p.frameAlpha})`;
    round(p.frame, p.frameRadius);
    ctx.fill();
    Object.assign(ctx, { strokeStyle: `rgb(255 255 255 / ${p.rimAlpha})`, lineWidth: p.rim });
    round(p.frame - p.rim / 2, p.frameRadius - p.rim / 2);
    ctx.stroke();
    ctx.save();
    round(0, p.pageRadius);
    ctx.clip();
    ctx.imageSmoothingQuality = "high";
    ctx.drawImage(image, at.x, at.y, at.w, at.h);
    ctx.restore();
    if (mark && laid.mark) { ctx.globalAlpha = p.markAlpha; ctx.drawImage(mark, laid.mark.x, laid.mark.y, laid.mark.w, laid.mark.h); }
    return canvas;
  }
  async function capture() {
    const n = portrait.n;
    // Closed at once: the click is the capture.
    const drawn = draw(image!, { ...colours }, page);
    does("close");
    send({ do: "captureDrawn", title: "portrait", n, text: await drawn.then(png, () => "") });
  }
</script>

<svelte:window onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) { e.preventDefault(); does("close"); } }} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) does("close"); }}>
  <div class="popover" role="dialog" aria-label={t("Capture in Portrait Mode")} bind:this={node} style:left="{left}px" style:top="{top}px" style:width="{wide}px" style:height="{tall}px" transition:fade={{ duration: 120 }}>
    <svg class={["tail", { outside }]} width={tail} height="26" viewBox="0 0 13 26" style:top="{Math.min(Math.max(at.y + at.h / 2 - top - 13, 14), tall - 40)}px" aria-hidden="true"><path d="M0 0c0 6 13 9.500 13 13S0 20 0 26Z" fill="currentColor" /></svg>
    <button class="take" style:left="{p.button[0]}px" style:top="{p.button[1]}px" style:width="{p.button[2]}px" style:height="{p.button[3]}px" onclick={capture}>{t("Capture in Portrait Mode")}</button>
    <div class="preview" style:left="{p.preview[0]}px" style:top="{p.preview[1]}px" style:width="{p.preview[2]}px" style:height="{p.preview[3]}px" style:border-radius="{p.previewRadius}px" style:background={ground}>
      <img bind:this={image} src="capture/{portrait.shot}.png" alt="" draggable="false" style:left="{small.x - p.preview[0]! - p.previewFrame}px" style:top="{small.y - p.preview[1]! - p.previewFrame}px" style:width="{small.w}px" style:height="{small.h}px" style:border-width="{p.previewFrame}px" />
    </div>
    <button class={["mark", { light: colours.light }]} style:left="{p.toggle[0]}px" style:top="{p.toggle[1]}px" style:width="{p.toggle[2]}px" style:height="{p.toggle[3]}px" style:--mark="url({mono})" aria-label={colours.mark ? t("Hide Watermark") : t("Show Watermark")} title={colours.mark ? t("Hide Watermark") : t("Show Watermark")}
      onclick={() => does("watermark")}><i></i>{#if !colours.mark}<svg width="20" height="20" viewBox="0 0 20 20" stroke="currentColor" stroke-width="1.500" stroke-linecap="round" aria-hidden="true"><path d="M19 1 1 19" /></svg>{/if}</button>
    <button class={["dot", { chosen: colours.website }]} style:left="{p.website - p.ring / 2}px" style:top="{p.middle - p.ring / 2}px" style:width="{p.ring}px" style:height="{p.ring}px" aria-label={t("Use Website Color")} aria-pressed={colours.website} onclick={() => does("website")}><i style:width="{p.dot}px" style:height="{p.dot}px" style:background={colours.site}></i></button>
    <div class="slider" role="slider" tabindex="0" aria-label={t("Color")} aria-valuemin="0" aria-valuemax="100" aria-valuenow={Math.round(colours.position * 100)} style:left="{p.slider[0]}px" style:top="{p.slider[1]}px" style:width="{p.slider[2]}px" style:height="{p.slider[3]}px" style:background="linear-gradient(to right, {p.stops.join(", ")})"
      onpointerdown={(e) => { if (e.button) return; slides = true; try { e.currentTarget.setPointerCapture(e.pointerId); } catch { /* over already */ } slide(e); }} onpointermove={(e) => { if (slides) slide(e); }} onpointerup={() => (slides = false)} onpointercancel={() => (slides = false)}
      onkeydown={(e) => { const by = { ArrowLeft: -0.05, ArrowRight: 0.05 }[e.key]; if (by) { e.preventDefault(); does("color", Math.min(1, Math.max(0, colours.position + by))); } }}>
      <i style:left="{knobAt(colours.position) - p.slider[0]! - p.knob / 2}px" style:width="{p.knob}px" style:height="{p.knob}px"></i></div>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  .popover { position: absolute; border-radius: 12px; color: light-dark(#232325, #dcdcdc); background: light-dark(#f4f4f5, #272728); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .popover > * { position: absolute; }
  .tail { left: -13px; rotate: 180deg; color: light-dark(#f4f4f5, #272728); }
  .tail.outside { left: 100%; rotate: none; }
  .take { border-radius: 7px; text-align: center; font-size: 13px; font-weight: 600; background: linear-gradient(light-dark(#fdfdfd, #363636), light-dark(#ededed, #212121)); box-shadow: inset 0 1px 0 light-dark(#fff, #69696a), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.31), #141115); }
  .take:hover { background: linear-gradient(light-dark(#fff, #3c3c3c), light-dark(#f2f2f2, #272727)); }
  .preview { overflow: hidden; }
  .preview img { position: absolute; border: 0 solid rgb(255 255 255 / 0.5); border-radius: 3.5px; background-clip: padding-box; }
  .mark { display: grid; place-items: center; border-radius: 8px; color: #fff; background: rgb(255 255 255 / 0.28); opacity: 0.5; transition: opacity 0.1s; }
  .mark.light { color: #000; background: rgb(0 0 0 / 0.28); }
  .mark:hover, .mark:focus-visible { opacity: 1; }
  .mark > * { grid-area: 1 / 1; }
  .mark i { width: 20px; height: 20px; background: currentColor; mask: var(--mark) center / contain no-repeat; }
  .dot { display: grid; place-items: center; border-radius: 50%; }
  .dot.chosen { background: #fff; }
  .dot i { border-radius: 50%; }
  .slider { border-radius: 6px; touch-action: none; }
  .slider i { position: absolute; top: 1px; border-radius: 50%; background: #fff; box-shadow: 0 0.5px 2px rgb(0 0 0 / 0.25); pointer-events: none; }
</style>
