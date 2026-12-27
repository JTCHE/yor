<!-- A colour of one's own for a group, a tab or a favorite's tile (GroupColorPicker.swift, its sizes), beside its row. A colour is
     picked when the square or the strip is let go, a hex is entered or a recent one is clicked. -->
<script lang="ts">
  import Arrow from "./Arrow.svelte";
  import type { Swatch } from "./host";
  import Icon from "./Icon.svelte";
  import { t } from "./l10n";
  import { fold, unfold } from "./motion";
  import { fromHSB, hsb } from "./tints";

  let { start, wide = false, own, recents = [], row, picks, back, close }: {
    /** "#RRGGBB", which it opens on. */ start: string; /** Its colours are Display P3's, as the groups'. */ wide?: boolean; /** The custom one it has now. */ own?: string; /** Under Recent; none for a tile. */ recents?: Swatch[];
    /** What it is about, in the window. */ row: { x: number; y: number; w: number; h: number }; /** `again`: a click on its own colour, which takes it off. */ picks: (hex: string, again?: boolean) => void; back: () => void; close: () => void;
  } = $props();
  const width = 272, pad = 12, inner = width - 2 * pad, square = 132, gone = { now: false };
  // svelte-ignore state_referenced_locally
  const first = hsb(start);
  let hue = $state(first[0]), saturation = $state(first[1]), brightness = $state(first[2]);
  const hex = $derived(fromHSB(hue, saturation, brightness)), pure = $derived(fromHSB(hue, 1, 1));
  let typed = $state<string>();
  const css = (h: string) => wide ? `color(display-p3 ${[1, 3, 5].map((i) => (parseInt(h.slice(i, i + 2), 16) / 255).toFixed(3)).join(" ")})` : h;
  const rainbow = $derived([0, 60, 120, 180, 240, 300, 360].map((h) => css(fromHSB(h, 1, 1))).join(", "));
  /** [GroupColor.recents] Its own first, each once, three at most. */
  const shown = $derived((own ? [recents.find((r) => r.id === own) ?? { id: own, css: css(own) }, ...recents.filter((r) => r.id !== own)] : recents).slice(0, 3));
  let innerWide = $state(1280), tall = $state(800);
  const height = $derived(shown.length ? 284 : 244);
  // Beside its row, on the side that has the room.
  const right = $derived(row.x + row.w + 13 + width + 8 <= innerWide || row.x < width + 21);
  const left = $derived(right ? Math.min(row.x + row.w + 13, innerWide - width - 8) : row.x - 13 - width);
  const top = $derived(Math.max(8, Math.min(row.y + row.h / 2 - height / 2, tall - height - 8)));
  const tip = $derived(Math.max(25, Math.min(row.y + row.h / 2 - top, height - 25)));

  function show(h: string) {
    const [a, s, b] = hsb(h);
    // A grey has no hue of its own: the strip keeps the one it shows.
    if (s > 0.0001) hue = a;
    [saturation, brightness] = [s, b];
  }
  const pick = () => { if (hex !== own) picks(hex); };
  const part = (v: number, size: number) => Math.min(1, Math.max(0, v / size));
  /** A drag moves the colour; letting go picks it. */
  function drag(on: (e: PointerEvent, box: DOMRect) => void) {
    return (e: PointerEvent) => {
      if (e.button) return;
      const node = e.currentTarget as HTMLElement, box = node.getBoundingClientRect(), move = (m: PointerEvent) => on(m, box);
      e.preventDefault();
      node.focus({ preventScroll: true });
      node.setPointerCapture?.(e.pointerId);
      const end = (u: PointerEvent) => { for (const [type, f] of [["pointermove", move], ["pointerup", end], ["pointercancel", end]] as const) node.removeEventListener(type, f as EventListener); if (u.type === "pointerup") { on(u, box); pick(); } };
      node.addEventListener("pointermove", move); node.addEventListener("pointerup", end); node.addEventListener("pointercancel", end);
      on(e, box);
    };
  }
  const inSquare = drag((e, box) => { saturation = part(e.clientX - box.x, box.width || inner); brightness = 1 - part(e.clientY - box.y, box.height || square); });
  const inStrip = drag((e, box) => { hue = 360 * part(e.clientX - box.x, box.width || inner); });
  /** The arrows move it too, and letting go of them picks it. */
  function step(e: KeyboardEvent, strip = false) {
    const x = { ArrowLeft: -1, ArrowRight: 1 }[e.key] ?? 0, y = { ArrowUp: 1, ArrowDown: -1 }[e.key] ?? 0;
    if (!x && !y) return;
    e.preventDefault();
    if (e.type === "keyup") return pick();
    if (strip) hue = 360 * part(hue + 4 * (x + y), 360); else { saturation = part(saturation + 0.02 * x, 1); brightness = part(brightness + 0.02 * y, 1); }
  }
  /** With its # or without; anything else puts the shown one's back. */
  function entered() {
    const text = `#${(typed ?? "").trim().replace(/^#/, "").toUpperCase()}`;
    typed = undefined;
    if (/^#[0-9A-F]{6}$/.test(text)) { show(text); if (text !== own) picks(text); }
  }
  const focus = (node: HTMLElement): void => { node.focus({ preventScroll: true }); };
</script>

<svelte:window bind:innerWidth={innerWide} bind:innerHeight={tall} onkeydowncapture={(e) => { if (e.key === "Escape" && !gone.now && !e.isComposing) { e.preventDefault(); e.stopPropagation(); close(); } }} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class="popover" role="dialog" aria-label={t("Custom Color")} tabindex="-1" style:left="{left}px" style:top="{top}px" style:width="{width}px" style:height="{height}px" style:transform-origin="{right ? -13 : width + 13}px {tip}px"
    {@attach focus} in:unfold|global out:fold|global={() => (gone.now = true)}>
    <Arrow at={tip} side={right ? "left" : "right"} />
    <button class="back" aria-label={t("Back")} title={t("Back")} onclick={back}><Icon name="chevron" size={14} line={1.8} /></button>
    <b>{t("Custom Color")}</b>
    <div class="square" role="slider" tabindex="0" aria-label={t("Saturation and brightness")} aria-valuenow={Math.round(saturation * 100)} aria-valuetext={hex} style:height="{square}px" style:background="linear-gradient(to top, #000, rgb(0 0 0 / 0)), linear-gradient(to right, #fff, rgb(255 255 255 / 0)), {css(pure)}"
      onpointerdown={inSquare} onkeydown={step} onkeyup={step}><i style:left="{saturation * 100}%" style:top="{(1 - brightness) * 100}%" style:background={css(hex)}></i></div>
    <div class="strip" role="slider" tabindex="0" aria-label={t("Hue")} aria-valuemin="0" aria-valuemax="360" aria-valuenow={Math.round(hue)} style:background="linear-gradient(in srgb to right, {rainbow})"
      onpointerdown={inStrip} onkeydown={(e) => step(e, true)} onkeyup={(e) => step(e, true)}><i style:left="{hue / 3.6}%" style:background={css(pure)}></i></div>
    <div class="value">
      <span class="dot" style:background={css(hex)}></span>
      <input value={typed ?? hex} spellcheck="false" autocomplete="off" aria-label={wide ? t("Hex value, Display P3") : t("Hex value")} oninput={(e) => (typed = e.currentTarget.value)} onfocus={(e) => e.currentTarget.select()}
        onkeydown={(e) => { if (e.key === "Enter" && !e.isComposing) { e.preventDefault(); entered(); e.currentTarget.value = hex; } }} onblur={(e) => { typed = undefined; e.currentTarget.value = hex; }} />
      <label class="more">{t("More Colors…")}<input type="color" value={hex} onchange={(e) => { show(e.currentTarget.value); pick(); }} /></label>
    </div>
    {#if shown.length}
      <div class="recent"><span>{t("Recent")}</span>
        {#each shown as s (s.id)}<button class={["swatch", { ringed: s.id === own }]} aria-label={t("Custom color %@", s.id)} aria-pressed={s.id === own} onclick={() => { if (s.id !== own) show(s.id); picks(s.id, s.id === own); }}><i style:background={s.css}></i></button>{/each}</div>
    {/if}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .popover { --surface: light-dark(#f3f3f3, #2c2c2e); --quiet: light-dark(rgb(0 0 0 / 0.6), rgb(255 255 255 / 0.6)); --edge: light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.15)); position: absolute; box-sizing: border-box; border-radius: 12px; outline: 0;
             font-size: 13px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: var(--surface); box-shadow: 0 8px 28px rgb(0 0 0 / 0.28), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.2), rgb(255 255 255 / 0.2)); }
  .back { position: absolute; left: 6px; top: 8px; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; color: var(--quiet); }
  .back:hover { background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); }
  .back :global(svg) { rotate: 90deg; }
  b { position: absolute; left: 40px; right: 40px; top: 11px; line-height: 18px; text-align: center; font-weight: 700; }
  .square { position: absolute; left: 12px; right: 12px; top: 40px; border-radius: 6px; touch-action: none; }
  .strip { position: absolute; left: 12px; right: 12px; top: 184px; height: 12px; border-radius: 6px; touch-action: none; }
  .square i, .strip i { position: absolute; box-sizing: border-box; width: 14px; height: 14px; margin: -7px; border: 2px solid #fff; border-radius: 50%; box-shadow: 0 0 2px rgb(0 0 0 / 0.3); pointer-events: none; }
  .strip i { top: 50%; }
  .square:focus-visible i, .strip:focus-visible i { outline: 2px solid light-dark(#2f7cf6, #2f6fe0); }
  .square, .strip { outline: 0; }
  .value { position: absolute; left: 12px; right: 12px; top: 208px; display: flex; align-items: center; height: 24px; }
  .dot { box-sizing: border-box; flex: none; width: 20px; height: 20px; border: 1px solid var(--edge); border-radius: 50%; }
  .value > input { width: 84px; height: 20px; margin-left: 8px; padding: 0; border: 0; outline: 0; font: 12px ui-monospace, "Cascadia Mono", "DejaVu Sans Mono", monospace; color: var(--quiet); background: none; user-select: text; }
  .more { position: relative; margin-left: auto; padding: 0 10px; border-radius: 5.5px; line-height: 22px; background: light-dark(#fff, rgb(255 255 255 / 0.14)); box-shadow: 0 0 0 0.5px var(--edge), 0 1px 1px rgb(0 0 0 / 0.08); }
  .more:active { background: light-dark(#ececec, rgb(255 255 255 / 0.2)); }
  .more input { position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; }
  .more:focus-within { outline: 2px solid light-dark(#2f7cf6, #2f6fe0); }
  .recent { position: absolute; left: 12px; right: 12px; top: 243.5px; display: flex; align-items: center; gap: 1px; height: 40px; border-top: 0.5px solid light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.13)); color: var(--quiet); }
  .recent span { margin-right: 11px; }
  /* [GroupColorSwatch] a click on its own takes it off, as in the menu. */
  .swatch { position: relative; display: grid; place-items: center; width: 26px; height: 26px; border-radius: 50%; }
  .swatch i { width: 18px; height: 18px; border-radius: 50%; box-shadow: inset 0 0 0 1px var(--edge); }
  .swatch.ringed::before { content: ""; position: absolute; inset: 0; border: 2px solid light-dark(#2f7cf6, #2f6fe0); border-radius: 50%; }
  .swatch.ringed:hover i { background-image: linear-gradient(45deg, transparent calc(50% - 0.75px), #fff 0 calc(50% + 0.75px), transparent 0), linear-gradient(-45deg, transparent calc(50% - 0.75px), #fff 0 calc(50% + 0.75px), transparent 0); background-size: 5px 5px; background-position: center; background-repeat: no-repeat; }
</style>
