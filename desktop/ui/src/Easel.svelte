<!-- An easel's canvas in place of a page [EaselCanvasView]: the shell has what is on it (CraCore's DesktopEaselEditor) and is
     told what the hand does; the scrolling, the zoom and the sizes of texts are worked out here. -->
<script lang="ts">
  import { onMount, untrack } from "svelte";
  import { clipType, cursor, extent, hit, home, inside, laidOut, look, magnification, menuOf, pickerPlace, picture, pictureText, pinched, textWidth, visibleText, webAddress, zoomLevel, type Point } from "./easels";
  import captureLook from "./capture.json";
  import EaselItem from "./EaselItem.svelte";
  import type { Command, EaselEvent, EaselItem as Item, EaselState, Place } from "./host";
  import { t } from "./l10n";
  import type { MenuItem } from "./menus";
  import { drag, endDrag } from "./drag.svelte";

  let { easel, over = false, flat = false, send, open }: { easel: EaselState; /** In a Peek or a Little Window, with no space behind it. */ over?: boolean; /** Over a capture [EaselSheetView.editsImage]: as large as it, with no title, and its texts on a band. */ flat?: boolean; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  const board = $derived(easel.board);
  const act = (name: string, more: Omit<EaselEvent, "act"> = {}) => send({ do: "easel", id: easel.page, easel: { act: name, view: view(), ...more } });
  const source = (file: string, item: Item) => (item.kind === "capture" && item.live && easel.shots?.[item.id] ? `./easel/${item.id}.jpg?n=${easel.shots[item.id]}` : picture(easel.folder, file));

  // The canvas in its box [updateExtent]: `ext` is the part there is, in the items' own points, drawn `m` times their size.
  let box = $state<HTMLElement>(), sheet: HTMLElement, canvas: HTMLElement, measure: HTMLElement;
  let ext: Place = { x: 0, y: 0, width: 0, height: 0 };
  let m = $state(1), wide = $state(800), left = $state(0), across = $state(800);
  let placed = false;
  /** The canvas there is, which the colours of what is picked stay in. */
  let bounds = $state.raw<Place>();
  function view(): Place {
    return box && placed ? { x: ext.x + box.scrollLeft / m, y: ext.y + box.scrollTop / m, width: box.clientWidth / m, height: box.clientHeight / m } : { x: 0, y: 0, width: (box?.clientWidth ?? 0) / m, height: (box?.clientHeight ?? 0) / m };
  }
  function lay(visible: Place) {
    canvas.style.width = `${ext.width * m}px`;
    canvas.style.height = `${ext.height * m}px`;
    sheet.style.transform = `scale(${m}) translate(${-ext.x}px, ${-ext.y}px)`;
    box!.scrollLeft = (visible.x - ext.x) * m;
    box!.scrollTop = (visible.y - ext.y) * m;
    seen();
  }
  const seen = () => { const v = view(); [left, across] = [v.x, v.width]; unseen(v); };
  /** The live cards none of which is in the part shown take no pictures [EaselSheetView.isInView]. */
  let away = "";
  function unseen(v: Place) {
    const meets = (f: Place) => f.x < v.x + v.width && v.x < f.x + f.width && f.y < v.y + v.height && v.y < f.y + f.height;
    const now = board.items.filter((i) => i.kind === "capture" && i.live && !meets(i.frame)).map((i) => i.id).join(" ");
    if (placed && now !== away) act("unseen", { text: (away = now) });
  }
  function fit(shrink: boolean, visible = view(), always = false) {
    if (!box?.clientWidth || !box.clientHeight) return;
    wide = box.clientWidth;
    const to = flat ? { x: 0, y: 0, width: wide, height: box.clientHeight } : extent(home(wide), board.items.map((i) => i.frame), visible, shrink || !placed ? undefined : ext);
    if (!always && placed && to.x === ext.x && to.y === ext.y && to.width === ext.width && to.height === ext.height) return;
    [ext, placed] = [to, true];
    bounds = to;
    lay(visible);
  }
  let settling: ReturnType<typeof setTimeout> | undefined;
  /** Once the hand has let go, it shrinks back round what is there. */
  function later() { clearTimeout(settling); settling = setTimeout(() => { if (!held) fit(true); }, 150); }
  function scrolled() { fit(false); seen(); later(); }
  onMount(() => {
    // The title comes first in the file's first view.
    let told = 0;
    const tell = () => { fit(false); const width = box!.clientWidth; if (width && width !== told) { told = width; act("view", { width }); } };
    const watch = new ResizeObserver(tell);
    tell();
    watch.observe(box!);
    if (!document.activeElement || document.activeElement === document.body) box!.focus({ preventScroll: true });
    return () => { watch.disconnect(); clearTimeout(settling); cancelAnimationFrame(running); };
  });
  $effect(() => { void board.items; untrack(() => { fit(false); seen(); later(); }); });

  // View ▸ Zoom: half a level, round the middle of the view [zoomLevel]; a pinch or Ctrl and the wheel, round the pointer.
  function zoom(to: number, about: Point, at?: Point) {
    if (flat) return;
    const from = view();
    m = Math.min(look.zoomMost, Math.max(look.zoomLeast, to));
    const width = box!.clientWidth / m, height = box!.clientHeight / m;
    const now: Place = { x: about.x - ((about.x - from.x) * width) / from.width, y: about.y - ((about.y - from.y) * height) / from.height, width, height };
    if (at) now.x = pinched(now, from, home(wide), at.x);
    fit(false, now, true);
    later();
  }
  let zoomed = untrack(() => easel.board.zoom?.n);
  $effect(() => {
    const z = board.zoom;
    if (!z || z.n === zoomed) return;
    zoomed = z.n;
    untrack(() => { const v = view(); zoom(z.to === "resetZoom" ? 1 : magnification(zoomLevel(m) + (z.to === "zoomIn" ? 0.5 : -0.5)), { x: v.x + v.width / 2, y: v.y + v.height / 2 }); });
  });
  function wheel(event: WheelEvent) {
    if (!event.ctrlKey) return;
    event.preventDefault();
    const p = point(event);
    zoom(m * Math.exp(-Math.max(-50, Math.min(50, event.deltaY)) / 100), p, p);
  }

  // The hand.
  const point = (e: { clientX: number; clientY: number }): Point => { const r = box!.getBoundingClientRect(), v = view(); return { x: v.x + (e.clientX - r.x) / m, y: v.y + (e.clientY - r.y) / m }; };
  let held = $state(false), stroke = $state.raw<number[]>(), hand = $state.raw<Point>(), running = 0, last: PointerEvent | undefined, onLine = false;
  const nearEdge = (p: Point) => { if (flat) return false; const d = (p.x - view().x) * m; return board.tool === "pointer" && d >= 0 && d <= look.spaceReach; };
  function down(event: PointerEvent) {
    if (event.button !== 0) return;
    box!.focus({ preventScroll: true });
    const p = point(event);
    [held, last] = [true, event];
    box!.setPointerCapture?.(event.pointerId);
    if (board.tool === "freehand") stroke = [p.x, p.y];
    act("press", { ...p, clicks: pressed(event), extend: event.ctrlKey || event.shiftKey, edge: view().x, scale: m, ...(flat ? placeholder() : {}) });
  }
  // A pointer's press has no count of its own.
  let presses = { at: 0, x: 0, y: 0, n: 0 };
  function pressed(e: PointerEvent): number {
    const again = e.timeStamp - presses.at < 500 && Math.hypot(e.clientX - presses.x, e.clientY - presses.y) < 5;
    presses = { at: e.timeStamp, x: e.clientX, y: e.clientY, n: again ? presses.n + 1 : 1 };
    return presses.n;
  }
  function drawn(event: PointerEvent) {
    const p = point(event);
    if (stroke) stroke = [...stroke, p.x, p.y]; else act("drag", { ...p, free: event.ctrlKey, keep: event.shiftKey });
  }
  function move(event: PointerEvent) {
    hand = point(event);
    if (!held) {
      const near = nearEdge(hand);
      if (near) act("hover", { ...hand, edge: view().x, scale: m }); else if (onLine) act("leave");
      onLine = near;
      return;
    }
    last = event;
    drawn(event);
    if (!running && beyond(event)) running = requestAnimationFrame(follow);
  }
  /** How far the pointer is past the box [autoscroll]. */
  function beyond(e: PointerEvent): Point | undefined {
    const r = box!.getBoundingClientRect(), past = (v: number, a: number, b: number) => (v < a ? v - a : v > b ? v - b : 0), x = past(e.clientX, r.left, r.right), y = past(e.clientY, r.top, r.bottom);
    return x || y ? { x, y } : undefined;
  }
  function follow() {
    const by = !flat && held && last && beyond(last);
    if (!by) { running = 0; return; }
    box!.scrollLeft += by.x / 4;
    box!.scrollTop += by.y / 4;
    fit(false);
    drawn(last!);
    running = requestAnimationFrame(follow);
  }
  function up(event: PointerEvent) {
    if (!held) return;
    held = false;
    const line = stroke;
    stroke = undefined;
    if (event.type === "pointercancel") act("cancel");
    else if (line) { if (line.length >= 4) act("stroke", { points: line }); act("release", point(event)); }
    else act("release", point(event));
    later();
  }
  const leave = () => { hand = undefined; if (onLine) act("leave"); onLine = false; };

  const under = $derived(hand && hit(board.items, hand));
  /** [Easel.hoveredShape] on a capture. */
  const outlines = $derived(flat && !held && board.tool === "pointer" && under && ["rectangle", "ellipse", "arrow", "freehand"].includes(under.kind) && !board.picked.includes(under.id) ? under.id : undefined);
  const shape = $derived(hand && (held && !stroke && board.picked.length && board.tool === "pointer" && under ? "grabbing" : cursor(hand, board.items, board.tool, board.picked, board.resizes)));

  // Its keys, the shell's when it doesn't take them.
  const letters = new Set(["v", ...look.buttons.flatMap((b) => ("key" in b && b.key ? [b.key] : []))]);
  function key(event: KeyboardEvent) {
    if (event.target !== box) return;
    const name = event.key.toLowerCase(), ctrl = event.ctrlKey && !event.altKey;
    const take = (what: string, more?: Omit<EaselEvent, "act">) => { event.preventDefault(); act(what, more); };
    if (ctrl && name === "z") take(event.shiftKey ? "redo" : "undo");
    else if (ctrl && !event.shiftKey && name === "y") take("redo");
    else if (ctrl && !event.shiftKey && name === "a") take("all");
    // The browser's own: they come as copy, cut and paste.
    else if (ctrl && !event.shiftKey && ["c", "x", "v"].includes(name)) event.stopPropagation();
    else if (event.ctrlKey || event.altKey || event.metaKey) return;
    else if (event.key === "Backspace" || event.key === "Delete") { if (board.picked.length) take("key", { text: event.key }); }
    else if (event.key === "Escape") { if (board.picked.length || board.tool !== "pointer") take("key", { text: "Escape" }); }
    else if (letters.has(name) && !event.repeat) take("key", { text: name });
  }

  // The clipboard: what an easel copies is known by its token; one thing alone is also what other programs take.
  const typed = (e: Event) => e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement;
  const mine = () => !!box && box.contains(document.activeElement);
  function copy(event: ClipboardEvent) {
    if (typed(event) || !mine() || !board.picked.length || !event.clipboardData) return;
    event.preventDefault();
    const token = crypto.randomUUID(), one = board.picked.length === 1 ? board.items.find((i) => i.id === board.picked[0]) : undefined;
    event.clipboardData.setData(clipType, token);
    const text = one?.kind === "link" ? one.url : one?.kind === "text" ? one.text : undefined;
    if (text) event.clipboardData.setData("text/plain", text);
    act(event.type === "cut" ? "cut" : "copy", { text: token });
  }
  function paste(event: ClipboardEvent) {
    const data = event.clipboardData;
    if (typed(event) || !mine() || !data) return;
    event.preventDefault();
    const token = data.getData(clipType), url = webAddress(data.getData("text/plain"));
    if (token) act("paste", { text: token });
    else if (url) act("link", { text: url });
    else void add([...data.files]);
  }
  async function add(files: File[], at?: Point) {
    for (const file of files) if (file.type.startsWith("image/")) { const text = await pictureText(file); if (text) act("picture", { text, ...at }); }
  }
  const takes = (e: DragEvent) => { if (!drag.tab && !e.dataTransfer?.types.some((k) => k === "Files" || k === "text/uri-list" || k === "text/plain")) return; e.preventDefault(); e.stopPropagation(); if (e.dataTransfer) e.dataTransfer.dropEffect = drag.tab ? "move" : "copy"; };
  function drop(event: DragEvent) {
    const at = point(event), data = event.dataTransfer, tab = drag.tab;
    event.preventDefault();
    event.stopPropagation();
    if (tab) { endDrag(); if (tab.url) act("link", { text: tab.url, ...at }); return; }
    const files = [...(data?.files ?? [])].filter((f) => f.type.startsWith("image/")), url = webAddress((data?.getData("text/uri-list") || data?.getData("text/plain") || "").split(/\r?\n/).find((l) => l && !l.startsWith("#")) ?? "");
    if (files.length) void add(files, at); else if (url) act("link", { text: url, ...at });
  }

  let menued = untrack(() => easel.board.menu?.n);
  $effect(() => {
    const menu = board.menu;
    if (!menu || menu.n === menued) return;
    menued = menu.n;
    open(menuOf(menu.groups, (action) => {
      box?.focus({ preventScroll: true });
      if (action === "copy" || action === "cut") document.execCommand(action); else act("choose", { text: action });
    }), menu.x, menu.y);
  });
  function context(event: MouseEvent) {
    event.preventDefault();
    if (typed(event)) return;
    act("menu", { ...point(event), at: [event.clientX, event.clientY] });
  }

  // Texts [fittedTextFrame]: measured in the fonts there are here.
  const textPadding = $derived(flat ? 2 * captureLook.editor.padding : look.textPadding);
  /** A new text on a capture is as wide as its placeholder. */
  function placeholder() {
    const { longest } = sized({ id: "", kind: "text", frame: home(0), colour: "", size: captureLook.editor.text }, t(look.textPlaceholder));
    measure.style.width = "max-content";
    return { longest, height: measure.offsetHeight };
  }
  function sized(item: Item, text = item.text ?? "") {
    measure.classList.remove("serif", "wide", "mono");
    if (item.style) measure.classList.add(item.style);
    measure.style.fontSize = `${item.size}px`;
    measure.style.width = "max-content";
    measure.textContent = laidOut(text);
    const longest = text ? measure.offsetWidth : 0;
    measure.style.width = `${Math.max(1, textWidth(item, longest) - textPadding)}px`;
    return { longest, height: measure.offsetHeight };
  }
  const asked = new Map<string, string>();
  $effect(() => {
    const texts = board.items.filter((i) => i.kind === "text" && i.id !== board.typing);
    untrack(() => {
      for (const i of texts) {
        const key = JSON.stringify([i.text, i.size, i.style, i.fixed && i.frame.width]);
        if (asked.get(i.id) === key) continue;
        asked.set(i.id, key);
        const { longest, height } = sized(i);
        if (height && (Math.abs(Math.ceil(height) - i.frame.height) > 0.5 || Math.abs(textWidth(i, longest) - i.frame.width) > 0.5)) act("fit", { item: i.id, longest, height });
      }
    });
  });
  const typing = $derived(board.items.find((i) => i.id === board.typing));
  const type = (item: Item, text: string) => act("type", { item: item.id, text, ...sized(item, text) });
  /** The outline round a text's words under the pointer [Easel.hoverOutline]. */
  const outline = $derived.by((): Place | undefined => {
    if (!under || held || under.kind !== "text" || board.tool !== "pointer" || board.picked.includes(under.id) || board.typing === under.id) return undefined;
    const { longest } = sized(under), f = under.frame;
    if (!longest) return f;
    const { height } = sized(under, visibleText(under.text ?? ""));
    return { ...f, width: Math.min(f.width, Math.ceil(longest + textPadding)), height: Math.min(f.height, Math.max(Math.ceil((under.size ?? 0) * 1.45), Math.ceil(height))) };
  });
  const atEnd = (node: HTMLTextAreaElement): void => { node.focus({ preventScroll: true }); node.setSelectionRange(node.value.length, node.value.length); };
  const done = (event: KeyboardEvent) => { if (event.key === "Escape" || (event.key === "Enter" && event.currentTarget instanceof HTMLInputElement)) { event.preventDefault(); box!.focus({ preventScroll: true }); } };

  // Beside what is picked, in the canvas's own points.
  const titleBox = $derived.by((): Place => { const w = Math.min(look.titleWidth, Math.max(wide, 300) - 40); return { x: (Math.max(wide, 300) - w) / 2, y: look.titleTop, width: w, height: look.titleHeight }; });
  const alone = $derived(board.picked.length === 1 ? board.items.find((i) => i.id === board.picked[0]) : undefined);
  /** [Easel.SizePill.frame] */
  const pill = $derived.by(() => {
    const f = board.titlePicked ? titleBox : alone?.kind === "text" ? alone.frame : undefined;
    return f && { x: f.x - look.pillGap - look.pillWidth, y: Math.min(f.y, f.y + f.height / 2 - look.pillHeight / 2) };
  });
  const dots = (row: number, i: number, first: number) => (look.pickerWidth - (first - 1) * look.pitch - look.dot) / 2 + (row ? look.pitch / 2 : 0) + i * look.pitch;
  const square = (f: Place, by: number) => `left: ${f.x - by}px; top: ${f.y - by}px; width: ${f.width + 2 * by}px; height: ${f.height + 2 * by}px`;
  const glyphs: Record<string, string> = {
    pointer: "M4.500 2.500v12.200l3.300-3 2 4.700 2.200-.9-2-4.600h4.500Z", image: "M4 4.500h12A1.500 1.500 0 0 1 17.500 6v8.500A1.500 1.500 0 0 1 16 16H4a1.500 1.500 0 0 1-1.500-1.500V6A1.500 1.500 0 0 1 4 4.500ZM3 14l4-4 3 3 2.500-2.500L17 14.500M13 7.800h.01",
    text: "M4 16 10 3.500 16 16M6 12h8", ellipse: "M17.500 10a7.500 7.500 0 1 1-15 0 7.500 7.500 0 0 1 15 0Z", rectangle: "M5 3.500h10A1.500 1.500 0 0 1 16.500 5v10a1.500 1.500 0 0 1-1.500 1.500H5A1.500 1.500 0 0 1 3.500 15V5A1.500 1.500 0 0 1 5 3.500Z",
    arrow: "M4.500 15.500 15.500 4.500M7 4.500h8.500V13", freehand: "M2.500 8.500C5 4 8.500 2.500 8.500 5.500c0 3.500-5 7-3 8.500s6-7.500 8.500-6.500-3.500 6-1.500 7 3.500-1 5-3",
    duplicate: "M4.500 2.500h7a1.500 1.500 0 0 1 1.500 1.500v7a1.500 1.500 0 0 1-1.500 1.500h-7A1.500 1.500 0 0 1 3 11V4a1.500 1.500 0 0 1 1.500-1.500ZM15.500 7.500A1.500 1.500 0 0 1 17 9v7a1.500 1.500 0 0 1-1.500 1.500h-7A1.500 1.500 0 0 1 7 16",
  };
  const keep = (e: PointerEvent | MouseEvent) => { e.preventDefault(); e.stopPropagation(); };
  const barInset = $derived(flat ? captureLook.editor.inset : look.barInset);
  const colours = $derived(Object.entries(board.look).map(([k, v]) => `--${k}: ${v}`).join("; "));
  /** Svelte's own wheel listener can't stop the page's zoom. */
  const wheels = (node: HTMLElement) => { node.addEventListener("wheel", wheel, { passive: false }); return () => node.removeEventListener("wheel", wheel); };
</script>

<svelte:document oncopy={copy} oncut={copy} onpaste={paste} />

<div class={["easel", { over, flat }]} data-easel={board.id} style={colours}>
  <!-- svelte-ignore a11y_no_noninteractive_tabindex, a11y_no_noninteractive_element_interactions -->
  <div class="box" bind:this={box} tabindex="0" role="application" aria-label={board.title || t("Untitled Easel")} style:cursor={shape} {@attach wheels} onscroll={scrolled} onkeydown={key} oncontextmenu={context}
    onpointerdown={down} onpointermove={move} onpointerup={up} onpointercancel={up} onpointerleave={leave} ondragover={takes} ondrop={drop}>
    <div class="canvas" bind:this={canvas}><div class="sheet" bind:this={sheet}>
      {#if !flat}<input class={["title", "text", board.titleStyle ?? "standard"]} style:left="{titleBox.x}px" style:top="{titleBox.y}px" style:width="{titleBox.width}px" style:height="{titleBox.height}px" style:font-size="{board.titleSize}px"
        placeholder={t("Untitled Easel")} aria-label={t("Title")} spellcheck="false" value={board.title} onpointerdown={(e) => e.stopPropagation()} onfocus={() => act("focus")} oninput={(e) => act("title", { text: e.currentTarget.value })} onblur={() => act("finish")} onkeydown={done} />{/if}
      {#each board.items as item (item.id)}<EaselItem {item} {source} hovered={!held && under?.id === item.id} outlined={outlines === item.id} hidden={item.id === board.typing} band={flat} />{/each}
      {#if board.preview}<EaselItem item={board.preview} {source} />{/if}
      {#if typing}{#key typing.id}<textarea class={["text", typing.style ?? "standard", { none: !typing.text }]} style={square(typing.frame, 0)} style:font-size="{typing.size}px" style:color={typing.colour} placeholder={t(look.textPlaceholder)} aria-label={t("Text")} spellcheck="false" value={typing.text}
        {@attach atEnd} onpointerdown={(e) => e.stopPropagation()} oninput={(e) => type(typing!, e.currentTarget.value)} onblur={() => act("finish", { item: typing?.id })} onkeydown={done}></textarea>{/key}{/if}
      {#if stroke}<svg class="mark" style:color={board.look.ink}><polyline points={stroke.join(" ")} stroke-width={look.stroke} /></svg>{/if}
      {#if outline}<i class="outline" style={square(outline, 4)}></i>{/if}
      {#each board.items as item (item.id)}
        {#if board.picked.includes(item.id)}
          {const text = $derived(item.kind === "text")}
          <i class={["pick", item.kind, { edge: text || item.kind === "arrow" || item.kind === "freehand" }]} style={square(item.frame, text || item.kind === "arrow" || item.kind === "freehand" ? 4 : 1)}></i>
          {#if board.resizes && board.picked.length === 1}{#each [[0, 0], [1, 0], [0, 1], [1, 1]] as [x, y] (`${x}${y}`)}
            <b class="corner" style:left="{item.frame.x - (text ? 4 : 0) + x! * (item.frame.width + (text ? 8 : 0))}px" style:top="{item.frame.y - (text ? 4 : 0) + y! * (item.frame.height + (text ? 8 : 0))}px"></b>{/each}{/if}
        {/if}
        {#if board.space?.moves.includes(item.id)}<i class="pick" style={square(item.frame, 1)}></i>{/if}
      {/each}
      {#if board.band}<i class="band" style={square(board.band, 0)}></i>{/if}
      {#each board.guides as g, n (n)}<i class="guide" style={g.vertical ? `left: ${g.at - 0.5}px; top: ${g.from}px; width: 1px; height: ${g.to - g.from}px` : `left: ${g.from}px; top: ${g.at - 0.5}px; width: ${g.to - g.from}px; height: 1px`}></i>{/each}
      {#if board.space}
        {#if board.space.line}<i class="line" style="left: {left}px; top: {board.space.y - 0.5 / m}px; width: {across}px; height: {1 / m}px"></i>{/if}
        <i class="space" style="left: {left + look.spaceInset / m}px; top: {board.space.y - look.spaceSize / 2 / m}px; width: {look.spaceSize / m}px; height: {look.spaceSize / m}px; border-width: {look.spaceRing / m}px; border-radius: {look.spaceCorner / m}px"></i>
      {/if}
      {#if pill}
        <div class="pill" role="group" aria-label={t("Text")} style:left="{pill.x}px" style:top="{pill.y}px" style:width="{look.pillWidth}px" style:height="{look.pillHeight}px">
          <button tabindex="-1" aria-label={t("Larger Text")} onpointerdown={keep} onmousedown={keep} onclick={() => act("size", { n: 4 })}>+</button>
          <button tabindex="-1" class="letters" aria-label={t("Change Font")} onpointerdown={keep} onmousedown={keep} onclick={() => act("style")}>Aa</button>
          <button tabindex="-1" aria-label={t("Smaller Text")} onpointerdown={keep} onmousedown={keep} onclick={() => act("size", { n: -4 })}>−</button>
        </div>
      {/if}
      {#if board.picker && !held}
        {const at = $derived(pickerPlace(board.picker.box, bounds, board.picker.fills, flat && bounds ? { x: barInset, y: bounds.height - barInset - look.barHeight, width: captureLook.editor.bar, height: look.barHeight } : undefined))}
        <div class={["picker", at.side]} role="group" aria-label={t("Color")} style:left="{at.frame.x}px" style:top="{at.frame.y + (at.side === "below" ? look.pickerArrow : 0)}px" style:width="{at.frame.width}px" style:height="{look.pickerHeight}px" style:--tone={look.pickerTone} style:--arrow="{at.arrow}px">
          {#each board.picker.rows as row, r (r)}{#each row as dot, i (dot.shade)}
            <button tabindex="-1" class={{ black: dot.shade === "black" }} aria-label={dot.name} title={dot.name} aria-pressed={!!dot.on} style:left="{dots(r, i, board.picker.rows[0]!.length)}px" style:top="{look.dotRows[r]! - look.dot / 2}px" style:background={dot.colour} onpointerdown={keep} onclick={() => act("shade", { text: dot.shade })}>
              {#if dot.on}<svg width="20" height="20" fill="none" stroke={dot.shade === "white" || dot.shade === "yellow" ? "#000" : "#fff"} stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5.500 10.500 9 14l6-8" /></svg>{/if}</button>
          {/each}{/each}
          {#if board.picker.fills}<i class="rule" style:left="{look.pickerWidth - 5}px"></i>
            {#each [[t("Filled"), false], [t("Outline"), true]] as const as [name, open], r (name)}
              <button tabindex="-1" class="fill" aria-label={name} title={name} aria-pressed={board.picker.outlined === open} style:left="{look.pickerWidth + look.fillAt}px" style:top="{look.dotRows[r]! - look.dot / 2}px" onpointerdown={keep} onclick={() => act("outline", { free: open })}>
                <svg width="20" height="20" fill={open ? "none" : "#fff"} stroke="#fff" stroke-width="2" stroke-linejoin="round" aria-hidden="true"><rect x="5" y="5" width="10" height="10" /></svg></button>
            {/each}{/if}
        </div>
      {/if}
      <div class="measure text" bind:this={measure!} aria-hidden="true"></div>
    </div></div>
  </div>
  <div class="tools" role="toolbar" aria-label={t("Easel tools")} style:left="{barInset}px" style:bottom="{barInset}px" style:width="{flat ? captureLook.editor.bar : look.barWidth}px" style:height="{look.barHeight}px">
    {#if !flat}<i style:left="{look.divider}px"></i>{/if}
    {#each look.buttons.filter((b) => !flat || b.tool !== "duplicate") as b (b.tool)}
      <button class={{ on: b.tool === board.tool }} aria-label={t(b.name)} title={t(b.name)} aria-pressed={b.tool === "duplicate" ? undefined : b.tool === board.tool} aria-keyshortcuts={"key" in b ? b.key : undefined} style:left="{b.x}px" onpointerdown={(e) => e.preventDefault()} onmousedown={(e) => e.preventDefault()}
        onclick={() => { box?.focus({ preventScroll: true }); if (b.tool === "duplicate") act("duplicate"); else act("tool", { text: b.tool }); }}>
        <svg width="20" height="20" viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d={glyphs[b.tool]} /></svg>{#if "key" in b && b.key}<kbd>{b.key.toUpperCase()}</kbd>{/if}</button>
    {/each}
  </div>
</div>

<style>
  .easel { position: absolute; inset: 0; overflow: hidden; border-radius: var(--contentCornerRadius); color: var(--ink); background: var(--canvas); --blue: rgb(127 184 214); }
  .easel.over { background: var(--peek); border-radius: 0; }
  .easel.flat { background: none; border-radius: 0; }
  .flat .box { overflow: hidden; }
  .box { position: absolute; inset: 0; overflow: auto; outline: 0; scrollbar-width: none; touch-action: pan-x pan-y; user-select: none; }
  .canvas { position: relative; overflow: hidden; }
  .sheet { position: absolute; left: 0; top: 0; width: 0; height: 0; transform-origin: 0 0; }
  .sheet > i, .corner, .pill, .picker, .title, textarea, .measure { position: absolute; box-sizing: border-box; }
  .sheet > i, .corner { pointer-events: none; }
  .title { padding: 0 4px; border: 0; outline: 0; background: none; color: var(--ink); text-align: center; user-select: text; }
  .title.standard { font-weight: 700; }
  textarea { padding: 0 6px 0 2px; border: 0; outline: 0; resize: none; overflow: hidden; background: none; line-height: normal; white-space: pre-wrap; overflow-wrap: break-word; user-select: text; cursor: text; }
  .title::placeholder, textarea::placeholder { color: currentColor; opacity: 0.3; }
  .measure { visibility: hidden; white-space: pre-wrap; overflow-wrap: break-word; line-height: normal; }
  /* EaselItem has the same. */
  .text { font-family: var(--font); font-weight: 500; }
  .text.serif { font-family: "New York", Georgia, "Noto Serif", "DejaVu Serif", serif; font-weight: 400; }
  .text.wide { font-family: "Arial Black", var(--font); font-weight: 900; }
  .text.mono { font-family: ui-monospace, "Cascadia Mono", Consolas, "DejaVu Sans Mono", monospace; font-weight: 700; }
  /* [EaselCaptureTextField] White and bold in the middle of its band, which EaselItem draws; the placeholder at the left. */
  .flat .text { padding: 0 7px; font-weight: 700; text-align: center; }
  .flat .text.wide { font-weight: 900; }
  .flat .text.measure { padding: 0; }
  .flat textarea.none { text-align: left; }
  .flat textarea::placeholder { opacity: 0.6; }
  .mark { position: absolute; left: 0; top: 0; width: 1px; height: 1px; overflow: visible; pointer-events: none; }
  .mark polyline { fill: none; stroke: currentColor; stroke-linejoin: round; stroke-linecap: round; }
  .outline { border: 2px solid var(--blue); border-radius: 6px; margin: -1px; box-sizing: content-box !important; }
  .pick { border: 2px solid var(--blue); margin: -1px; box-sizing: content-box !important; }
  .pick.edge { border-color: rgb(120 181 242); border-radius: 6px; }
  .pick.link { border-radius: 11px; }
  .corner { width: 7.500px; height: 7.500px; margin: -3.750px; border: 2.250px solid var(--blue); border-radius: 50%; background: #000; }
  .band { border: 1px solid rgb(127 184 214 / 0.8); background: rgb(127 184 214 / 0.15); }
  .guide { background: var(--blue); }
  .line { background: rgb(0 0 0 / 0.1); }
  .space { border-style: solid; border-color: var(--blue); background: #000; }
  .pill { display: flex; flex-direction: column; padding: 4px 0; border-radius: 8px; color: var(--pillStep); background: var(--pill); box-shadow: 0 2px 8px rgb(0 0 0 / 0.15); }
  .pill::after { content: ""; position: absolute; left: calc(100% - 1px); top: calc(50% - 5.5px); border: 5.500px solid transparent; border-left: 7px solid var(--pill); border-right: 0; }
  .pill button { flex: 1; font-size: 17px; line-height: 1; text-align: center; color: inherit; }
  .pill .letters { font: 15px "Times New Roman", "Liberation Serif", serif; color: var(--pillText); }
  .picker { border-radius: 8px; background: #000; }
  .picker:not(.inside)::after { content: ""; position: absolute; left: calc(var(--arrow) - 6px); top: 100%; border: 6px solid transparent; border-top-color: #000; border-bottom: 0; }
  .picker.below::after { top: auto; bottom: 100%; border-top: 0; border-bottom: 6px solid #000; }
  .picker button { position: absolute; width: 20px; height: 20px; border-radius: 50%; }
  .picker button::before { content: ""; position: absolute; inset: -3px; }
  .picker .black { box-shadow: inset 0 0 0 1px rgb(38 38 38); }
  .picker svg { display: block; }
  .rule { position: absolute; top: 11px; bottom: 11px; width: 1px; background: var(--tone); }
  .picker .fill[aria-pressed="true"] { background: var(--tone); box-shadow: 0 0 0 2px var(--tone); }
  .tools { position: absolute; border-radius: 12px; color: var(--glyph); background: var(--bar); }
  .tools i { position: absolute; top: 4px; bottom: 4px; width: 1px; background: var(--line); }
  .tools button { position: absolute; top: 4px; display: grid; place-items: center; width: 36px; height: 36px; border-radius: 8px; color: inherit; }
  .tools button:hover { background: var(--hover); }
  .tools button.on { background: var(--picked); }
  kbd { position: absolute; right: 5.500px; bottom: 2px; font: 700 10px/1 var(--font); visibility: hidden; }
  .tools button:hover kbd, .tools .on kbd { visibility: visible; }
</style>
