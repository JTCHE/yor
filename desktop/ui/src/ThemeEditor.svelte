<script lang="ts">
  import { blursPage } from "./glass";
  import { t } from "./l10n";
  import type { Command, Palette, ThemeEditorState } from "./host";
  import Icon from "./Icon.svelte";
  import { moves } from "./motion";
  let { blurs = false, above, theme, palette, left, click, send }: { /** The page can be blurred behind it [ThemeEditorCard]. */ blurs?: boolean; /** What is over the page at the window's top, with Windows' buttons. */ above: number; theme: ThemeEditorState; palette: Palette; left: number; click?: number; send: (c: Command) => void } = $props();

  const run = (title: string, more: { n?: number; x?: number; y?: number; url?: string } = {}) => send({ do: "theme", title, ...more });
  const WIDTH = 355, HEIGHT = 503, MARGIN = 12;
  let windowHeight = $state(innerHeight), windowWidth = $state(innerWidth);
  // ThemeEditorPlacement.cardTop: centred on the click, kept in the window.
  const highest = $derived(Math.max(MARGIN, above));
  const top = $derived(click === undefined ? highest : Math.min(Math.max(highest, windowHeight - MARGIN - HEIGHT), Math.max(highest, click - HEIGHT / 2)));

  // Beside the sidebar, but never past the window's edge.
  const beside = $derived(Math.max(MARGIN, Math.min(left + 13.5, windowWidth - MARGIN - WIDTH)));
  // A window shorter than the card: it ends above the window's edge, and scrolls.
  const tall = $derived(Math.min(HEIGHT, Math.max(120, windowHeight - top - MARGIN)));

  // ThemeEditorReveal's spring in, ThemeEditorDismissal's ease out, from the card's edge at the height of the click.
  let landed = $state(false);
  function reveal(_: Element, o: { out?: boolean }) {
    if (!moves()) return { duration: 0 };
    if (o.out) return { duration: 200, css: (t: number) => { const s = t * t * (3 - 2 * t); return `opacity: ${s}; transform: scale(${0.56 + 0.44 * s})`; } };
    const w = (2 * Math.PI) / 0.34, z = 0.78, wd = w * Math.sqrt(1 - z * z);
    return { duration: 600, css: (u: number) => {
      const t = u * 0.6, p = 1 - Math.exp(-z * w * t) * (Math.cos(wd * t) + ((z * w) / wd) * Math.sin(wd * t));
      return `opacity: ${Math.min(1, p)}; transform: scale(${p})`;
    } };
  }

  let grabbed = $state<number>();
  let knobHover = $state(false);
  const inside = (e: PointerEvent) => { const r = (e.currentTarget as HTMLElement).getBoundingClientRect(); return { x: e.clientX - r.x, y: e.clientY - r.y, w: r.width, h: r.height }; };
  function pad(e: PointerEvent) {
    const { x, y } = inside(e);
    if (e.type === "pointerdown") {
      (e.currentTarget as HTMLElement).setPointerCapture?.(e.pointerId);
      const under = theme.knobs.findLastIndex((k, i) => Math.hypot(k.x - x, k.y - y) <= (i ? 13.5 : 22));
      grabbed = Math.max(0, under);
      run("press", { x, y });
    } else if (grabbed !== undefined) run("drag", { x, y });
  }
  function letGo() { if (grabbed !== undefined) { grabbed = undefined; run("release"); } }

  const INSET = 10.5, SLIDER = 224;
  let sliding = $state(false);
  function slide(e: PointerEvent) {
    if (!theme.controls) return;
    if (e.type === "pointerdown") { (e.currentTarget as HTMLElement).setPointerCapture?.(e.pointerId); sliding = true; }
    if (sliding) run("intensity", { x: Math.min(1, Math.max(0, (inside(e).x - INSET) / (SLIDER - 2 * INSET))) });
  }
  const at = $derived(INSET + (SLIDER - 2 * INSET) * theme.intensity);
  const wave = $derived.by(() => {
    let d = "";
    for (let x = INSET; x <= SLIDER - INSET; x++) d += `${d ? "L" : "M"}${x} ${(25 - theme.wave * Math.sin(((x - INSET) / (SLIDER - 2 * INSET)) * Math.PI * 14)).toFixed(2)}`;
    return d;
  });

  let turning: "knob" | "centre" | undefined;
  const onCentre = (p: { x: number; y: number }) => Math.hypot(p.x - 35, p.y - 35) <= 20.5;
  function dial(e: PointerEvent) {
    const p = inside(e);
    if (!theme.controls) return;
    if (e.type === "pointerdown") {
      if (Math.hypot(p.x - 35, p.y - 35) > 35) return;
      (e.currentTarget as HTMLElement).setPointerCapture?.(e.pointerId);
      turning = onCentre(p) ? "centre" : "knob";
    }
    if (turning === "knob") run("turn", { x: ((Math.atan2(p.y - 35, p.x - 35) + 2.5 * Math.PI) % (2 * Math.PI)) / (2 * Math.PI) });
    if (e.type === "pointerup") { if (turning === "centre" && onCentre(p)) run("dialCentre"); turning = undefined; }
  }
  const round = (turn: number) => { const a = turn * 2 * Math.PI - Math.PI / 2; return { x: 35 + 32 * Math.cos(a), y: 35 + 32 * Math.sin(a) }; };
  const knob = $derived(round(theme.noise));

  let typing = $state<string>();
  function code(e: KeyboardEvent) {
    if (e.key === "Enter") { run("hex", { url: typing ?? theme.hex }); typing = undefined; }
    else if (e.key === "Escape") { typing = undefined; (e.target as HTMLElement).blur(); }
    else return;
    e.preventDefault(); e.stopPropagation();
  }
  // Arc's sun has eight rays; its stars are four-pointed (AppearanceGlyphMotion's places and sizes).
  const star = (x: number, y: number, w: number, h: number) => `M${x} ${y - h}Q${x + w * 0.18} ${y - h * 0.18} ${x + w} ${y}Q${x + w * 0.18} ${y + h * 0.18} ${x} ${y + h}Q${x - w * 0.18} ${y + h * 0.18} ${x - w} ${y}Q${x - w * 0.18} ${y - h * 0.18} ${x} ${y - h}Z`;
  const glyphs = [
    { id: "auto", name: t("Automatic"), stars: [[7.4, 10.9, 6.3, 5.2, 0, 0.55], [12.9, 6.2, 3.1, 2.6, 0.16, 0.45], [9, 2.6, 2, 1.6, 0.33, 0.45]] },
    { id: "light", name: t("Light"), stars: [] },
    { id: "dark", name: t("Dark"), stars: [[14.1, 6.5, 2.9, 2.7, 0, 0.2], [10.6, 2.7, 1.8, 1.7, 0.15, 0.05]] },
  ] as const;
</script>

<svelte:window bind:innerHeight={windowHeight} bind:innerWidth={windowWidth} onblur={() => send({ do: "closeTheme" })}
  onkeydown={(e) => { if (e.key === "Escape" && !e.defaultPrevented) { e.preventDefault(); send({ do: "closeTheme" }); } }} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) send({ do: "closeTheme" }); }}>
  <div class={["card", { light: theme.light }]} role="dialog" aria-label={t("Edit Theme Color")} style:left="{beside}px" style:top="{top}px" style:height="{tall}px" style:transform-origin="0 {click === undefined ? tall / 2 : Math.min(tall, Math.max(0, click - top))}px"
    onintroend={() => (landed = true)} onoutrostart={() => (landed = false)} {@attach blursPage(() => blurs && landed, () => 22, send)} in:reveal|global={{}} out:reveal|global={{ out: true }}>
    {#if blurs}<div class="tint hud"></div>{/if}
    <div class={["tint", { thin: blurs && landed }]} style:background={palette.ground}>
      {#if palette.grain}<i style:background-image="url(./grain/{palette.grain.texture}.png)" style:opacity={palette.grain.opacity} style:mix-blend-mode={palette.grain.blend}></i>{/if}
      <b></b>
    </div>
    <div class={["body", { short: tall < HEIGHT }]}><div class="all">
    <div class={["pad", { grabbing: grabbed !== undefined }]} role="application" aria-label={t("Color pad")} onpointerdown={pad} onpointermove={pad} onpointerup={letGo} onpointercancel={letGo}>
      {#if !theme.knobs.length}<p>{t("Tap to pick a color for this space")}</p>{/if}
      {#each theme.knobs as k, i (i)}
        <span class={["knob", { main: i === 0 }]} role="presentation" style:left="{k.x}px" style:top="{k.y}px" style:background={k.colour}
          style:scale={grabbed === i ? 0.92 : knobHover || grabbed !== undefined ? 1.1 : 1} onpointerenter={() => (knobHover = true)} onpointerleave={() => (knobHover = false)}></span>
      {/each}
    </div>
    <div class="appearance">
      {#each glyphs as g (g.id)}
        <button class={{ on: theme.appearance === g.id }} aria-label={g.name} aria-pressed={theme.appearance === g.id} onclick={() => run("appearance", { url: g.id })}>
          <svg width="18" height="18" viewBox="0 0 17 17" fill="currentColor" aria-hidden="true">
            {#if g.id === "light"}<g class="sun"><circle cx="8.5" cy="8.5" r="3.6" />{#each { length: 8 } as _, r (r)}<path d="M8.5 1.2v2" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" transform="rotate({r * 45} 8.5 8.5)" />{/each}</g>{/if}
            {#if g.id === "dark"}<path d="M13.2 11.2A6 6 0 1 1 6.200 3.300a5 5 0 0 0 7 7.900Z" />{/if}
            {#each g.stars as [x, y, w, h, start, small] (start)}<path class="star" d={star(x, y, w, h)} style:transform-origin="{x}px {y}px" style:--small={small} style:animation-delay="{0.08 + start}s" />{/each}
          </svg>
        </button>
      {/each}
    </div>
    <div class="count">
      <button aria-label={t("Remove a color")} disabled={!theme.canRemove} onclick={() => run("remove")}><svg aria-hidden="true" width="15" height="15" viewBox="0 0 16 16" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M2.600 8h10.800" /></svg></button>
      <button aria-label={t("Add a color")} disabled={!theme.canAdd} onclick={() => run("add")}><Icon name="plus" size={15} line={1.7} /></button>
    </div>
    <input aria-label={t("Hex color")} placeholder={t("#Hex")} title={t("Type a hex code and press Return. Two or three codes make a gradient.")} spellcheck="false" value={typing ?? theme.hex}
      oninput={(e) => (typing = e.currentTarget.value)} onkeydown={code} onblur={() => (typing = undefined)} />
    <div class="swatches">
      <button class="arrow" aria-label={t("Move to previous preset page.")} disabled={theme.page === 0} onclick={() => run("page", { n: theme.page - 1 })}><span style:rotate="90deg"><Icon name="chevron" size={17} line={1.7} /></span></button>
      <div class="row"><div style:translate="{-theme.page * 265.5}px 0">
        {#each theme.pages as swatches, p (p)}{#each swatches as colours, i (i)}
          <button class="swatch" aria-label={t("Set space color to %@", colours.join(', '))} aria-hidden={p !== theme.page} tabindex={p === theme.page ? 0 : -1} style:pointer-events={p === theme.page ? undefined : "none"}
            style:background={colours.length > 1 ? `linear-gradient(135deg, ${colours.join(", ")})` : colours[0]} onclick={() => run("swatch", { n: i })}></button>
        {/each}{/each}
      </div></div>
      <button class="arrow" aria-label={t("Move to next preset page.")} disabled={theme.page === theme.pages.length - 1} onclick={() => run("page", { n: theme.page + 1 })}><span style:rotate="-90deg"><Icon name="chevron" size={17} line={1.7} /></span></button>
    </div>
    <div class={["controls", { off: !theme.controls }]}>
      <div class="slider" role="slider" tabindex="-1" aria-label={t("Intensity")} aria-valuenow={Math.round(theme.intensity * 100)} aria-disabled={!theme.controls} onpointerdown={slide} onpointermove={slide} onpointerup={() => (sliding = false)} onpointercancel={() => (sliding = false)}>
        <i></i>
        <svg width={SLIDER} height="50" aria-hidden="true"><path class="unlit" d={wave} />{#if theme.controls}<path class="lit" d={wave} style:clip-path="inset(-10px {SLIDER - at}px -10px -10px)" />{/if}</svg>
        {#if theme.controls}<span class={{ held: sliding }} style:left="{at}px" style:width="{theme.thumb[0]}px" style:height="{theme.thumb[1]}px"></span>{/if}
      </div>
      <div class="dial" role="slider" tabindex="-1" aria-label={t("Grain")} aria-valuenow={Math.round(theme.noise * 100)} aria-disabled={!theme.controls} onpointerdown={dial} onpointermove={dial} onpointerup={dial} onpointercancel={() => (turning = undefined)}>
        {#each theme.lit as lit, i (i)}<i class={{ lit }} style:left="{round(i / theme.lit.length).x}px" style:top="{round(i / theme.lit.length).y}px"></i>{/each}
        <div class={{ disc: theme.grain }}>{#if theme.grain}<b style:background-image="url(./grain/{theme.grain.texture}.png)" style:background-size="{theme.grain.size}px" style:opacity={theme.grain.opacity}></b>{/if}</div>
        {#if theme.controls}<span style:left="{knob.x}px" style:top="{knob.y}px" style:rotate="{theme.noise}turn"></span>{/if}
      </div>
    </div>
    </div></div>
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  .card { position: absolute; width: 355px; border-radius: 22px; box-shadow: 0 4px 20px rgb(0 0 0 / 0.3); --i: 255 255 255; color: rgb(var(--i)); color-scheme: dark; user-select: none; }
  .body { position: absolute; inset: 0; border-radius: inherit; }
  .short { overflow: hidden auto; }
  .all { position: relative; height: 503px; }
  .card.light { --i: 0 0 0; color-scheme: light; }
  .tint { position: absolute; inset: 0; border-radius: inherit; overflow: hidden; isolation: isolate; }
  /* [ThemeEditorCard] The HUD material passes 0.52 of the page's blur, and the theme over it is 0.423. */
  .hud { background: rgb(56 56 56 / 0.48); backdrop-filter: blur(30px); }
  .light .hud { background: rgb(250 250 250 / 0.48); }
  .thin { opacity: 0.423; transition: opacity 0.08s; }
  .tint i, .tint b { position: absolute; inset: 0; }
  .tint i { background-size: 96px; }
  .tint b { background: rgb(0 0 0 / 0.58); }
  .light .tint b { background: rgb(255 255 255 / 0.92); }
  .pad { position: absolute; left: 7.5px; top: 9px; width: 340px; height: 340px; border-radius: 8px; touch-action: none;
    background: radial-gradient(circle at 50% 50%, rgb(var(--i) / 0.12) 0.5px, transparent 0.8px) 2px 2px / 4px 4px, rgb(var(--i) / 0.04); }
  .pad p { position: absolute; inset: 0; display: grid; place-items: center; margin: 0; font-size: 13px; font-weight: 600; color: rgb(var(--i) / 0.85); }
  .knob { position: absolute; box-sizing: border-box; width: 27px; height: 27px; margin: -13.5px; border-radius: 50%; border: 2.5px solid #fff; background-clip: border-box; box-shadow: 0 1px 6px rgb(0 0 0 / 0.25); cursor: grab; transition: scale 0.12s ease-out; }
  .knob.main { width: 44px; height: 44px; margin: -22px; border-width: 4.5px; }
  .grabbing, .grabbing .knob { cursor: grabbing; }
  button { color: rgb(var(--i) / 0.55); transition: color 0.12s ease-out, scale 0.12s ease-out; }
  button:hover { color: rgb(var(--i) / 0.85); }
  button:disabled { color: rgb(var(--i) / 0.18); }
  .appearance { position: absolute; left: 0; right: 0; top: 33px; display: flex; justify-content: center; gap: 7.5px; pointer-events: none; }
  .appearance button { pointer-events: auto; width: 32px; height: 32px; border-radius: 8px; display: grid; place-items: center; color: rgb(var(--i) / 0.55); transition: background 0.12s ease-out; }
  .appearance button:hover, .appearance .on { background: rgb(var(--i) / 0.12); }
  .appearance .on { color: rgb(var(--i) / 0.8); }
  .appearance svg { transition: scale 0.12s ease-out; }
  .appearance button:not(.on):hover svg { scale: 1.06; }
  .sun { transform-origin: 8.5px 8.5px; }
  .on .sun { animation: turn 8s linear infinite; }
  .on .star { animation: twinkle 1.5s infinite; }
  @keyframes turn { to { transform: rotate(360deg); } }
  @keyframes twinkle {
    0% { scale: 1; animation-timing-function: ease-in-out; } 16.67% { scale: var(--small); } 20% { scale: var(--small); animation-timing-function: cubic-bezier(0.34, 1.3, 0.64, 1); } 46.67%, 100% { scale: 1; }
  }
  .count { position: absolute; left: 0; right: 0; top: 305px; display: flex; justify-content: center; gap: 16px; pointer-events: none; }
  .count button { pointer-events: auto; width: 24px; height: 24px; display: grid; place-items: center; }
  input { position: absolute; box-sizing: border-box; left: 23.5px; top: 305px; width: 80px; height: 24px; padding: 0 7px; border: 0; outline: 0; border-radius: 8px; background: rgb(var(--i) / 0.06); color: rgb(var(--i) / 0.55); font: 500 12px ui-monospace, monospace; }
  input:focus { background: rgb(var(--i) / 0.12); color: rgb(var(--i) / 0.85); }
  input::placeholder { color: rgb(var(--i) / 0.3); }
  .swatches { position: absolute; left: 0; right: 0; top: 365.75px; display: flex; justify-content: center; align-items: center; }
  .arrow { width: 36px; height: 30px; display: grid; place-items: center; }
  .arrow span { display: grid; }
  .arrow:disabled { color: rgb(var(--i) / 0.2); }
  /* The swatches sliding in and out fade beside the arrows [SpaceColorPresets.edgeFade]: from 6 px outside the row, over 8. */
  .row { box-sizing: content-box; width: 260px; padding: 3px 6px; margin: -3px -6px; overflow: hidden; mask-image: linear-gradient(to right, transparent, #000 8px, #000 calc(100% - 8px), transparent); }
  /* A critically damped spring of 0.2 s (SpaceColorPresets.pageSlideResponse). */
  .row > div { display: flex; gap: 5.5px; transition: translate 0.27s linear(0, 0.129 10%, 0.351 20%, 0.557 30%, 0.715 40%, 0.823 50%, 0.893 60%, 0.937 70%, 0.964 80%, 0.98 90%, 1); }
  .swatch { flex: none; width: 24px; height: 24px; border-radius: 50%; box-shadow: inset 0 0 0 1.5px rgb(0 0 0 / 0.1); }
  .swatch:hover { scale: 1.08; }
  .swatch:active { scale: 0.92; transition-duration: 0.1s; }
  .controls { position: absolute; left: 17px; right: 23px; top: 417.75px; height: 70px; display: flex; align-items: center; justify-content: space-between; }
  .slider { position: relative; width: 224px; height: 50px; touch-action: none; }
  .slider i { position: absolute; left: 0; right: 0; top: 17.5px; height: 15px; border-radius: 8px; background: rgb(var(--i) / 0.1); }
  .slider svg { position: absolute; left: 0; top: 0; overflow: visible; }
  .slider path { fill: none; stroke-width: 5; stroke-linecap: round; stroke-linejoin: round; stroke: rgb(var(--i) / 0.25); }
  .slider .lit { stroke: rgb(var(--i) / 0.75); clip-path: none; }
  .light .unlit { stroke: rgb(var(--i) / 0.12); }
  .light .lit { stroke: rgb(var(--i) / 0.36); }
  .slider span { position: absolute; top: 50%; translate: -50% -50%; border-radius: 30px; background: #fff; transition: scale 0.25s cubic-bezier(0.3, 1.1, 0.5, 1); }
  .slider:hover span, .slider .held { scale: 1.1; }
  .dial { position: relative; width: 70px; height: 70px; touch-action: none; }
  .dial > i { position: absolute; width: 5px; height: 5px; margin: -2.5px; border-radius: 50%; background: rgb(var(--i) / 0.18); }
  .dial > i.lit { background: rgb(var(--i) / 0.55); }
  .dial div { position: absolute; box-sizing: border-box; inset: 14.5px; border-radius: 50%; border: 1px solid rgb(var(--i) / 0.18); overflow: hidden; }
  .dial .disc { border-color: rgb(var(--i) / 0.12); background: rgb(0 0 0 / 0.12); }
  .dial b { position: absolute; inset: -1px; }
  .dial span { position: absolute; width: 8px; height: 16px; margin: -8px -4px; border-radius: 4px; background: #fff; }
  /* SpaceStyleControls.disabledLook. */
  .off .dial div { border-color: rgb(var(--i) / 0.12); }
  .light .off .slider i { background: rgb(var(--i) / 0.08); }
  .light .off .unlit { stroke: rgb(var(--i) / 0.15); }
  .light .off .dial > i { background: rgb(var(--i) / 0.15); }
  .light .off .dial div { border-color: rgb(var(--i) / 0.15); }
</style>
