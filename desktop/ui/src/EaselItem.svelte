<!-- One thing on an easel, where it is on the canvas [EaselSheetView.draw, EaselCards]. -->
<script lang="ts">
  import { band as bandOf, linesOf } from "./captureEditor";
  import { look } from "./easels";
  import { t } from "./l10n";
  import Favicon from "./Favicon.svelte";
  import type { EaselItem } from "./host";

  let { item, source, stroke = look.stroke, hovered = false, outlined = false, hidden = false, band = false }: {
    item: EaselItem; /** Where a file of its folder is. */ source: (file: string, item: EaselItem) => string; stroke?: number; hovered?: boolean; /** A click would pick this shape: a thin edge along its lines. */ outlined?: boolean; /** Its text is being typed. */ hidden?: boolean; /** On a capture [Easel.CaptureText]: the text has a black band, also while it is typed. */ band?: boolean;
  } = $props();
  const f = $derived(item.frame);
  /** From the frame's corner. */
  const path = $derived.by(() => {
    const p = item.points ?? [], at = (i: number) => `${p[i]! - f.x} ${p[i + 1]! - f.y}`;
    if (item.kind === "arrow") return `M${at(0)}L${at(2)}M${at(4)}L${at(2)}L${at(6)}`;
    let d = p.length ? `M${at(0)}` : "";
    for (let i = 2; i < p.length; i += 2) d += `L${at(i)}`;
    return d;
  });
  const arrow = "M4 14 14 4M6 4h8v8";
  let words = $state<HTMLElement>(), behind = $state("");
  $effect(() => {
    if (!band || !words) return;
    void [item.text, item.size, item.style, f.width];
    behind = bandOf(linesOf(words));
  });
  let failed = $state(false);
  $effect(() => { void item.file; failed = false; });
</script>

<div class={["item", item.kind, item.style, { band }]} data-item={item.id} style:left="{f.x}px" style:top="{f.y}px" style:width="{f.width}px" style:height="{f.height}px" style:color={item.colour} style:--fill={look.fillOpacity} style:--stroke={stroke} style:--edge={outlined ? stroke + 2 * look.hoverEdge : undefined}>
  {#if item.kind === "text"}{#if band}<svg><path class="band" d={behind} /></svg><p bind:this={words} class={{ none: !item.text, typed: hidden }} style:font-size="{item.size}px">{item.text || t(look.textPlaceholder)}</p>{:else if !hidden}<p class={{ none: !item.text }} style:font-size="{item.size}px">{item.text || t(look.textPlaceholder)}</p>{/if}
  {:else if item.kind === "rectangle"}<svg class={{ open: item.outlined }}>{#if outlined}<rect class="edge" width={f.width} height={f.height} />{/if}<rect width={f.width} height={f.height} /></svg>
  {:else if item.kind === "ellipse"}<svg class={{ open: item.outlined }}>{#if outlined}<ellipse class="edge" cx={f.width / 2} cy={f.height / 2} rx={f.width / 2} ry={f.height / 2} />{/if}<ellipse cx={f.width / 2} cy={f.height / 2} rx={f.width / 2} ry={f.height / 2} /></svg>
  {:else if item.kind === "arrow" || item.kind === "freehand"}<svg>{#if outlined}<path class="edge" d={path} />{/if}<path d={path} /></svg>
  {:else if item.kind === "image"}{#if item.file && !failed}<img src={source(item.file, item)} alt={item.alt ?? ""} draggable="false" onerror={() => (failed = true)} />{/if}
  {:else if item.kind === "link"}
    <div class="shot">{#if item.file && !failed}<img src={source(item.file, item)} alt="" draggable="false" onerror={() => (failed = true)} />{/if}
      {#if item.video}<svg class="play" width="56" height="56" viewBox="0 0 56 56" aria-hidden="true"><circle cx="28" cy="28" r="28" fill="rgb(0 0 0 / 0.55)" /><path d="M22 16v24l18-12Z" fill="#fff" /></svg>{/if}</div>
    <div class="foot" style:height="{Math.min(look.linkBar, f.height)}px"><i>{#if item.icon}<img src={source(item.icon, item)} alt="" draggable="false" />{:else}<Favicon url={item.url} />{/if}</i><b>{item.title}</b>
      <span class="chip"><svg width="18" height="18" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d={arrow} /></svg></span></div>
  {:else}
    {#if item.file && !failed}<img src={source(item.file, item)} alt="" draggable="false" onerror={() => (failed = true)} />{/if}
    {#if hovered && item.buttons}
      <div class="over" style:height="{look.captureBar}px" style:inset="auto {look.captureInset}px {look.captureInset}px"><Favicon url={item.url} /><span style:margin-right="{f.x + f.width - look.captureInset - (item.buttons[0]?.at.x ?? f.x + f.width - look.captureInset) + 6}px">{item.title}</span></div>
      {#each item.buttons as b (b.name)}<span class="flip" title={b.title} style:left="{b.at.x - f.x}px" style:top="{b.at.y - f.y}px" style:width="{b.at.width}px" style:height="{b.at.height}px">
        {#if b.name === "open"}<svg width="11" height="11" viewBox="0 0 18 18" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d={arrow} /></svg>{:else}<svg width="9" height="10" viewBox="0 0 9 10" fill="currentColor" aria-hidden="true"><path d={b.name === "showLive" ? "M1 .6v8.800l7.400-4.400Z" : "M1 .5h2.500v9H1ZM5.500.5H8v9H5.500Z"} /></svg>{/if}</span>{/each}
    {/if}
  {/if}
</div>

<style>
  .item { position: absolute; }
  svg { display: block; overflow: visible; }
  .item > svg { position: absolute; inset: 0; width: 100%; height: 100%; }
  rect, ellipse { fill: currentColor; fill-opacity: var(--fill); stroke: currentColor; stroke-width: var(--stroke); stroke-linejoin: round; }
  .item > svg path { fill: none; stroke: currentColor; stroke-width: var(--stroke); stroke-linejoin: round; stroke-linecap: round; }
  .open :is(rect, ellipse) { fill: none; }
  /* The easel's blue. */
  .item > svg .edge { fill: none; stroke: rgb(127 184 214); stroke-width: var(--edge); }
  p { margin: 0; padding: 0 6px 0 2px; white-space: pre-wrap; overflow-wrap: break-word; line-height: normal; }
  p.none { opacity: 0.3; }
  .item > svg .band { fill: #000; stroke: none; }
  .band p { position: relative; padding: 0 7px; font-weight: 700; text-align: center; }
  .band.wide p { font-weight: 900; }
  .band p.none { opacity: 0.6; text-align: left; }
  .band p.typed { visibility: hidden; }
  /* [EaselSheetView.font] The canvas has the same on its field (Easel.svelte). */
  .text { font-family: var(--font); font-weight: 500; }
  .text.serif { font-family: "New York", Georgia, "Noto Serif", "DejaVu Serif", serif; font-weight: 400; }
  .text.wide { font-family: "Arial Black", var(--font); font-weight: 900; }
  .text.mono { font-family: ui-monospace, "Cascadia Mono", Consolas, "DejaVu Sans Mono", monospace; font-weight: 700; }
  .image img { display: block; width: 100%; height: 100%; }
  .link { box-sizing: border-box; border-radius: 10px; background: #000; overflow: hidden; }
  .link::after { content: ""; position: absolute; inset: 0; border: 1.5px solid #686a6b; border-radius: 10px; pointer-events: none; }
  .shot { position: relative; height: calc(100% - 59px); background: #686a6b; }
  .shot img { display: block; width: 100%; height: 100%; object-fit: cover; }
  .play { position: absolute; left: calc(50% - 28px); top: calc(50% - 28px); }
  .foot { position: absolute; inset: auto 0 0; display: flex; align-items: center; box-sizing: border-box; padding: 0 17.5px 0 17px; color: #d8d8d8; background: #000; }
  .foot i { flex: none; width: 26px; height: 26px; margin-right: 15px; }
  .foot i :global(*) { width: 26px; height: 26px; }
  .foot b { flex: 1; min-width: 0; margin-right: 12px; font-size: 21px; font-weight: 500; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .chip { flex: none; display: grid; place-items: center; width: 36px; height: 36px; border-radius: 8px; color: rgb(140 140 140); background: #1b1b1b; }
  .capture { border-radius: 10px; background: #000; overflow: hidden; }
  .capture::after { content: ""; position: absolute; inset: 0; border: 1px solid #686a6b; border-radius: 10px; pointer-events: none; }
  .capture > img { display: block; width: 100%; height: 100%; object-fit: contain; }
  .over { position: absolute; display: flex; align-items: center; gap: 6px; padding-left: 12px; border-radius: 8px; color: #fff; background: #252832; box-shadow: 0 1px 1.5px rgb(0 0 0 / 0.17); font-size: 14px; }
  .over span { flex: 1; min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .flip { position: absolute; display: grid; place-items: center; border-radius: 5px; color: rgb(255 255 255 / 0.7); background: rgb(246 246 246 / 0.11); }
</style>
