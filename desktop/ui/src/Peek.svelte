<script lang="ts">
  import { t } from "./l10n";
  import { untrack } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import type { Command, EaselState, PaneState, PeekState, ShellState } from "./host";
  import Hang from "./Hang.svelte";
  import Icon from "./Icon.svelte";
  import type { MenuItem } from "./menus";
  import { moves } from "./motion";
  import Easel from "./Easel.svelte";
  import PaneBar from "./PaneBar.svelte";
  import { buttonsBeside, closeMs, closing, look, openMs, opening, pulled, settling, still, swipedAway, Tug, type Box, type Moment } from "./peek";
  import PeekButton from "./PeekButton.svelte";

  /** Arc's Peek (LittleWindowController+Peek): a card over the page, whose own page is the engine's, under a hole in the interface.
      While the card moves the interface draws it: `lands` says when the hole is there, `veil` when the page behind stands back. */
  let { peek, keys, easel, area, card, float, cover, lands, veil, moved, send, open }: {
    keys?: Record<string, string>; peek: PeekState; /** Drawn here: it has no page of the engine's. */ easel?: EaselState; area: Box; card: Box; float?: ShellState["floatBar"]; cover: (...moves: unknown[]) => Attachment<HTMLElement>; lands: (there: boolean) => void; /** Where a swipe has the card; none: its place. */ moved: (at?: Box) => void; veil: (on: boolean, moving: boolean) => void;
    send: (c: Command) => void; open: (items: MenuItem[], x: number, y: number) => void;
  } = $props();
  const id = untrack(() => peek.id);
  let moment = $state.raw<Moment>();
  let landed = $state(false), seen = $state(false), picture = $state(false);
  const bar = $derived(peek.bar && !peek.floats ? look.bar : 0);
  const at = $derived<Moment>(moment ?? { ...card, opacity: 1, buttons: 1 });
  const s = $derived(card.w ? at.w / card.w : 1);
  const first = $derived(buttonsBeside(card)[0]!);
  /** It leaves as it was, once the shell has closed it. */
  let kept = $state.raw<EaselState>();
  $effect.pre(() => { if (easel) kept = easel; });
  const box = (r?: number[]): Box => (r ? { x: r[0]!, y: r[1]!, w: r[2]!, h: r[3]! } : area);
  const pane = $derived<PaneState>({ id, title: peek.title, frame: { x: 0, y: 0, width: card.w, height: card.h }, focused: true, empty: false, bar: peek.bar, options: [] });
  const act = (title: string, on?: boolean) => send({ do: "peek", id, title, on });

  /** Two fingers over the page around the card [PeekSwipe]: the card follows them, and to the right they close it, which
      the shell says from their travel. Its page is the engine's, which moves it as well. */
  let fingers = false, pull: Tug | undefined, tug = 0;
  function tugged(to: number) {
    tug = to;
    moment = to ? pulled(card, to) : undefined;
    moved(moment);
    if (!peek.easel) send({ do: "peekTug", x: to, y: 1 - look.swipe.scale * to, at: [[card.x, card.y, card.w, card.h]] });
  }
  export function wheeled(what: { phase: "began" | "ended"; touch: boolean }) {
    if (what.phase === "began" ? !what.touch || phase !== "shown" : !fingers) return;
    fingers = what.phase === "began";
    act(fingers ? "swipeBegan" : "swipeEnded");
    if (fingers) { cancelAnimationFrame(turn); pull = new Tug(); return; }
    pull = undefined;
    if (!tug || phase !== "shown") return;
    const from = tug, began = performance.now();
    const back = () => { const t = performance.now() - began; tugged(moves() && t < look.swipe.settle ? settling(from, t) : 0); if (tug) turn = requestAnimationFrame(back); };
    turn = requestAnimationFrame(back);
  }
  function wheel(event: WheelEvent) {
    if (!fingers || (event.target as Element).closest?.("aside, .card, [data-pages]")) return;
    send({ do: "peek", id, title: "swipe", x: -event.deltaX, y: -event.deltaY });
    const to = landed ? pull?.move(-event.deltaX, -event.deltaY) : undefined;
    if (to !== undefined) tugged(to);
  }

  // Its page is where the card's is, drawn once the card has landed.
  $effect(() => { if (!peek.easel) send({ do: "peekPlace", id, at: [[card.x, card.y + bar, card.w, card.h - bar]], on: seen }); });

  let turn = 0;
  $effect(() => () => cancelAnimationFrame(turn));
  /** What was just told is on the screen. */
  const drawn = (then: () => void) => { turn = requestAnimationFrame(() => (turn = requestAnimationFrame(then))); };
  function run(ms: number, frame: (t: number) => Moment, done: () => void) {
    const from = performance.now();
    const step = () => {
      const t = performance.now() - from;
      moment = frame(Math.min(t, ms));
      if (t < ms) turn = requestAnimationFrame(step); else done();
    };
    step();
  }
  function land() {
    seen = true;
    // The engine's page is under the card before the card's own goes.
    drawn(() => { landed = true; moment = undefined; lands(true); act("landed"); });
  }
  const phase = $derived(peek.phase);
  $effect(() => {
    const to = phase;
    untrack(() => {
      if (to === "opening") {
        const from = box(peek.origin);
        cancelAnimationFrame(turn);
        if (!moves()) { veil(true, false); return run(look.still, (t) => still(card, t, false), land); }
        moment = opening(from, card, 0);
        const wait = performance.now() + look.lead, hold = () => { if (performance.now() < wait) turn = requestAnimationFrame(hold); else { veil(true, true); run(openMs, (t) => opening(from, card, t), land); } };
        hold();
      } else if (to === "shown" && !seen) {
        // Back with its tab.
        veil(true, false);
        [seen, landed] = [true, true];
        lands(true);
      } else if (to === "leaving") {
        cancelAnimationFrame(turn);
        const image = new Image(), whole = !peek.target, target = box(peek.target);
        if (!peek.easel) image.src = `./peek/${id}.jpg`;
        const held = tug && !whole && moves() ? pulled(card, tug) : undefined;
        const go = (there: boolean) => {
          [picture, landed] = [there, false];
          lands(false);
          drawn(() => {
            seen = false;
            tug = 0;
            moved();
            veil(false, moves());
            if (held) run(look.swipe.away, (t) => swipedAway(held, target, t), () => act("gone"));
            else if (moves()) run(closeMs(whole), (t) => closing(card, target, whole, t), () => act("gone")); else run(look.still, (t) => still(card, t, true), () => act("gone"));
          });
        };
        if (peek.easel) go(false); else image.decode().then(() => go(true), () => go(false));
      }
    });
  });
</script>

<svelte:window onwheel={wheel} />

{#if phase !== "finding" && (moment || seen || landed)}
  <div class="card" data-peek={phase} style:left="{at.x}px" style:top="{at.y}px" style:width="{at.w}px" style:height="{at.h}px" style:opacity={at.opacity}
    style:box-shadow="0 0 {2 * look.shadowRadius}px rgb(0 0 0 / {look.shadowOpacity})" role="dialog" aria-label={peek.title || t("Peek")}>
    <div class="cut"><div class="content" style:width="{card.w}px" style:height="{card.h}px" style:transform={s === 1 ? undefined : `scale(${s})`}>
      {#snippet strip()}<PaneBar {pane} size={15} {keys} width={card.w} several={false} icons={{}} {open} send={(c) => { if (c.do === "paneAct") act(c.title); }} />{/snippet}
      {#if peek.bar && !peek.floats}{@render strip()}{:else if peek.bar && landed}<Hang bar={float} height={look.bar} {cover} {send}>{@render strip()}</Hang>{/if}
      {#if peek.easel}<div class="page">{#if kept}<Easel easel={kept} over {send} {open} />{/if}</div>
      {:else if !landed}<div class="page" style:background={peek.bar?.fill ?? "#fff"}>{#if picture}<img src="./peek/{id}.jpg" alt="" />{/if}</div>{/if}
    </div></div>
  </div>
  <div class="buttons" style:left="{at.aside ? card.x + card.w + look.buttonGap + at.aside.x : at.x + at.w + look.buttonGap * s}px" style:top="{at.aside ? card.y + look.buttonTop + at.aside.y : at.y + look.buttonTop}px" style:transform={s === 1 || at.aside ? undefined : `scale(${s})`} style:opacity={at.buttons}
    style:gap="{look.buttonPitch - first.h}px" style:--peekFill={peek.fill} style:--peekInk={peek.ink} inert={phase === "leaving"}>
    <PeekButton label={t("Close")} tip={t("Close (Ctrl+W)")} pressed={peek.press?.control === "close" ? peek.press.n : 0} hold={peek.hold} act={() => act("close")}>
      <Icon name="close" size={16} line={1.9} />
      {#snippet held()}<Icon name={peek.hold?.call ? "hangUp" : "close"} size={16} line={1.9} />{/snippet}
    </PeekButton>
    <PeekButton label={t("Expand")} tip={t("Expand (Ctrl+O)")} pressed={peek.press?.control === "expand" ? peek.press.n : 0} act={(e) => act("expand", e.ctrlKey)}><Icon name="expand" size={16} line={1.8} /></PeekButton>
    {#if !peek.easel && !peek.library}<PeekButton label={t("Add To Split")} tip={t("Add To Split")} pressed={0} act={() => act("split")}><Icon name="addSplit" size={16} line={1.7} /></PeekButton>{/if}
  </div>
{/if}

<style>
  .card { position: absolute; z-index: 1; border-radius: 8px; --contentCornerRadius: 0px; }
  .content { display: flex; flex-direction: column; transform-origin: 0 0; }
  .cut { position: absolute; inset: 0; overflow: hidden; border-radius: 8px; }
  .page { position: relative; flex: 1; min-height: 0; overflow: hidden; }
  .page img { display: block; width: 100%; }
  .buttons { position: absolute; z-index: 1; display: flex; flex-direction: column; transform-origin: 0 0; }
</style>
