<!-- A card at the bottom of the sidebar for each tab an agent works in that isn't on screen (AgentCardView): its face, what it
     does there, and a ring that turns. -->
<script lang="ts">
  import { fade } from "svelte/transition";
  import AgentFace from "./AgentFace.svelte";
  import { around } from "./agentPages.svelte";
  import type { AgentCard, Command } from "./host";
  import { t } from "./l10n";
  import type { MenuItem } from "./menus";

  let { cards, bottom, send, open }: { cards: AgentCard[]; /** The player's height under them. */ bottom: number; send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void } = $props();
  function press(event: MouseEvent, card: AgentCard) {
    if (card.click === "open") return send({ do: "agents", title: "card", id: card.tab });
    const box = (event.currentTarget as HTMLElement).getBoundingClientRect(), run = (title: string): Command => ({ do: "agents", title, id: card.tab });
    open([{ title: card.text, off: true }, "line", ...(card.click === "handoff" ? [{ title: t("Open Handoff Window"), run: run("cardHandoff") }] : []), { title: t("Take Over"), run: run("cardTakeOver") }] as MenuItem[], box.x, box.y - 12);
  }
</script>

<div class="cards" role="group" aria-label={t("Agents at work")} style:bottom="{bottom}px">
  {#each cards as card (card.tab)}
    <button transition:fade={{ duration: 150 }} title={card.click === "takeOver" ? t("Offers Take Over: the agent works in a page with no window") : t("Opens the page the agent works in")} onclick={(e) => press(e, card)}>
      <AgentFace side={18} fill="#fff" eyes="#1f1f20" /><span>{card.text}</span><i style:background={around}></i></button>
  {/each}
</div>

<style>
  .cards { position: absolute; left: 8px; right: 8px; display: flex; flex-direction: column; gap: 5px; }
  button { display: flex; align-items: center; gap: 9px; min-height: 33px; box-sizing: border-box; padding: 5px 12px; border-radius: 6px; text-align: left; font-size: 12.5px; font-weight: 500; line-height: 15px; color: rgb(255 255 255 / 0.9); background: #1f1f20; }
  span { flex: 1; min-width: 0; display: -webkit-box; -webkit-box-orient: vertical; -webkit-line-clamp: 1; line-clamp: 1; overflow: hidden; }
  .cards:hover span { -webkit-line-clamp: 2; line-clamp: 2; }
  i { flex: none; width: 12px; height: 12px; border-radius: 50%; mask: radial-gradient(closest-side, transparent calc(100% - 1.6px), #000 calc(100% - 1.6px)); animation: turn 2.4s linear infinite; }
  @keyframes turn { to { rotate: 1turn; } }
  @media (prefers-reduced-motion: reduce) { i { animation: none; } }
</style>
