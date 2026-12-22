<script lang="ts">
  // AppIconPicker.swift: the icon in use beside those to pick, the ready-made ones, then one's own.
  import { t } from "./l10n";
  import type { AppIconChoice, AppIconState, Command } from "./host";
  import Icon from "./Icon.svelte";
  import { iconSizes } from "./picture";
  import plain from "../../../engine/chromium/branding/desktop/256.png?url";

  let { icons, send }: { icons: AppIconState; send: (c: Command) => void } = $props();
  const files = Object.fromEntries(Object.entries(import.meta.glob<string>("../../../resources/app-icons/*.png", { eager: true, import: "default", query: "?url" })).map(([path, url]) => [path.split("/").at(-1)!.replace(".png", ""), url]));
  /** The Mac's pictures have the Dock's margin around their tile: here a tile is as large as its place. */
  const TILE = 824 / 1024;
  const source = (id: string) => (id === "plain" ? plain : id === "custom" ? (icons.own ? `data:image/png;base64,${icons.own}` : "") : files[id] ?? "");
  let failed = $state(""), over = $state(false);

  async function pick(id: string) {
    failed = "";
    if (id === "plain") return send({ do: "appIcon", title: id });
    const paths = await iconSizes(source(id), icons.sizes, id === "custom" ? 1 : TILE);
    if (paths) send({ do: "appIcon", title: id, paths });
  }
  async function take(file?: File) {
    if (!file) return;
    const url = await new Promise<string>((done) => { const r = new FileReader(); r.onload = () => done(r.result as string); r.onerror = () => done(""); r.readAsDataURL(file); });
    const paths = url ? await iconSizes(url, icons.sizes, 1) : undefined;
    failed = paths ? "" : t("“%@” isn’t an image Cra can read.", file.name);
    if (paths) send({ do: "appIcon", title: "custom", paths });
  }
  function choose() {
    const field = Object.assign(document.createElement("input"), { type: "file", accept: "image/*", onchange: () => take(field.files?.[0]) });
    field.click();
  }
  const zoom = (id: string) => (id === "plain" || id === "custom" ? 1 : 1 / TILE);
</script>

{#snippet art(id: string, side: number)}<i class="art" style:width="{side}px" style:height="{side}px">{#if source(id)}<img src={source(id)} alt="" draggable="false" style:scale={zoom(id)} />{:else}<Icon name="plus" size={side * 0.28} />{/if}</i>{/snippet}
{#snippet row(choices: AppIconChoice[], name: string)}
  <div class="tiles" role="radiogroup" aria-label={name}>{#each choices as c (c.id)}
    <button role="radio" aria-checked={c.id === icons.current} aria-label={c.label} title={c.name} onclick={() => pick(c.id)}>{@render art(c.id, 45)}<span>{c.name}</span></button>
  {/each}</div>
{/snippet}

<div class="card first">
  <div class="now" role="img" aria-label={t("Current icon: %@", icons.name)}>{@render art(icons.current, 90)}<b>{t("CURRENT ICON")}</b><strong>{icons.name}</strong></div>
  {@render row(icons.marks, t("Icon"))}
</div>
<h3>{t("Ready-made")}</h3>
<div class="card">{@render row(icons.readyMade, t("Ready-made"))}</div>
<h3>{t("Your own")}</h3>
<div class={["card own", { over }]} role="group" aria-label={t("Your own icon")} ondragover={(e) => { e.preventDefault(); over = true; }} ondragleave={() => (over = false)} ondrop={(e) => { e.preventDefault(); over = false; void take(e.dataTransfer?.files[0]); }}>
  <button class="mine" aria-pressed={icons.current === "custom"} onclick={() => (icons.own ? pick("custom") : choose())}>{@render art("custom", 45)}<span>{t("Your own icon")}{#if icons.current === "custom"}<b>{t("CURRENT ICON")}</b>{/if}</span></button>
  {#if icons.own}<button class="plain" onclick={() => send({ do: "appIcon", title: "remove" })}>{t("Remove")}</button>{/if}
  <button class="plain" onclick={choose}>{t("Choose Image…")}</button>
</div>
<p role="status">{failed || t("Pick any image or drop one on “Your own icon”. The windows have it at once, the launcher and the shortcuts as soon as the desktop looks at them again.")}</p>

<style>
  .card { margin-bottom: 20px; border-radius: 5.5px; background: light-dark(rgb(255 255 255 / 0.6), rgb(255 255 255 / 0.05)); box-shadow: inset 0 0 0 1px var(--line); }
  .first { display: flex; align-items: center; }
  h3 { margin: 14px 0 6px; font-size: 13px; font-weight: 600; }
  .now { display: flex; flex: none; flex-direction: column; align-items: center; gap: 2px; box-sizing: border-box; width: 164px; padding: 12px 8px; border-right: 1px solid var(--line); text-align: center; }
  .now b, .mine b { font-size: 10px; font-weight: 600; color: var(--accent); }
  .now strong { position: static; font-size: 14px; font-weight: 600; line-height: 1.2; color: inherit; }
  .art { display: grid; place-items: center; border-radius: 22.3%; }
  .art:not(:has(img)) { border: 1.5px dashed var(--dim); box-sizing: border-box; color: var(--dim); }
  .art img { width: 100%; height: 100%; object-fit: contain; }
  .tiles { display: flex; flex-wrap: wrap; gap: 8px 0; padding: 10px 8px; }
  .tiles button { display: flex; flex-direction: column; align-items: center; gap: 8px; width: 66px; padding: 5px 0 0; font-size: 11px; }
  .tiles span { width: 66px; text-align: center; }
  [aria-checked="true"], .mine[aria-pressed="true"] > span { font-weight: 600; color: var(--accent); }
  [aria-checked="true"] .art, .mine[aria-pressed="true"] .art { outline: 2.5px solid var(--accent); outline-offset: 2.5px; }
  .own { display: flex; align-items: center; gap: 8px; height: 70px; padding-right: 16px; }
  .over { box-shadow: inset 0 0 0 2px var(--accent); }
  .mine { display: flex; flex: 1; align-items: center; gap: 16px; height: 100%; padding: 0 18px; font-size: 14px; font-weight: 600; text-align: left; }
  .mine > span { display: flex; flex-direction: column; gap: 3px; }
  .plain { flex: none; height: 22px; padding: 0 9px; border-radius: 5.5px; font-size: 13px; background: light-dark(#fff, rgb(255 255 255 / 0.12)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.12); }
  p { margin: -12px 4px 20px; font-size: 11px; color: var(--dim); }
</style>
