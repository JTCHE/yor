<script lang="ts">
  import { t } from "./l10n";
  import type { Command } from "./host";
  let { send }: { send: (c: Command) => void } = $props();
  const emojis = ["⭐", "🌱", "🏠", "💼", "🎨", "🎮", "📚", "🎵", "🚀", "☕"];
  let emoji = $state(emojis[0]!);
  let name = $state("");
  const focus = (node: HTMLInputElement): void => { node.focus(); };
  function make(event: SubmitEvent) {
    event.preventDefault();
    if (name.trim()) send({ do: "createSpace", title: name.trim(), emoji });
  }
</script>

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) send({ do: "cancelSpace" }); }}>
  <form aria-label={t("Create a Space")} onsubmit={make}>
    <h2>{t("Create a Space")}</h2>
    <div class="icons">{#each emojis as e (e)}<button type="button" class={{ on: e === emoji }} aria-pressed={e === emoji} onclick={() => (emoji = e)}>{e}</button>{/each}</div>
    <input {@attach focus} bind:value={name} aria-label={t("Name of the space")} placeholder={t("Space Name…")} spellcheck="false" autocomplete="off"
      onkeydown={(e) => { if (e.key === "Escape") { e.stopPropagation(); send({ do: "cancelSpace" }); } }} />
    <footer><button type="button" onclick={() => send({ do: "cancelSpace" })}>{t("Cancel")}</button><button class="go" disabled={!name.trim()}>{t("Create Space")}</button></footer>
  </form>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; display: grid; place-items: center; }
  form { width: 340px; padding: 20px; border-radius: 12px; color: light-dark(#1c1c1e, #ececec); background: light-dark(rgb(255 255 255 / 0.97), rgb(30 30 32 / 0.97)); box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.18)); }
  h2 { margin: 0 0 14px; font-size: 15px; font-weight: 600; text-align: center; }
  .icons { display: grid; grid-template-columns: repeat(10, 1fr); margin-bottom: 12px; }
  .icons button { display: grid; place-items: center; height: 30px; border-radius: 7px; font-size: 15px; }
  .icons .on { background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.16)); }
  input { width: 100%; height: 36px; padding: 0 12px; border: 0; border-radius: 9px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.09)); color: inherit; font: 13px var(--font); user-select: text; outline: 0; }
  footer { display: flex; justify-content: end; gap: 8px; margin-top: 16px; }
  footer button { padding: 7px 13px; border-radius: 8px; font-size: 13px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); }
  footer .go { background: #2f7cf6; color: #fff; }
  footer .go:disabled { opacity: 0.45; }
</style>
