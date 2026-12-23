<!-- Capture… over a page (CaptureOverlay.swift): the page's picture gone grey, lit where a click or a drag takes it, then the menu. -->
<script lang="ts">
  import { onDestroy, onMount, untrack } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import { fade } from "svelte/transition";
  import CaptureEditor from "./CaptureEditor.svelte";
  import { beside, box, captures, cursors, cut, grown, isDrag, isEasel, lifted, menuHeight, picture, pixels, png, scaled, sections, selection, type Box } from "./capture";
  import look from "./capture.json";
  import type { CaptureState, Command } from "./host";
  import { t } from "./l10n";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";

  let { capture, at, cover, send, open }: { capture: CaptureState; at: { x: number; y: number; w: number; h: number }; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const n = untrack(() => capture.n), page = $derived({ x: 0, y: 0, w: at.w, h: at.h });
  /** The picture's pixels to one of the page's here. */
  const k = $derived(capture.size[0] / Math.max(1, at.w));
  const does = (title: string, more: { text?: string; x?: number; y?: number; on?: boolean; width?: number; height?: number } = {}) => send({ do: "capture", title, n, ...more });
  let root = $state<HTMLElement>(), field = $state<HTMLInputElement>();

  // The picture, kept until the next one is ready to draw.
  let shown = $state.raw<HTMLImageElement>();
  $effect(() => {
    const shot = capture.shot;
    let gone = false;
    picture(shot).then((image) => { if (!gone && (!taken || !shown)) { shown = image; if (capture.lift && !taken) lift(scaled(box(capture.lift), 1 / k)); } }, () => {});
    return () => { gone = true; };
  });

  // [CaptureView] the lens: a spring on the whole rectangle, and its fade.
  const stiffness = 2000, damping = 78, fadeMs = 120;
  let lens = $state.raw<Box>(), alpha = $state(0);
  let goal: Box | undefined, wants = 0, speed = [0, 0, 0, 0], frame = 0, last = 0;
  const list = (b: Box) => [b.x, b.y, b.w, b.h];
  function run() {
    if (!moves()) { lens = goal; alpha = wants; return; }
    if (!frame) { last = performance.now(); frame = requestAnimationFrame(step); }
  }
  function step(now: number) {
    const passed = Math.max(0, Math.min((now - last) / 1000, 1 / 30));
    let moving = false;
    last = now;
    if (lens && goal) {
      const to = list(goal), is = list(lens);
      for (let left = passed; left > 0; left -= 1 / 480) {
        const h = Math.min(left, 1 / 480);
        for (let i = 0; i < 4; i++) { speed[i]! += (-stiffness * (is[i]! - to[i]!) - damping * speed[i]!) * h; is[i]! += speed[i]! * h; }
      }
      if (is.every((v, i) => Math.abs(v - to[i]!) < 0.05) && speed.every((v) => Math.abs(v) < 0.5)) { lens = goal; speed = [0, 0, 0, 0]; } else { lens = box(is); moving = true; }
    }
    if (alpha !== wants) {
      const by = (passed * 1000) / fadeMs;
      alpha = wants > alpha ? Math.min(wants, alpha + by) : Math.max(wants, alpha - by);
      moving = true;
    }
    if (!moving && !alpha) lens = goal = undefined;
    frame = moving ? requestAnimationFrame(step) : 0;
  }
  function spring(to: Box) {
    if (!lens || alpha < 0.05) { lens = to; speed = [0, 0, 0, 0]; }
    goal = to;
    wants = 1;
    run();
  }
  function snap(to?: Box) {
    if (to) { lens = goal = to; speed = [0, 0, 0, 0]; alpha = wants = 1; } else alpha = wants = 0;
  }

  // Choosing: a click takes the element under the pointer, a drag a rectangle.
  const element = $derived(capture.element && scaled(box(capture.element), 1 / k));
  const told = $derived(JSON.stringify(element));
  let drag = $state.raw<{ from: { x: number; y: number }; on?: Box }>();
  /** `drawn`: with what Edit put on it, and `url` the picture that shows it. */
  let taken = $state.raw<{ rect: Box; image: HTMLCanvasElement; lifted: boolean; url: string; drawn?: HTMLCanvasElement }>();
  $effect(() => {
    const now = told ? (JSON.parse(told) as Box) : undefined;
    untrack(() => { if (drag || taken) return; if (now) spring(grown(now, look.clearance)); else { wants = 0; run(); } });
  });
  const place = (e: MouseEvent) => { const r = root!.getBoundingClientRect(); return { x: e.clientX - r.x, y: e.clientY - r.y }; };
  let pointer: { x: number; y: number } | undefined;
  function point(alt: boolean) { if (pointer && !drag && !taken) does("point", { x: pointer.x * k, y: pointer.y * k, on: alt }); }
  const inMenu = (e: Event) => !!(e.target as Element).closest?.(".actions");
  function down(e: PointerEvent) {
    if (e.button !== 0 || !shown || inMenu(e)) return;
    e.preventDefault();
    root!.focus();
    // A press beside the capture starts over, from this press.
    if (taken) { if (taken.lifted) snap(); taken = undefined; }
    try { root!.setPointerCapture(e.pointerId); } catch { /* a press that is over already */ }
    drag = { from: place(e), on: element };
  }
  function move(e: PointerEvent) {
    pointer = place(e);
    if (!drag) return point(e.altKey);
    if (drag.on && !isDrag(drag.from, pointer)) return;
    drag = { from: drag.from };
    const r = selection(drag.from, pointer, page);
    snap(r.w && r.h ? r : undefined);
  }
  function up(e: PointerEvent) {
    if (!drag) return;
    const { from, on } = drag, to = place(e);
    drag = undefined;
    if (on && !isDrag(from, to)) return take(on, grown(on, look.clearance));
    const r = selection(from, to, page);
    if (captures(r)) return take(r, r);
    snap();
    point(e.altKey);
  }
  function out() { pointer = undefined; if (!drag && !taken) does("out"); }
  function take(rect: Box, lit: Box) {
    const image = cut(shown!, pixels(rect, page, { w: capture.size[0], h: capture.size[1] }));
    snap(lit);
    taken = { rect, image, lifted: false, url: "" };
    does("taken");
  }
  /** Capture Image…: it springs from its place to the middle. */
  function lift(rect: Box) {
    const image = cut(shown!, pixels(rect, page, { w: capture.size[0], h: capture.size[1] }));
    taken = { rect, image, lifted: true, url: image.toDataURL("image/png") };
    does("taken");
    snap(rect);
    goal = lifted(rect, { w: look.menu.width, h: menuHeight(sections(capture.rows, "", room)) }, page).image;
    run();
  }
  /** The page scrolls under the mode [#195]: a wheel's lines are 40 px each. */
  function wheel(e: WheelEvent) {
    e.preventDefault();
    e.stopPropagation();
    if (drag || taken) return;
    const by = e.deltaMode === 1 ? 40 : e.deltaMode === 2 ? at.h : 1, p = place(e);
    does("wheel", { x: p.x * k, y: p.y * k, width: e.deltaX * by * k, height: e.deltaY * by * k });
  }

  // The menu.
  let typed = $state(""), picked = $state(-1);
  const room = $derived(at.h - 2 * look.menu.margin);
  const rows = $derived(sections(capture.rows, typed, room)), flat = $derived(rows.flat());
  const menuAt = $derived.by(() => {
    if (!taken) return undefined;
    const whole = { w: look.menu.width, h: menuHeight(sections(capture.rows, "", room)) };
    const lit = taken.lifted ? undefined : grown(captureLit, look.ring);
    return lit ? beside(whole, lit, page) : lifted(taken.rect, whole, page).menu;
  });
  /** Where a lifted image is. */
  const captureLitOf = (rect: Box) => lens ?? rect;
  /** What stays lit once taken; the lens is there at once. */
  const captureLit = $derived(taken && !taken.lifted ? (lens ?? taken.rect) : { x: 0, y: 0, w: 0, h: 0 });
  const mine = $derived(taken?.rect);
  $effect(() => { if (mine) { typed = ""; picked = -1; field?.focus(); } });
  function choose(action: string) {
    if (!taken) return;
    const image = taken.drawn ?? taken.image;
    if (action === "copy" || action === "save") send({ do: "captureDrawn", title: action, n, text: png(image) });
    else if (action === "library") does(action, { text: png(image) });
    // Where it was on the page goes with it: an easel shows that part live.
    else if (action === "newEasel" || isEasel(action)) { const r = scaled(taken.rect, k); does(action, { text: png(image), x: r.x, y: r.y, width: r.w, height: r.h }); } else does(action);
  }
  /** Edit is done. */
  function edited(drawn?: HTMLCanvasElement) {
    if (!taken) return;
    taken = { ...taken, drawn, url: drawn || taken.lifted ? (drawn ?? taken.image).toDataURL("image/png") : "" };
    does("edited", capture.kept ? { text: png(drawn ?? taken.image) } : {});
    field?.focus();
  }
  function key(e: KeyboardEvent) {
    if (e.isComposing) return;
    // The editor's, which Escape doesn't close.
    if (capture.editor) { e.stopPropagation(); return; }
    const ctrl = (e.ctrlKey || e.metaKey) && !e.shiftKey && !e.altKey, letter = e.key.toLowerCase();
    if (e.key === "Alt") { e.preventDefault(); return point(true); }
    if (e.key === "Escape") does("close");
    else if (taken && ctrl && (letter === "c" || letter === "s")) choose(letter === "c" ? "copy" : "save");
    else if (taken && (e.key === "ArrowDown" || e.key === "ArrowUp")) {
      const by = e.key === "ArrowDown" ? 1 : -1;
      picked = picked < 0 ? (by > 0 ? 0 : flat.length - 1) : Math.min(flat.length - 1, Math.max(0, picked + by));
    } else if (taken && e.key === "Enter") { const row = flat[picked] ?? (typed.trim() ? flat[0] : undefined); if (row) choose(row.action); }
    else return;
    e.preventDefault();
    e.stopPropagation();
  }

  onMount(() => root?.focus());
  onDestroy(() => { cancelAnimationFrame(frame); does("close"); });
  const tones = $derived(capture.dark ? look.dark : look.light), m = look.menu, inner = look.radius;
  /** Round the page, but for the lens. */
  const hole = $derived.by(() => {
    if (!lens || !alpha) return undefined;
    const { x, y, w, h } = lens, r = Math.max(0, Math.min(inner, w / 2, h / 2));
    return `path(evenodd, "M0 0H${at.w}V${at.h}H0ZM${x + r} ${y}H${x + w - r}A${r} ${r} 0 0 1 ${x + w} ${y + r}V${y + h - r}A${r} ${r} 0 0 1 ${x + w - r} ${y + h}H${x + r}A${r} ${r} 0 0 1 ${x} ${y + h - r}V${y + r}A${r} ${r} 0 0 1 ${x + r} ${y}Z")`;
  });
  const cursor = $derived(taken ? "default" : element && !drag ? cursors.camera : cursors.cross);
  const drawn: Record<string, string> = {
    library: "M8 2.300a5.700 5.700 0 1 0 0 11.400 5.700 5.700 0 0 0 0-11.400Z",
    retake: "M3.200 5.300a5.500 5.500 0 1 1-.6 4M3 2v3.500h3.500", newEasel: "M8 2.500v11M2.500 8h11", easel: "M1.800 6.800C3.800 3.200 6.600 2 6.600 4.400c0 2.800-4 5.600-2.400 6.800s4.800-6 6.800-5.200-2.800 4.800-1.200 5.600 2.800-.8 4-2.400",
    edit: "M14.300 8A6.300 6.300 0 1 1 8 1.700M7 11.200l-1.900.500.500-1.900 6.300-6.300 1.400 1.400Z",
  };
  const icons: Record<string, string> = {
    kept: "M8 1.500a6.500 6.500 0 1 0 0 13 6.500 6.500 0 0 0 0-13ZM11.900 6.300l-4.700 4.900a.700.700 0 0 1-1 0L4.100 9.100a.700.700 0 0 1 1-1l1.600 1.600 4.200-4.400a.700.700 0 0 1 1 1Z",
    copy: "M5.200 1.500h5.300l3 3v5.700a1.300 1.300 0 0 1-1.300 1.300h-7a1.300 1.300 0 0 1-1.300-1.300V2.800a1.300 1.300 0 0 1 1.300-1.300ZM2.700 4.500v7a1.300 1.300 0 0 0 1.300 1.300h6.500v.4a1.300 1.300 0 0 1-1.300 1.300H2.800a1.300 1.300 0 0 1-1.300-1.300V5.800a1.300 1.300 0 0 1 1.200-1.300Z",
    save: "M7.300 1h1.400v7.300l2-2 1 1L8 11 4.300 7.300l1-1 2 2ZM3.300 5H5.500v1.400L3 7.300l5 5 5-5-2.500-.9V5h2.200A1.300 1.300 0 0 1 14 6.300v7a1.300 1.300 0 0 1-1.300 1.300H3.300A1.300 1.300 0 0 1 2 13.300v-7A1.300 1.300 0 0 1 3.300 5Z",
  };
</script>

<svelte:window onpointerdowncapture={(e) => { if (root && !root.contains(e.target as Node) && !(capture.editor && (e.target as Element).closest?.(".menu, .veil"))) does("close"); }} />
<svg width="0" height="0" class="filter" aria-hidden="true"><filter id="captureGrey" color-interpolation-filters="sRGB"><feColorMatrix values="0.22425 0.44025 0.0855 0 0  0.22425 0.44025 0.0855 0 0  0.22425 0.44025 0.0855 0 0  0 0 0 1 0" /></filter></svg>

<!-- svelte-ignore a11y_no_noninteractive_element_interactions -->
<div class="capture" role="application" aria-label={t("Capture…")} tabindex="-1" bind:this={root} {@attach cover(at.x, at.y, at.w, at.h)} style:left="{at.x}px" style:top="{at.y}px" style:width="{at.w}px" style:height="{at.h}px" style:cursor={cursor}
  onpointerdown={down} onpointermove={move} onpointerup={up} onpointercancel={() => (drag = undefined)} onpointerleave={out} onwheel={wheel} onkeydown={key} onkeyup={(e) => { if (e.key === "Alt") { e.preventDefault(); point(false); } }} oncontextmenu={(e) => e.preventDefault()}>
  {#if shown}
    <img src={shown.src} alt="" draggable="false" />
    <div class="grey" style:opacity={1 - alpha}><img src={shown.src} alt="" draggable="false" /></div>
    <div class="grey" style:clip-path={hole}><img src={shown.src} alt="" draggable="false" /></div>
    {#if taken?.drawn && !taken.lifted}<img class="lifted" src={taken.url} alt="" draggable="false" style:left="{taken.rect.x}px" style:top="{taken.rect.y}px" style:width="{taken.rect.w}px" style:height="{taken.rect.h}px" style:border-radius="{inner}px" />{/if}
    {#if taken?.lifted && lens}<img class="lifted" src={taken.url} alt="" draggable="false" style:left="{lens.x}px" style:top="{lens.y}px" style:width="{lens.w}px" style:height="{lens.h}px" style:border-radius="{inner}px" />{/if}
    {#if lens && alpha}<div class="ring" style:left="{lens.x - look.ring}px" style:top="{lens.y - look.ring}px" style:width="{lens.w + 2 * look.ring}px" style:height="{lens.h + 2 * look.ring}px" style:border-width="{look.ring}px" style:border-radius="{inner + look.ring}px" style:opacity={alpha}></div>{/if}
    {#if !taken}<div class="bubble" role="status" in:fade={{ duration: 160 }}><span>{element && !drag ? t("Click or drag to capture a portion of this page") : t("Drag to capture a portion of this page")}</span></div>{/if}
    {#if taken && menuAt}
      <div class="actions" role="menu" tabindex="-1" in:fade={{ duration: 120 }} style:left="{menuAt.x}px" style:top="{menuAt.y}px" style:width="{m.width}px" style:height="{menuHeight(rows)}px" style:background={tones.fill} style:color={tones.text}
        style:--icon={tones.icon} style:--hover={tones.hover} style:--over={tones.hoverText} style:--prompt={tones.prompt}>
        <input bind:this={field} bind:value={typed} oninput={() => (picked = -1)} placeholder={t("Send To…")} aria-label={t("Send To")} spellcheck="false" autocomplete="off" style:margin="{m.fieldTop}px {m.fieldInset}px {m.fieldGap}px" style:width="{m.width - 2 * m.fieldInset}px" style:height="{m.fieldHeight}px" style:background={tones.field} />
        {#each rows as group, s}
          {#if s}<hr style:height="{m.sectionGap}px" style:--line={tones.divider} />{/if}
          {#each group as row (row.action)}
            {const i = $derived(flat.indexOf(row))}
            <button role="menuitem" class={{ picked: i === picked }} style:height="{m.row}px" onpointerenter={() => (picked = i)} onpointerleave={() => { if (picked === i) picked = -1; }} onclick={() => choose(row.action)}>
              <svg width="16" height="16" viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">{#if icons[row.action === "library" && capture.kept ? "kept" : row.action]}<path fill-rule="evenodd" d={icons[row.action === "library" ? "kept" : row.action]} />{:else}<path d={drawn[isEasel(row.action) ? "easel" : row.action]} fill="none" stroke="currentColor" stroke-width="1.600" stroke-linecap="round" stroke-linejoin="round" />{/if}</svg>{row.title}</button>
          {/each}
        {/each}
      </div>
    {/if}
    {#if taken && capture.editor}{#key capture.editor.board.id}<CaptureEditor editor={capture.editor} image={taken.image} from={taken.lifted ? captureLitOf(taken.rect) : taken.rect} {page} {send} {open} done={edited} />{/key}{/if}
  {/if}
</div>

<style>
  .filter { position: absolute; }
  .capture { position: absolute; z-index: 4; overflow: hidden; outline: 0; touch-action: none; user-select: none; }
  img { position: absolute; inset: 0; width: 100%; height: 100%; }
  .grey { position: absolute; inset: 0; }
  .grey img { filter: url(#captureGrey); will-change: transform; }
  .capture > .lifted { inset: auto; }
  /* CaptureStyle.ring; its shadow falls outside it only. */
  .ring { position: absolute; box-sizing: border-box; border: 0 solid rgb(22 28 47); box-shadow: 0 3px 20px rgb(0 0 0 / 0.32); pointer-events: none; }
  /* [CaptureBubble] */
  .bubble { position: absolute; left: 50%; bottom: 36.5px; width: 354px; height: 65px; margin-left: -177px; border-radius: 17px; font-size: 14px; font-weight: 600; color: rgb(52 5 148 / 0.78); isolation: isolate; pointer-events: none; }
  .bubble::before { content: ""; position: absolute; inset: 0; padding: 1px; border-radius: 17px; background: linear-gradient(to right, rgb(255 153 153 / 0.35), rgb(0 71 255 / 0.35)); mask: linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0); }
  .bubble::after { content: ""; position: absolute; z-index: -1; inset: -80px -130px; background: radial-gradient(165px 102px at 165px 112px, rgb(95 45 50 / 0.3), transparent), radial-gradient(165px 112px at calc(100% - 165px) 112px, rgb(20 35 120 / 0.34), transparent); }
  .bubble span { display: grid; place-items: center; height: 100%; border-radius: 17px; background: #fff; }
  .actions { position: absolute; box-sizing: border-box; border-radius: 10px; box-shadow: 0 4px 24px rgb(0 0 0 / 0.3); cursor: default; overflow: hidden; }
  input { display: block; box-sizing: border-box; padding: 0 8px; border: 0; border-radius: 7px; outline: 0; color: inherit; font: 500 14px var(--font); }
  input::placeholder { color: var(--prompt); opacity: 1; }
  hr { position: relative; margin: 0; border: 0; }
  hr::after { content: ""; position: absolute; left: 10px; right: 10px; top: 4.25px; height: 0.5px; background: var(--line); }
  button { position: relative; z-index: 0; display: flex; align-items: center; width: 100%; padding: 0 14px 0 17px; gap: 8px; font-size: 14px; font-weight: 500; white-space: nowrap; color: inherit; }
  button svg { flex: none; color: var(--icon); }
  button.picked { color: var(--over); }
  button.picked svg { color: inherit; }
  button.picked::before { content: ""; position: absolute; z-index: -1; inset: 2px 5px; border-radius: 6px; background: var(--hover); }
</style>
