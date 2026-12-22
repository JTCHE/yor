<!-- FirstLaunchIntroView.swift: the show over the cover. No buttons; Esc ends it early. -->
<script lang="ts">
  import { density } from "./density.svelte";
  import { t } from "./l10n";
  import { colours, frame, type Frame } from "./intro";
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
    const line = (points: [number, number][], width: number, colour: string) => { c.lineWidth = width; c.strokeStyle = colour; c.beginPath(); for (const [x, y] of points) c.lineTo(x, y); c.stroke(); };
    // Every white outline first, then the colours multiplied over them.
    for (const s of f.strokes) if (s.outlineOpacity > 0) { c.globalAlpha = s.outlineOpacity; line(s.points, s.outline, "#fff"); }
    c.globalCompositeOperation = "multiply";
    f.strokes.forEach((s, i) => { c.globalAlpha = 0.92 + 0.08 * (1 - s.outlineOpacity); line(s.points, s.width, colours[i]!); });
    c.globalCompositeOperation = "source-over";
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
