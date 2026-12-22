<!-- The Boost editor's colour wheel (BoostEditor.swift's ColorWheel, CraCore's BoostWheel): the shell says where its handles are,
     which one a press takes and what a drag picks. -->
<script lang="ts">
  import { t } from "./l10n";
  import { arc, boost, look } from "./boosts";
  import type { BoostEditorState, Command } from "./host";
  let { wheel, send }: { wheel: BoostEditorState["wheel"]; send: (c: Command) => void } = $props();
  const c = look.wheel / 2;
  const r = $derived(Math.hypot(wheel.big[0]!, wheel.big[1]!));
  let held = $state(false);
  function press(event: PointerEvent) {
    const node = event.currentTarget as HTMLElement, box = node.getBoundingClientRect();
    const at = (e: PointerEvent, title: string) => send(boost(title, { x: e.clientX - box.x - c, y: e.clientY - box.y - c }));
    held = true;
    node.setPointerCapture?.(event.pointerId);
    at(event, "press");
    node.onpointermove = (e) => at(e, "drag");
    node.onpointerup = node.onpointercancel = () => { held = false; node.onpointermove = node.onpointerup = node.onpointercancel = null; send(boost("release")); };
  }
</script>

<div class={["wheel", { held }]} role="group" aria-label={t("Color")} style:--side="{look.wheel}px" onpointerdown={press}>
  <div class="ground"><i style:background={look.ring}></i><b></b></div>
  <svg width={look.wheel} height={look.wheel} viewBox="{-c} {-c} {look.wheel} {look.wheel}" fill="none" aria-hidden="true">
    <circle {r} stroke="rgb(235 235 235)" stroke-width="1.500" /><path d={arc(wheel.big, wheel.sweep)} stroke={wheel.accent} stroke-width="2" />
  </svg>
  <div class="frame" style:background={wheel.tinted ? look.ring : look.metal}></div>
  <span class="handle small" style:left="{c + wheel.small[0]!}px" style:top="{c + wheel.small[1]!}px" style:--r="{look.small}px" style:background={wheel.accent} style:--rim={wheel.accentRim}></span>
  <span class="handle big" style:left="{c + wheel.big[0]!}px" style:top="{c + wheel.big[1]!}px" style:--r="{look.big}px" style:background={wheel.tint} style:--rim={wheel.tintRim}></span>
</div>

<style>
  .wheel { position: relative; width: var(--side); height: var(--side); touch-action: none; }
  .wheel > * { position: absolute; }
  .ground { inset: 0; border-radius: 28px; overflow: hidden; background: #fff; }
  .ground i { position: absolute; inset: 0; opacity: 0.06; }
  /* 1 px dots, 4 px apart, from 3 px in. */
  .ground b { position: absolute; inset: 3px; background: radial-gradient(circle at 0.5px 0.5px, rgb(0 0 0 / 0.095) 0.5px, transparent 0.6px) 0 0 / 4px 4px; }
  .frame { inset: 0; padding: 7px; border-radius: 16px; mask: linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0); pointer-events: none; }
  .handle { width: calc(2 * var(--r)); height: calc(2 * var(--r)); margin: calc(-1 * var(--r)); border-radius: 50%; box-shadow: inset 0 0 0 1.5px #fff, 0 0 0 1.5px #fff, 0 0 0 2.375px var(--rim); transition: scale 0.12s ease-out; }
  .handle:hover { scale: 1.08; }
  .held .handle:hover { scale: 1.16; transition-duration: 0.1s; }
</style>
