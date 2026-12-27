<!-- A colour of the code under the pointer [BoostCodeColorPicker]: it changes as it is dragged, and the code once it is let go. -->
<script lang="ts">
  import { untrack } from "svelte";
  import { colourOf, literalOf, pale, rgbOf } from "./code";
  import { t } from "./l10n";
  let { literal, commit }: { literal: string; commit: (literal: string) => void } = $props();
  let colour = $state(untrack(() => colourOf(literal)));
  const ink = $derived(rgbOf(colour));
  function drag(event: PointerEvent, set: (x: number, y: number) => void) {
    if (event.button) return;
    event.preventDefault();
    const node = event.currentTarget as HTMLElement, box = node.getBoundingClientRect(), part = (v: number) => Math.min(1, Math.max(0, v));
    const at = (e: PointerEvent) => set(part((e.clientX - box.x) / box.width), part((e.clientY - box.y) / box.height));
    node.setPointerCapture?.(event.pointerId);
    at(event);
    node.onpointermove = at;
    node.onpointerup = () => { node.onpointermove = node.onpointerup = null; commit(literalOf(colour)); };
  }
</script>

<div class="picker" role="group" aria-label={t("Color")}>
  <b style:background={ink} style:color={pale(colour) ? "#000" : "#fff"}>{literalOf(colour)}</b>
  <div>
    <div class="field" role="img" aria-label={t("Saturation and brightness")} style:background="linear-gradient(transparent, #000), linear-gradient(90deg, #fff, transparent), hsl({colour.h} 100% 50%)" onpointerdown={(e) => drag(e, (x, y) => { colour.s = x; colour.v = 1 - y; })}>
      <i style:left="{colour.s * 100}%" style:top="{(1 - colour.v) * 100}%"></i></div>
    <div class="rail" role="img" aria-label={t("Opacity")} style:background="linear-gradient({ink}, transparent), repeating-conic-gradient(rgb(0 0 0 / 0.1) 0 25%, #fff 0 50%) 0 0 / 10px 10px" onpointerdown={(e) => drag(e, (_, y) => (colour.a = 1 - y))}><i style:top="{(1 - colour.a) * 100}%"></i></div>
    <div class="rail" role="img" aria-label={t("Hue")} style:background="linear-gradient(red, yellow, lime, cyan, blue, magenta, red)" onpointerdown={(e) => drag(e, (_, y) => (colour.h = y * 360))}><i style:top="{(colour.h / 360) * 100}%"></i></div>
  </div>
</div>

<style>
  .picker { width: 302px; background: rgb(242 242 242); box-shadow: inset 0 0 0 1px rgb(0 0 0 / 0.16); cursor: default; user-select: none; }
  b { display: block; font: 400 14px/24px var(--font); text-align: center; }
  .picker > div { display: flex; gap: 8px; height: 150px; padding: 8px; }
  .picker > div > div { position: relative; touch-action: none; }
  .field { width: 220px; overflow: hidden; }
  .field i { position: absolute; width: 9px; height: 9px; margin: -4.500px; border-radius: 50%; box-shadow: 0 0 0 0.750px #fff, inset 0 0 0 0.750px #fff, 0 0 2px 1px rgb(0 0 0 / 0.33); }
  .rail { width: 25px; }
  .rail i { position: absolute; left: -1px; right: -1px; height: 3px; margin-top: -1.500px; box-shadow: 0 0 0 0.500px #fff, inset 0 0 0 0.500px #fff, 0 0 2px 1px rgb(0 0 0 / 0.33); }
</style>
