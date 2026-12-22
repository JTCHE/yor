<!-- FirstLaunchIntroView.swift: the show over the cover. No buttons; Esc ends it early. -->
<script lang="ts">
  import { density } from "./density.svelte";
  import { t } from "./l10n";
  import { colours, frame, type Frame, type Piece } from "./intro";
  import { order, pieces } from "./mark";
  let { cover = $bindable(), over }: { cover: Frame["cover"]; over: () => void } = $props();
  let now = $state.raw(frame(0)), canvas = $state<HTMLCanvasElement>();
  let started = 0, skipped: number | undefined;
  const seconds = () => (performance.now() - started) / 1000;
  $effect(() => {
    let next = 0;
    const draw = () => {
      now = frame(seconds(), skipped);
      cover = now.cover;
      if (now.ended) return over();
      paint(now);
      next = requestAnimationFrame(draw);
    };
    started = performance.now();
    next = requestAnimationFrame(draw);
    return () => cancelAnimationFrame(next);
  });
  /** brand/yor-mark.svg's own shades: the violet round the join, the arms along their length. */
  function shade(c: CanvasRenderingContext2D, i: number): CanvasGradient {
    const fill = i === 0 ? c.createRadialGradient(32, 8, 0, 32, 8, 58) : i === 1 ? c.createLinearGradient(11.8, 4, 21.2, 37) : c.createLinearGradient(51.4, 4, 39.2, 37);
    const stops: [number, string][] = i === 0 ? [[0.305, "#a05ad9"], [0.5, "#7948cf"], [0.5, "#351990"], [0.75, "#351990"], [1, "#5129b4"]]
      : i === 1 ? [[0.11, "#325fff"], [0.4, "#103ddf"], [0.86, "#0c32c3"], [1, "#103ddf"]] : [[0.17, "#fe8cdf"], [0.66, "#f660c8"], [1, "#ea50bd"]];
    for (const [place, colour] of stops) fill.addColorStop(place, colour);
    return fill;
  }
  function paint(f: Frame) {
    const c = canvas?.getContext("2d");
    if (!c) return;
    const k = canvas!.width / 928;
    c.setTransform(k, 0, 0, k, 0, 0);
    c.clearRect(0, 0, 928, 544);
    c.lineCap = c.lineJoin = "round";
    f.dots.forEach((dot, i) => {
      c.strokeStyle = c.fillStyle = colours[i]!;
      if (dot.rippleOpacity > 0) { c.globalAlpha = dot.rippleOpacity; c.lineWidth = 1.5; c.beginPath(); c.arc(dot.x, dot.y, dot.ripple, 0, 7); c.stroke(); }
      if (dot.opacity > 0 && dot.size > 0) { c.globalAlpha = dot.opacity; c.beginPath(); c.arc(dot.x, dot.y, dot.size / 2, 0, 7); c.fill(); }
    });
    // Every white outline first, then the shapes over them; a shape takes its own colours as it leaves its dot's.
    const shapes = f.pieces.map((p, i) => ({ p, i, path: new Path2D(pieces[i]) })), at = (p: Piece) => c.setTransform(k * p.scale, 0, 0, k * p.scale, k * p.x, k * p.y);
    for (const { p, path } of shapes) { at(p); c.globalAlpha = p.grown; c.strokeStyle = "#fff"; c.lineWidth = 4; c.stroke(path); }
    for (const i of f.pieces.length ? order : []) {
      const { p, path } = shapes[i]!;
      at(p);
      c.globalAlpha = 1; c.fillStyle = colours[i]!; c.fill(path);
      c.globalAlpha = p.grown; c.fillStyle = shade(c, i); c.fill(path);
    }
    c.setTransform(k, 0, 0, k, 0, 0);
    c.globalAlpha = 1;
  }
</script>

<svelte:window onkeydowncapture={(e) => { if (e.key === "Escape" && skipped === undefined) { e.preventDefault(); e.stopPropagation(); skipped = seconds(); } }} />
<div class="stage" style:opacity={now.stage}></div>
<canvas bind:this={canvas} width={928 * density()} height={544 * density()} style:opacity={now.show} aria-label={t("Welcome to Cra")}></canvas>

<style>
  .stage { position: absolute; left: 451px; top: 0; width: 477px; height: 544px; background: var(--back); }
  canvas { position: absolute; inset: 0; width: 928px; height: 544px; pointer-events: none; }
</style>
