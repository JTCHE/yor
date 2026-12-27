<!-- The member card of Settings' first tab, and what is done with it (MemberCardView.swift). -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Command, MemberCardState } from "./host";
  import Icon from "./Icon.svelte";
  import { art, draw, flat, onCard, size, tilted } from "./memberCard";
  import { moves } from "./motion";

  let { card, send }: { card: MemberCardState; send: (c: Command) => void } = $props();
  let picture = $state(""), mask = $state(""), tilt = $state(flat), copied = $state(false), naming = $state(false), typed = $state("");
  const words = $derived(t("OPEN\nSOURCE"));
  const face = (scale = 2) => draw(card, words, getComputedStyle(document.body).fontFamily || "sans-serif", scale);
  $effect(() => {
    const now = () => { picture = face().toDataURL("image/png"); mask = art(() => "#000").toDataURL("image/png"); };
    now();
    // Its letters, once there.
    let gone = false;
    void document.fonts?.ready.then(() => { if (!gone) now(); });
    return () => (gone = true);
  });
  function over(event: PointerEvent) {
    const flatCard = (event.currentTarget as HTMLElement).getBoundingClientRect(), x = event.clientX - flatCard.left, y = event.clientY - flatCard.top;
    tilt = onCard(x, y, tilt.on) ? tilted(x, y, !moves()) : { ...flat, x: tilt.x, y: tilt.y };
  }
  async function copy() {
    const blob = await new Promise<Blob | null>((done) => face().toBlob(done, "image/png"));
    if (!blob) return;
    await navigator.clipboard.write([new ClipboardItem({ "image/png": blob })]);
    copied = true;
    setTimeout(() => (copied = false), 2000);
  }
  /** The computer's own share window, where it has one (Windows). */
  const shares = !!navigator.canShare?.({ files: [new File([], "card.png", { type: "image/png" })] });
  async function share() {
    const blob = await new Promise<Blob | null>((done) => face().toBlob(done, "image/png"));
    if (blob) await navigator.share({ files: [new File([blob], "My Yor Card.png", { type: "image/png" })], title: t("My Cra card") }).catch(() => {});
  }
  const save = () => send({ do: "memberCard", title: "save", text: face().toDataURL("image/png").split(",")[1] });
  const name = (text: string) => { naming = false; send({ do: "memberCard", title: "name", text }); };
  const focus = (node: HTMLInputElement) => { node.focus(); node.select(); };
</script>

<div class="column">
  <div class="place" role="presentation" style:width="{size.w}px" style:height="{size.h}px" onpointermove={over} onpointerleave={() => (tilt = { ...flat, x: tilt.x, y: tilt.y })}>
    <div class={["face", { on: tilt.on }]} style:transform="scale({tilt.scale}) rotateY({tilt.yaw}deg) rotateX({tilt.pitch}deg)">
      {#if picture}<img src={picture} width={size.w} height={size.h} draggable="false" alt="{card.name}, {card.nickname}, {card.since}" />{/if}
      <i style:mask-image={mask && `url(${mask})`} style:background="radial-gradient(circle {size.w * 1.2}px at {tilt.x * size.w - size.pad}px {tilt.y * size.h - size.pad}px, rgb(255 255 255 / 0.35), rgb(255 255 255 / 0))"></i>
    </div>
  </div>
  <div class="acts">
    {#if shares}<button title={t("Share your card")} aria-label={t("Share your card")} onclick={() => void share()}><Icon name="share" size={18} line={1.4} /></button>{/if}
    <button title={t("Save your card as a picture")} aria-label={t("Save your card as a picture")} onclick={save}><Icon name="save" size={18} line={1.4} /></button>
    <button title={t("Copy your card")} aria-label={t("Copy your card")} onclick={() => void copy()}><Icon name={copied ? "check" : "copy"} size={18} line={1.4} /></button>
    <button title={t("Edit the name on your card")} aria-label={t("Edit the name on your card")} aria-expanded={naming} onclick={() => { typed = card.chosen; naming = !naming; }}><Icon name="pencil" size={18} line={1.4} /></button>
    {#if naming}
      <form class="name" onsubmit={(e) => { e.preventDefault(); name(typed); }}>
        <b>{t("Name on your card")}</b>
        <input bind:value={typed} placeholder={card.account} aria-label={t("Full name")} spellcheck="false" autocomplete="off" {@attach focus} onkeydown={(e) => { if (e.key === "Escape") { e.preventDefault(); e.stopPropagation(); naming = false; } }} />
        <footer><button type="button" title={t("Use your account’s full name")} onclick={() => name("")}>{t("Reset")}</button><span></span><button type="button" onclick={() => (naming = false)}>{t("Cancel")}</button><button class="done">{t("Done")}</button></footer>
      </form>
    {/if}
  </div>
</div>

<style>
  .column { flex: none; }
  .place { perspective: 360px; }
  .face { position: relative; height: 100%; border-radius: 6px; box-shadow: 0 4px 10px rgb(0 0 0 / 0.18); transition: transform 0.3s ease-out; }
  .face.on { transition-duration: 0.1s; }
  img { display: block; border-radius: 6px; }
  i { position: absolute; left: 16px; top: 16px; width: 208px; height: 192px; mask-size: 100% 100%; opacity: 0; transition: opacity 0.8s ease-out; pointer-events: none; }
  .on i { opacity: 1; transition: opacity 0.1s; }
  .acts { position: relative; display: flex; justify-content: center; gap: 26px; margin-top: 14px; color: var(--dim); }
  .acts > button { display: grid; place-items: center; width: 26px; height: 26px; border-radius: 6px; }
  .acts > button:hover { background: var(--line); }
  .name { position: absolute; z-index: 3; bottom: 34px; left: -10px; box-sizing: border-box; width: 260px; padding: 14px; border-radius: 10px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: light-dark(#f6f6f6, #333); box-shadow: 0 8px 30px rgb(0 0 0 / 0.3), 0 0 0 0.5px var(--line); }
  .name b { font-weight: 600; }
  input { box-sizing: border-box; width: 100%; height: 26px; margin: 12px 0; padding: 0 8px; border: 1px solid var(--line); border-radius: 6px; font: 13px var(--font); color: inherit; background: light-dark(#fff, #222); user-select: text; }
  footer { display: flex; gap: 8px; }
  span { flex: 1; }
  footer button { height: 24px; padding: 0 10px; border-radius: 5.5px; font-size: 13px; background: light-dark(#fff, rgb(255 255 255 / 0.12)); box-shadow: 0 0 0 0.5px var(--line), 0 1px 1px rgb(0 0 0 / 0.12); }
  .done { color: #fff; background: var(--accent); }
  @media (prefers-reduced-motion: reduce) { .face { transition: none; } }
</style>
