import type { PlayerCard } from "./host";

// NowPlayingTray.swift's NowPlayingMetrics.
export const inset = 8, collapsed = 33, expanded = 65.5, drawer = 33, gap = 5, peek = 7, peekInset = 5, peekFade = 0.2, resting = 3;

/** The room the resting stack takes from the tabs (NowPlayingTrayLayout.restHeight). */
export const restHeight = (cards: number) => (cards ? collapsed + (Math.min(cards, resting) - 1) * peek + 8 : 0);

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
