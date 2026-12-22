<!-- Arc's loading bar at the top middle of the window, in the margin over the page (LoadingIndicatorView.swift, with LoadingIndicator's numbers): a pill that
     pulses, widening after three seconds into a track that a segment sweeps, then a flash that shrinks away. It moves whatever Reduce Motion says, as Arc's. -->
<script lang="ts">
  import { t } from "./l10n";
  import look from "./loading.json";

  let { since, tab, dark, left, right, still: held = false }: { since?: number; tab?: string; dark: boolean; /** Another window is in front and power is saved [holdStill]. */ still?: boolean; /** The card's sides. */ left: number; right: number } = $props();
  type Phase = "hidden" | "waiting" | "loading";
  let track = $state<HTMLElement>(), segment = $state<HTMLElement>();
  let phase = $state<Phase>("hidden");
  let shown: string | undefined;
  let widened: ReturnType<typeof setTimeout> | undefined;
  const ms = (s: number) => s * 1000;

  $effect(() => {
    const start = since, id = tab;
    let due: ReturnType<typeof setTimeout> | undefined;
    const update = () => {
      const left = start === undefined ? 0 : start + ms(look.trackDelay) - Date.now();
      const next: Phase = start === undefined ? "hidden" : left > 0 ? "waiting" : "loading";
      if (left > 0) due = setTimeout(update, left);
      turn(next, id === shown);
      shown = id;
    };
    update();
    return () => clearTimeout(due);
  });
  $effect(() => () => clearTimeout(widened));
  let holding = false;
  $effect(() => {
    if (held === holding) return;
    holding = held;
    if (was === "hidden" || !track?.animate) return;
    clearTimeout(widened);
    still();
    if (held) hold(); else if (was === "waiting") pulse(); else sweep(0, false);
  });

  let was: Phase = "hidden";
  /** `same`: the tab the bar was for; another one's is there at once. */
  function turn(next: Phase, same: boolean) {
    if (next === was) return;
    const old = was;
    was = phase = next;
    clearTimeout(widened);
    if (!track?.animate) return;
    const opacity = getComputedStyle(track).opacity;
    still();
    if (next !== "hidden" && holding) return hold();
    if (next === "waiting") return pulse();
    if (next === "hidden") return same ? finish(old, opacity) : undefined;
    if (old !== "waiting" || !same) return sweep(0, same);
    lit(look.track, true);
    track.style.opacity = "1";
    track.animate([{ width: `${look.pill}px` }, { width: `${look.track}px` }], { duration: ms(look.expand), easing: "ease-out" });
    track.animate([{ opacity }, { opacity: 1 }], 150);
    widened = setTimeout(() => { still(); sweep(look.sweeps[1]![0]!, false); }, ms(look.expand));
  }
  function pulse() {
    lit(look.pill, true);
    track!.animate(look.pulses.map(([offset, o]) => ({ offset, opacity: o, easing: "ease-in-out" })), { duration: ms(look.pulse), iterations: Infinity });
  }
  /** The pill, or the track lit end to end. */
  function hold() {
    lit(was === "waiting" ? look.pill : look.track, true);
    track!.style.opacity = "1";
  }
  function still() {
    for (const node of [track!, segment!]) for (const a of node.getAnimations()) a.cancel();
    segment!.style.display = "none";
    track!.style.opacity = "0";
  }
  function lit(width: number, bright: boolean) {
    track!.style.width = `${width}px`;
    track!.style.setProperty("--lit", `${(bright ? look.bright : look.dim) * 100}%`);
  }
  function sweep(from: number, fades: boolean) {
    lit(look.track, false);
    track!.style.opacity = "1";
    segment!.style.display = "block";
    segment!.animate(look.sweeps.map(([offset, a, b]) => ({ offset, left: `${a! * 100}%`, width: `${(b! - a!) * 100}%` })), { duration: ms(look.sweep), iterations: Infinity, iterationStart: from });
    if (fades) track!.animate([{ opacity: 0 }, { opacity: 1 }], 150);
  }
  /** Loaded: the track lights up and shrinks as it fades; a pill just fades. */
  function finish(old: Phase, opacity: string) {
    lit(old === "loading" ? look.track : look.pill, true);
    track!.animate([{ opacity: old === "waiting" ? opacity : 1 }, { opacity: 0 }], { duration: old === "waiting" ? 200 : ms(look.finish), easing: "ease-in" });
    if (old === "loading") track!.animate([{ width: `${look.track}px` }, { width: `${look.finishWidth}px` }], { duration: ms(look.finish), easing: "ease-in" });
  }
</script>

<div class="loading" role="progressbar" aria-label={t("Loading")} aria-hidden={phase === "hidden"} data-phase={phase} style:height="{look.height}px" style:top="{(look.band - look.height) / 2}px" style:left="{left}px" style:right="{right}px" style:--ink={dark ? "#fff" : "#000"}>
  <div class="track" bind:this={track}><i bind:this={segment} style:--lit="{look.bright * 100}%"></i></div>
</div>

<style>
  .loading { position: absolute; display: grid; justify-content: center; pointer-events: none; }
  .track { position: relative; height: 100%; border-radius: 2px; overflow: hidden; opacity: 0; }
  .track, i { background: color-mix(in srgb, var(--ink) var(--lit, 76%), transparent); }
  i { position: absolute; top: 0; bottom: 0; display: none; }
</style>
