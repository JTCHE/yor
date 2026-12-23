<!-- Arc's Library glyph (LibraryGlyphView.swift): a box, with a star, a dot and a triangle over it that move under the pointer. -->
<script lang="ts">
  import { t } from "./l10n";
  import { tip } from "./hangs";
  import type { Snippet } from "svelte";
  import { GlyphMotion, rail, sheet } from "./library";
  import { moves } from "./motion";

  let { keys, node = $bindable(), dark, label, press, children }: { keys?: string; /** Not the sidebar's: what it says. */ label?: string; node?: HTMLElement; dark: boolean; press: () => void; children?: Snippet } = $props();
  const G = rail.glyph, SIDE = 32, BOX = { left: -6, right: 6, top: -1 };
  let canvas = $state<HTMLCanvasElement>();
  let held = $state(false);
  let motion = new GlyphMotion();
  let frame = 0;
  const now = () => performance.now() / 1000;

  function hover(on: boolean) {
    const to = on ? G.hovered : G.rest;
    if (moves()) motion.head(to, now()); else motion = new GlyphMotion(to);
    cancelAnimationFrame(frame);
    step();
  }
  function step() { draw(); if (!motion.settled(now())) frame = requestAnimationFrame(step); }
  $effect(() => { void dark, void held, void canvas; draw(); });
  $effect(() => () => cancelAnimationFrame(frame));

  function draw() {
    const on = canvas && sheet(canvas, SIDE, SIDE);
    if (!on) return;
    const { ctx, scale } = on, f = motion.frame(now()), [sx, sy, sa, dx, dy, tx, ty, ta] = f.pose as [number, number, number, number, number, number, number, number];
    const ink = dark ? "255 255 255" : "0 0 0", strong = (v: number) => (held ? Math.max(v, 0.92) : v), turn = Math.PI / 180;
    const centre = (c: CanvasRenderingContext2D) => c.setTransform(scale, 0, 0, scale, (SIDE / 2) * scale, (SIDE / 2) * scale);
    if (dark && f.lift > 0) light(ctx, f.lift, scale, centre);
    centre(ctx);
    ctx.fillStyle = `rgb(${ink} / ${strong(dark ? 0.55 : 0.26)})`;
    ctx.fill(new Path2D(G.box), "evenodd");
    const rest = dark ? 0.6 : 0.26;
    if (f.dot) {
      ctx.fillStyle = `rgb(${ink} / ${strong(rest) * f.pieces})`;
      ctx.beginPath();
      ctx.arc(dx, dy, G.dot, 0, 2 * Math.PI);
      ctx.fill();
    }
    // The shapes are cut in a layer of their own, so that their glow fades past the cut.
    const layer = new OffscreenCanvas(1, 1), over = sheet(layer, SIDE, SIDE)!.ctx;
    centre(over);
    over.beginPath();
    over.rect(-SIDE, -SIDE, 2 * SIDE, SIDE + G.clip);
    over.clip();
    over.fillStyle = `rgb(${ink})`;
    over.save(); over.translate(sx, sy); over.rotate(sa * turn); over.fill(new Path2D(G.star)); over.restore();
    over.globalAlpha = f.opacity;
    over.translate(tx, ty); over.rotate(ta * turn); over.scale(f.scale, f.scale); over.fill(new Path2D(G.triangle));
    ctx.save();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.globalAlpha = strong(rest + ((dark ? 0.76 : 0.32) - rest) * f.lift * f.lift) * f.pieces;
    if (f.lift > 0) { ctx.shadowBlur = 3 * scale; ctx.shadowColor = `rgb(${ink} / ${(dark ? 0.6 : 0.3) * f.lift})`; }
    ctx.drawImage(layer, 0, 0);
    ctx.restore();
  }

  /** Light rises from the full width of the box and fans out as it fades. */
  function light(ctx: CanvasRenderingContext2D, lift: number, scale: number, centre: (c: CanvasRenderingContext2D) => void) {
    const layer = new OffscreenCanvas(1, 1), c = sheet(layer, SIDE, SIDE)!.ctx;
    centre(c);
    const up = c.createLinearGradient(0, BOX.top, 0, BOX.top - 10.5);
    for (const [at, a] of [[0, 0.15], [1 / 6, 0.32], [7 / 12, 0.19], [1, 0]] as const) up.addColorStop(at, `rgb(255 255 255 / ${a})`);
    c.fillStyle = up;
    c.fillRect(-SIDE, BOX.top - 10.5, 2 * SIDE, 10.5);
    c.globalCompositeOperation = "destination-out";
    for (const x of [BOX.left, BOX.right]) {
      const inward = x < 0 ? 1 : -1;
      for (const [from, fy, to, ty] of [[x + 0.6 * inward, BOX.top - 0.4, x, BOX.top], [x + 2 * inward, BOX.top, x - 3 * inward, BOX.top + 0.75]] as const) {
        const edge = c.createLinearGradient(from, fy, to, ty);
        edge.addColorStop(0, "rgb(0 0 0 / 0)");
        edge.addColorStop(1, "rgb(0 0 0 / 1)");
        c.fillStyle = edge;
        c.fillRect(-SIDE, -SIDE, 2 * SIDE, 2 * SIDE);
      }
    }
    ctx.save();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.globalAlpha = lift;
    ctx.drawImage(layer, 0, 0);
    ctx.restore();
  }
</script>

<svelte:window onpointerup={() => (held = false)} />
<button bind:this={node} data-library={label ? undefined : ""} aria-label={label ?? t("Library")} {@attach tip(() => ({ text: t("View Library"), keys, at: "trailing" }))} onclick={press} onpointerenter={() => hover(true)} onpointerleave={() => hover(false)} onpointerdown={() => (held = true)}>
  <canvas bind:this={canvas}></canvas>{@render children?.()}
</button>

<style>
  button { position: relative; flex: none; width: 32px; height: 32px; border-radius: 8px; transition: background 0.25s; }
  button:hover { background: var(--hover); }
  canvas { display: block; width: 32px; height: 32px; }
</style>
