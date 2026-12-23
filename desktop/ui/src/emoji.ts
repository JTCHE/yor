// The picker's emoji: their search and their skin tones (CraCore's EmojiCatalog).
import catalog, { type Entry } from "virtual:emoji";

export { catalog };
export const all: Entry[] = catalog.flatMap((c) => c.entries);
/** Without case and accents. */
const folded = (text: string) => text.normalize("NFD").replace(/\p{Mn}/gu, "").toLowerCase();
let folds: [entry: Entry, name: string, keywords: string[]][] | undefined;

/** Those matching every word: by letters in the name, or by the start of a keyword. Those the name alone finds come first. */
export function search(query: string): Entry[] {
  const words = folded(query).split(/\s+/).filter(Boolean);
  if (!words.length) return [];
  folds ??= all.map((e) => [e, folded(e[1]), folded(e[2]).split(" ").filter(Boolean)]);
  const named: Entry[] = [], called: Entry[] = [];
  for (const [entry, name, keywords] of folds) {
    const unnamed = words.filter((w) => !name.includes(w));
    if (!unnamed.length) named.push(entry);
    else if (unnamed.every((w) => keywords.some((k) => k.startsWith(w)))) called.push(entry);
  }
  return [...named, ...called];
}

/** Light to dark. */
const TONES = ["\u{1F3FB}", "\u{1F3FC}", "\u{1F3FD}", "\u{1F3FE}", "\u{1F3FF}"];
/** Everyone in it in one tone, which goes right after each person or hand, in place of U+FE0F. The handshake between two people has none. */
function toned(emoji: string, tone: string): string {
  const scalars = [...emoji], out: string[] = [];
  for (const s of scalars) {
    if (s === "\uFE0F" && out.at(-1) === tone) continue;
    out.push(s);
    if (/\p{Emoji_Modifier_Base}/u.test(s) && (s !== "🤝" || scalars.length === 1)) out.push(tone);
  }
  return out.join("");
}
/** What a click on it offers: itself, then light to dark. None: it has one look, and the click picks it. */
export const tones = ([emoji, , , has]: Entry): string[] => (has ? [emoji, ...TONES.map((t) => toned(emoji, t))] : []);
const bare = (emoji: string) => [...emoji].filter((s) => s !== "\uFE0F" && !TONES.includes(s)).join("");
/** It is what the space wears, in whatever tone. */
export const isShown = ([emoji, , , has]: Entry, icon: string) => emoji === icon || (!!has && bare(emoji) === bare(icon));
