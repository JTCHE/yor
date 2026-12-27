<!-- The picture beside the import's steps (UI/Onboarding/ImportFlowArt.swift), from what is being imported. 477 × 544. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import mark from "../../brand/yor-mark.svg?url";
  import icon from "../../brand/icons/original.png?url";
  import type { Command, ImportItem, ImportState } from "./host";
  import Icon from "./Icon.svelte";
  import Glyph, { type GlyphName } from "./ImportGlyph.svelte";
  import { cross, popIn, slideIn, stay, unfold } from "./sheets";

  let { state: s, send }: { state: ImportState; send: (c: Command) => void } = $props();
  const K = 477 / 448;
  const badges: [string, GlyphName, number, number, number][] = [["tabs", "pin", 155, 145, 29], ["spaces", "spaces", 376, 120, 44], ["favorites", "star", 392, 277, 21],
    ["extensions", "puzzle", 122, 362, 23], ["archive", "archive", 288, 434, 34]];
  const tile = (id: string) => (s.step === "progress" ? s.tiles.find((t) => t.id === id)?.state ?? "waiting" : undefined);
  const picked = $derived((s.extensions ?? []).filter((x) => x.on));
  const p = $derived(s.preview?.palette), first = $derived(s.onboarding), own = $derived(first?.palette);
  const logos = import.meta.glob<string>("../../../resources/browsers/*.png", { eager: true, import: "default", query: "?url" });
  const logo = (id?: string) => Object.entries(logos).find(([path]) => id && path.endsWith(`/${id}.png`))?.[1];
  const swatch = $derived(s.step === "personalize" && first?.swatch !== undefined ? first.swatches[first.swatch] : undefined);
  const warm = $derived(s.step === "defaultBrowser");
  const one = $derived(warm ? "light-dark(#e2a585, #8a5038)" : swatch?.[0] ?? s.colours?.[0] ?? "light-dark(#dce6f0, #2a3440)");
  const two = $derived(warm ? "light-dark(#f1d9c8, #5c2a1c)" : swatch?.[1] ?? s.colours?.[1] ?? "light-dark(#c4d3e2, #151a20)");
</script>

{#snippet item(it: ImportItem)}
  {#if it.split}<span class="kind"><Glyph name="split" size={15} /></span>{:else if it.folder !== undefined}<span class="kind folder"><Glyph name={it.open ? "folderOpen" : "folder"} /></span>{:else if it.icon}<img src={it.icon} alt="" />{:else}<span class="kind globe"><Glyph name="globe" size={13} /></span>{/if}<span>{it.title}</span>{#if it.open !== undefined}<small>{it.folder}</small>{/if}
{/snippet}
{#snippet list(items: ImportItem[])}
  <ul>{#each items as it, i (it.at ?? i)}
    <li transition:unfold>
      {#if it.open !== undefined}<button aria-expanded={it.open} style:padding-left="{8 + 14 * (it.depth ?? 0)}px" onclick={() => send({ do: "importing", title: "folder", url: it.at })}>{@render item(it)}</button>
      {:else}<div style:padding-left="{8 + 14 * (it.depth ?? 0)}px">{@render item(it)}</div>{/if}
    </li>
  {/each}</ul>
{/snippet}
{#snippet extension(icon: string | undefined, size: number)}{#if icon}<img src={icon} alt="" style:width="{size}px" style:height="{size}px" />{:else}<Glyph name="puzzle" size={size * 0.75} />{/if}{/snippet}
{#snippet lines()}{#each [0.7, 0.5, 0.82, 0.6, 0.44] as w (w)}<div class="line"><i></i><u style:width="{70 * w}px"></u></div>{/each}{/snippet}
{#snippet ground(css: string)}{#key css}<div class="ground" style:background={css} in:cross={300} out:stay={300}></div>{/key}{/snippet}

<div class="art" aria-hidden={s.step !== "spaces"} style:--one={one} style:--two={two} style:--accent="color-mix(in srgb, {s.accent ?? "#8ec5e3"}, #fff var(--pale))">
  <div class="field one"></div><div class="field two"></div><div class="field light"></div><div class="grain" style:background-image="url(./grain/grain.png)"></div>
  {#key s.step}<div class="scene" in:cross out:cross>
  {#if s.step === "spaces" && s.preview && p}
    <div class="mock" style:color-scheme={p.dark ? "dark" : "light"} style:color={p.ink}>
      {@render ground(p.ground)}
      <b class="lights"><i></i><i></i><i></i></b>
      {#key s.preview.title}
        <div class={["sidebar", { off: !s.preview.on }]} style:--secondary={p.secondaryInk} style:--pill={p.pill} style:--line={p.separator} style:--folder={p.folderTint} style:--over={p.hover} in:cross={250}>
          {#if s.preview.favorites.length}<div class="favorites">{#each s.preview.favorites as f, i (i)}<span>{#if f.icon}<img src={f.icon} alt="" />{:else}<span class="kind globe"><Glyph name="globe" size={14} /></span>{/if}</span>{/each}</div>{/if}
          <h3><span>{s.preview.emoji}</span>{s.preview.title}</h3>
          {@render list(s.preview.pinned)}
          {#if s.preview.today.length}<hr />{@render list(s.preview.today)}{/if}
        </div>
      {/key}
      <div class="pane"></div>
    </div>
  {:else if s.step === "extensions" && p}
    <div class="mock store" style:color-scheme={p.dark ? "dark" : "light"} style:color={p.ink}>
      {@render ground(p.ground)}
      <b class="lights"><i></i><i></i><i></i></b>
      <div class="sidebar drawn" style:--pill={p.pill} style:--faint={p.secondaryInk}>{@render lines()}</div>
      <div class="pane">
        <div class="picked">{#each picked.slice(0, 5) as x (x.id)}<span transition:popIn={{ response: 0.3, damping: 0.8, from: 0.8 }}>{@render extension(x.icon, 16)}</span>{/each}<Icon name="puzzle" size={14} /></div>
        <div class="tiles">{#each picked.slice(0, 9) as x (x.id)}<span transition:popIn={{ response: 0.3, damping: 0.8, from: 0.8 }}>{@render extension(x.icon, 30)}</span>{/each}</div>
      </div>
    </div>
  {:else if s.step === "source" || s.step === "progress"}
    {#each [118, 140] as r (r)}<div class="orbit" style:width="{r * 2 * K}px" style:left="{(263 - r) * K}px" style:top="{272 - r * K}px"></div>{/each}
    <img class="brand" src={mark} alt="" style:left="{263 * K - 66}px" />
    {#each badges as [id, glyph, x, y, r] (id)}
      {const now = $derived(tile(id))}
      <div class={["badge", now]} style:width="{r * 2 * K}px" style:left="{(x - r) * K}px" style:top="{y - r * K}px"><Glyph name={glyph} size={r * K * 0.9} />
        {#if now === "done"}<span transition:popIn><Glyph name="done" size={Math.max(14, r * K * 0.5)} /></span>{/if}</div>
    {/each}
  {:else if warm}
    <div class="dock"></div>
    {#each first?.neighbours ?? [] as id, i (i)}<div class="beside" style:left="{i ? 368 : 64}px">{#if logo(id)}<img src={logo(id)} alt="" />{/if}</div>{/each}
    <img class="app" src={icon} alt="" /><div class="running"></div>
  {:else if (s.step === "pins" || s.step === "personalize") && first && own}
    {const making = $derived(s.step === "personalize")}
    {const bar = $derived(making && first.layout === "toolbar")}
    <div class={["mock", { making }]} style:color-scheme={own.dark ? "dark" : "light"} style:color={own.ink}>
      {@render ground(own.ground)}
      <b class="lights"><i></i><i></i><i></i></b>
      {#if making && !bar}<div class="controls" transition:fade={{ duration: 200 }}><Icon name="sidebar" size={13} /><Icon name="back" size={13} /><Icon name="forward" size={13} /><Icon name="reload" size={13} /></div>{/if}
      <div class="sidebar drawn" style:--pill={own.pill} style:--line={own.separator} style:--faint={own.secondaryInk}>
        {#if making && !bar}<div class="address" transition:slideIn>yorbrowser.com</div>{/if}
        {@render lines()}
      </div>
      <div class="pane">{#if bar}<div class="toolbar" transition:slideIn>yorbrowser.com</div>{/if}</div>
    </div>
  {:else if s.step !== "cover" && s.step !== "privacy"}
    {#each [118, 140] as r (r)}<div class="orbit" style:width="{r * 2 * K}px" style:left="{238.5 - r * K}px" style:top="{272 - r * K}px"></div>{/each}
    <div class="badge key" style:width="132px" style:left="172.5px" style:top="206px"><Glyph name={s.takes === "html" ? "bookmark" : "key"} size={62} /></div>
  {/if}
  </div>{/key}
</div>

<style>
  .art { --pale: 35%; position: absolute; left: 451px; top: 0; width: 477px; height: 544px; overflow: hidden; background: light-dark(#ededed, #0f0f0f); mask: linear-gradient(90deg, transparent, rgb(0 0 0 / 0.6) 14%, #000 30%); }
  @media (prefers-color-scheme: dark) { .art { --pale: 25%; } }
  .field { position: absolute; border-radius: 50%; transition: background 0.45s ease-in-out; }
  .one { left: 198.500px; top: -78px; width: 340px; height: 460px; background: var(--one); opacity: 0.75; filter: blur(70px); }
  .two { left: 258.500px; top: 282px; width: 300px; height: 360px; background: var(--two); opacity: 0.7; filter: blur(80px); }
  .light { left: 108.500px; top: 162px; width: 220px; height: 300px; background: #fff; opacity: 0.55; filter: blur(60px); }
  @media (prefers-color-scheme: dark) { .one { opacity: 0.55; } .two { opacity: 0.5; } .light { opacity: 0.06; } }
  .grain { position: absolute; inset: 0; opacity: 0.07; mix-blend-mode: multiply; }
  .orbit { position: absolute; box-sizing: border-box; aspect-ratio: 1; border: 1px solid light-dark(rgb(0 0 0 / 0.18), rgb(255 255 255 / 0.14)); border-radius: 50%; }
  .brand { position: absolute; top: 206px; width: 132px; height: 132px; filter: drop-shadow(0 6px 18px rgb(0 0 0 / 0.18)); }
  .badge { position: absolute; display: grid; place-items: center; box-sizing: border-box; aspect-ratio: 1; border: 2.500px solid light-dark(#fff, rgb(255 255 255 / 0.12)); border-radius: 50%; color: var(--accent); background: light-dark(#f2f2f2, rgb(33 33 33 / 0.92));
    box-shadow: 0 3px 16px rgb(0 0 0 / 0.12); transition: opacity 0.35s, scale 0.35s cubic-bezier(0.3, 1.4, 0.6, 1); }
  .scene { position: absolute; inset: 0; }
  .waiting, .failed { opacity: 0.4; }
  .working { scale: 1.08; }
  .badge span { position: absolute; right: 0; bottom: 0; display: grid; border-radius: 50%; color: light-dark(#000, #fff); background: light-dark(#fff, #212121); }
  .mock { position: absolute; left: 132px; top: 80px; width: 520px; height: 520px; border-radius: 18px; overflow: hidden; box-shadow: 0 10px 48px rgb(0 0 0 / 0.18), inset 0 0 0 0.5px rgb(255 255 255 / 0.6); }
  .ground { position: absolute; inset: 0; }
  .lights { position: absolute; left: 19px; top: 20px; display: flex; gap: 9px; }
  .lights i { width: 13px; height: 13px; border-radius: 50%; background: #ff5f57; }
  .lights i:nth-child(2) { background: #febc2e; }
  .lights i:nth-child(3) { background: #28c840; }
  .sidebar { position: absolute; top: 48px; display: flex; flex-direction: column; gap: 10px; box-sizing: border-box; width: 236px; padding: 0 12px; }
  /* All of the space's: it scrolls, with a soft end [SidebarPreview]. */
  .sidebar:not(.drawn) { height: 416px; padding-bottom: 24px; overflow: hidden auto; scrollbar-width: none; mask: linear-gradient(#000 calc(100% - 32px), transparent); }
  .sidebar > :global(*) { flex: none; }
  .off { opacity: 0.35; }
  .favorites { display: grid; grid-template-columns: repeat(4, 1fr); gap: 7px; }
  .favorites span { display: grid; place-items: center; height: 40px; border-radius: 10px; background: var(--pill); }
  h3 { display: flex; gap: 6px; margin: 0 0 0 4px; font-size: 12px; font-weight: 600; color: var(--secondary); }
  h3 span { font-weight: 400; }
  ul { margin: 0; padding: 0; list-style: none; }
  li { height: 30px; margin-bottom: 1px; }
  li > * { display: flex; align-items: center; gap: 9px; box-sizing: border-box; width: 100%; height: 30px; padding: 0 8px; border: 0; border-radius: 8px; font: inherit; font-size: 13px; text-align: left; color: inherit; background: none; }
  li button:hover { background: var(--over); }
  li span:not(.kind) { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  li small { font-size: 11px; opacity: 0.45; }
  li img, .favorites img { flex: none; width: 16px; height: 16px; border-radius: 3px; }
  .kind { flex: none; display: grid; place-items: center; width: 16px; color: var(--secondary); }
  .kind.folder { color: var(--folder); }
  .kind.globe { opacity: 0.7; }
  hr { width: calc(100% - 12px); height: 1px; margin: -4px auto; border: 0; background: var(--line); }
  .dock { position: absolute; left: 88px; top: 205px; box-sizing: border-box; width: 420px; height: 167px; border: 1px solid light-dark(rgb(255 255 255 / 0.45), rgb(255 255 255 / 0.18)); border-radius: 30px; background: light-dark(rgb(255 255 255 / 0.32), rgb(255 255 255 / 0.16)); }
  .beside { position: absolute; top: 235px; box-sizing: border-box; width: 106px; height: 106px; border: 1px solid light-dark(rgb(255 255 255 / 0.7), rgb(255 255 255 / 0.25)); border-radius: 24px; background: linear-gradient(light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.22)), light-dark(rgb(255 255 255 / 0.3), rgb(255 255 255 / 0.1))); }
  .beside:has(img) { display: grid; place-items: center; border: 0; background: none; }
  .beside img { width: 131.700px; height: 131.700px; opacity: 0.85; }
  .app { position: absolute; left: 179.500px; top: 110px; width: 179px; height: 179px; filter: drop-shadow(0 8px 16px rgb(0 0 0 / 0.22)); }
  .running { position: absolute; left: 264px; top: 333px; width: 10px; height: 10px; border-radius: 50%; background: #1f1f1f; }
  .making { left: 90px; }
  .making .pane { left: 216px; }
  .making .sidebar { width: 210px; }
  .drawn { gap: 12px; padding: 0 16px; }
  .line:nth-last-child(5) { margin-top: 8px; }
  .store { left: 96px; }
  .store .sidebar { width: 120px; }
  .store .pane { left: 126px; padding: 14px 16px; box-sizing: border-box; --fill: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.08)); color: light-dark(rgb(0 0 0 / 0.55), rgb(255 255 255 / 0.55)); }
  .picked { display: flex; align-items: center; gap: 8px; box-sizing: border-box; width: fit-content; height: 34px; padding: 0 12px; border-radius: 9px; background: var(--fill); }
  .picked span, .tiles span { display: grid; place-items: center; }
  .tiles { display: grid; grid-template-columns: repeat(3, 58px); gap: 12px; margin-top: 18px; }
  .tiles span { height: 58px; border-radius: 14px; background: var(--fill); }
  .controls { position: absolute; left: 80px; top: 13.500px; display: flex; gap: 2px; align-items: center; width: 124px; height: 26px; color: light-dark(rgb(0 0 0 / 0.45), rgb(255 255 255 / 0.55)); }
  .controls :global(svg) { width: 24px; }
  .controls :global(svg:first-child) { margin-right: auto; }
  .line { display: flex; align-items: center; gap: 9px; color: var(--faint); transition: color 0.3s ease-in-out; }
  .line i { width: 16px; height: 16px; border-radius: 4px; background: currentColor; opacity: 0.35; }
  .line u { height: 8px; border-radius: 4px; background: currentColor; opacity: 0.25; }
  .address { box-sizing: border-box; height: 34px; margin: 0 -8px -4px; padding: 0 11px; border-radius: 9px; font-size: 12.500px; line-height: 34px; background: var(--pill); }
  .toolbar { height: 30px; padding: 0 10px; border-bottom: 1px solid light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.08)); font-size: 10.500px; line-height: 30px; color: light-dark(rgb(0 0 0 / 0.6), rgb(255 255 255 / 0.6)); }
  .pane { position: absolute; left: 242px; top: 10px; width: 400px; height: 500px; border-radius: 10px; background: light-dark(#fff, #1f1f1f); box-shadow: 0 1px 6px rgb(0 0 0 / 0.12); }
</style>
