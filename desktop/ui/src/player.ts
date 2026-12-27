import type { PlayerCard, PlayerClock } from "./host";

// NowPlayingTray.swift's NowPlayingMetrics.
export const inset = 8, collapsed = 33, expanded = 65.5, drawer = 33, gap = 5, peek = 7, peekInset = 5, peekFade = 0.2, resting = 3;

/** The room the resting stack takes from the tabs (NowPlayingTrayLayout.restHeight). */
export const restHeight = (cards: number, slim = false) => (cards ? (slim ? island.collapsed : collapsed) + (Math.min(cards, resting) - 1) * (slim ? island.peek : peek) + 8 : 0);

export interface Place { x: number; y: number; height: number; alpha: number }

/** Where each card is from the bottom of the list (NowPlayingTrayView.place): the newest at the bottom, in front at rest.
 *  `volume`: the one whose slider is out; `room`: the list's height. */
export function places(cards: PlayerCard[], open: boolean, volume: string | undefined, room: number): Place[] {
  let y = 0;
  return cards.toReversed().map((card, k) => {
    const level = Math.min(k, resting - 1);
    if (!open) return { x: inset + level * peekInset, y: level * peek, height: collapsed, alpha: k < resting ? 1 - k * peekFade : 0 };
    const height = expanded + (volume === card.id && !card.call ? drawer : 0), at = y;
    y += height + gap;
    return { x: inset, y: at, height, alpha: at + height <= room ? 1 : 0 };
  }).reverse();
}

/** NowPlayingCardView's speaker. */
export const speaker = (volume: number) => (volume <= 0 ? "speaker.fill" : volume < 0.5 ? "speaker.wave.1.fill" : "speaker.wave.3.fill");

/** The player with artwork's stack [NowPlayingIslandMetrics.tray]. */
export const island = { collapsed: 30, gap: 6, peek: 6 };

export interface OpenLayout { stacked: boolean; height: number; cover: number; text: number; under: boolean; scrubber: number; button: number; pitch: number; back: boolean; volume: boolean; centre: number }
/** How its open card fits its width [NowPlayingIsland.openLayout]; `row`: it has a progress row. */
export function openLayout(w: number, row = true): OpenLayout {
  const wide = w >= 220, stacked = w < 160;
  // The tab's icon and the volume button come and go together, so the three buttons are in the card's middle (#2878).
  const sides = !stacked, tight = Math.max(28, Math.min(34, (w - 2 * (10 + 28) - 28) / 2));
  const options: [number, number][] = stacked ? [[32, 40], [28, 34]] : [[36, 48], [32, 40]];
  const [button, pitch] = options.find(([b, p]) => 20 + (sides ? 68 : 0) + 2 * p + b <= w) ?? (stacked ? [28, 34] : [28, tight]);
  const cover = wide ? 48 : 40;
  return {
    stacked, height: (wide ? 144 : stacked ? 178 : 138) - (row ? 0 : 34), cover, text: stacked ? 12 : 12 + cover + (wide ? 12 : 10), under: !wide && !stacked, scrubber: wide ? 66 : 60,
    button, pitch, back: sides, volume: sides, centre: w / 2,
  };
}
/** A call's two buttons, open and at rest [callCentres, restCallCentres]. */
export const callCentres = (fit: OpenLayout) => [fit.centre - fit.pitch / 2, fit.centre + fit.pitch / 2];
export const restCall = (w: number) => [w - 41, w - 17];

/** "0:07", "1:02:03" [timeLabel]. */
export function timeLabel(seconds: number): string {
  const s = Math.floor(Math.max(0, Number.isFinite(seconds) ? seconds : 0)), two = (n: number) => String(n).padStart(2, "0");
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60);
  return h ? `${h}:${two(m)}:${two(s % 60)}` : `${m}:${two(s % 60)}`;
}
/** Where a clock is at `now` seconds since 1970, and what the row says [NowPlayingClock, NowPlayingIsland.progress]. */
export function progress(clock: PlayerClock | undefined, now: number): { live?: boolean; elapsed: string; remaining: string; fraction: number } | undefined {
  if (!clock) return undefined;
  if (clock.duration === undefined) return { live: true, elapsed: "", remaining: "", fraction: 0 };
  const at = Math.min(clock.duration, Math.max(0, clock.position + (clock.playing ? Math.max(0, now - clock.at) * Math.max(0, clock.rate) : 0)));
  return { elapsed: timeLabel(at), remaining: `-${timeLabel(clock.duration - at)}`, fraction: clock.duration ? Math.min(1, at / clock.duration) : 0 };
}

/** Where each of its cards is, `width` wide. */
export function islandPlaces(cards: PlayerCard[], open: boolean, volume: string | undefined, room: number, width: number): Place[] {
  let y = 0;
  return cards.toReversed().map((card, k) => {
    const level = Math.min(k, resting - 1);
    if (!open) return { x: inset + level * peekInset, y: level * island.peek, height: island.collapsed, alpha: k < resting ? 1 - k * peekFade : 0 };
    const height = openLayout(width, !!card.call || !!card.island?.clock).height + (volume === card.id && !card.call ? drawer : 0), at = y;
    y += height + island.gap;
    return { x: inset, y: at, height, alpha: at + height <= room ? 1 : 0 };
  }).reverse();
}
