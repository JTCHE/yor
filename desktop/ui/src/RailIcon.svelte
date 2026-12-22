<!-- One of the Library rail's icons (LibraryRailIconView.swift): plays once as its page is picked. -->
<script lang="ts">
  import { rail, sheet } from "./library";
  import { moves } from "./motion";

  let { name, selected, lines, inside }: { name: keyof typeof rail.icons; selected: boolean; lines: string; inside: string } = $props();
  type Part = { outline?: string; lines?: string; fills?: string; stroke: number; gap: number; at: number[][]; forms?: string[]; contour?: boolean };
  const BOX = rail.tile.box;
  const icon = $derived(rail.icons[name] as { end: number; parts: Part[] });
  let canvas = $state<HTMLCanvasElement>();
  let at = 0, playing = 0, was: boolean | undefined;

  $effect(() => {
    void lines, void inside, void canvas;
    const picked = was === false && selected;
    was = selected;
    if (picked && moves()) {
      cancelAnimationFrame(playing);
      const from = performance.now(), last = icon.end - 1;
      const step = () => {
        at = Math.min(last, Math.floor((performance.now() - from) * 0.06));
        draw();
        playing = at < last ? requestAnimationFrame(step) : 0;
      };
      step();
    } else draw();
  });
  $effect(() => () => cancelAnimationFrame(playing));

  // [LibraryRailIcons.draw] The insides first, then the lines, where a piece hides those behind it.
  function draw() {
    const on = canvas && sheet(canvas, BOX, BOX);
    if (!on) return;
    const { ctx, scale } = on;
    const place = (c: CanvasRenderingContext2D, [a, b, d, e, x, y]: number[]) => c.setTransform(a! * scale, b! * scale, d! * scale, e! * scale, x! * scale, y! * scale);
    const parts = icon.parts.map((p) => {
      const form = p.forms?.[at], outline = p.contour ? form : p.outline, strokes = form ?? p.lines, path = (d?: string) => (d ? new Path2D(d) : undefined);
      return { ...p, at: p.at[at]!, shown: p.at[at]![6]!, outline: path(outline), strokes: path(strokes), fills: path(p.fills) };
    }).filter((p) => p.shown > 0);
    if (selected) for (const p of parts) if (p.outline) {
      place(ctx, p.at);
      ctx.globalAlpha = p.shown;
      ctx.fillStyle = inside;
      ctx.fill(p.outline);
    }
    const layer = new OffscreenCanvas(1, 1), one = new OffscreenCanvas(1, 1), c = sheet(layer, BOX, BOX)!.ctx;
    for (const p of parts) {
      if (p.outline) {
        place(c, p.at);
        c.lineCap = c.lineJoin = "round";
        c.globalCompositeOperation = "destination-out";
        c.lineWidth = p.stroke + 2 * p.gap;
        c.fill(p.outline);
        if (c.lineWidth > 0 && p.stroke + 2 * p.gap > 0) c.stroke(p.outline);
        c.globalCompositeOperation = "source-over";
      }
      // Where two lines meet is no stronger than elsewhere.
      const s = sheet(one, BOX, BOX)!.ctx;
      place(s, p.at);
      s.lineCap = s.lineJoin = "round";
      s.strokeStyle = s.fillStyle = lines;
      if (p.fills) s.fill(p.fills, "evenodd"); // a panel and its opening [CGPath.subtracting]
      if (p.strokes && p.stroke > 0) { s.lineWidth = p.stroke; s.stroke(p.strokes); }
      c.setTransform(1, 0, 0, 1, 0, 0);
      c.globalAlpha = (selected ? 1 : 0.7) * p.shown;
      c.drawImage(one, 0, 0);
      c.globalAlpha = 1;
    }
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.globalAlpha = 1;
    ctx.drawImage(layer, 0, 0);
  }
</script>

<canvas bind:this={canvas} style:width="{BOX}px" style:height="{BOX}px"></canvas>

<style>canvas { display: block; }</style>
