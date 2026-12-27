// Apple's SF Symbols draw on its own systems alone, and a space keeps the name of one. Here each is drawn by a glyph of two open sets:
// Ionicons, which Arc's own 56 icons come from, and Phosphor. Read while building, so nothing generated is kept.
// `symbols.json`: the Icon tab's own list (SpaceIcon.pickerSymbols) and the glyph of each.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import type { Plugin } from "vite";

const here = (path: string) => fileURLToPath(new URL(path, import.meta.url));
const ionicons = here("./node_modules/ionicons/dist/svg"), phosphor = here("./node_modules/@phosphor-icons/core/assets");
const swift = (path: string) => readFileSync(here(`../../${path}`), "utf8").replaceAll("\r\n", "\n");  // as git writes them on Windows

/** [viewBox, its contents]. */
export type Glyph = [string, string];
/** `rows`: name, its categories, its search words, best to browse first. */
export type More = { symbols: Record<string, string>; near: Record<string, string>; glyphs: Record<string, Glyph>; categories: [id: string, title: string, icon: string][]; rows: [string, string[], string[]][] };
/** `keywords`: what else people call it; `tones`: it comes in the five skin tones too. */
export type Entry = [emoji: string, name: string, keywords: string, tones?: 1];
export type Emoji = { id: string; glyph: Glyph; entries: Entry[] };

// Phosphor has no tortoise.
const own: Record<string, Glyph> = { tortoise: ["0 0 256 256", `<path d="M28 168c0-58 38-96 84-96s80 34 84 78c10 0 16-4 16-14v-14a20 20 0 0 1 40 0v14c0 26-16 40-40 40h-8l10 26a10 10 0 0 1-9 14h-21a10 10 0 0 1-9-6l-12-30H88l-12 30a10 10 0 0 1-9 6H46a10 10 0 0 1-9-14l8-22a18 18 0 0 1-17-12Z"/>`] };

const svg = (file: string): Glyph => {
  const text = readFileSync(file, "utf8"), box = /viewBox="([^"]+)"/.exec(text)![1]!;
  const body = text.replace(/^[\s\S]*?<svg[^>]*>/, "").replace("</svg>", "").replaceAll(/ class="([^"]*)"/g, (_, names: string) =>
    (names.includes("fill-none") ? ` fill="none"` : "") + (names.includes("stroke-width") ? ` stroke="currentColor" stroke-width="40"` : ""));
  return [box, body.replaceAll(`stroke="#000"`, `stroke="currentColor"`)];
};
const has = new Set(readdirSync(`${phosphor}/fill`).map((f) => f.replace("-fill.svg", "")));
/** "ion:star", "own:tortoise", "house|fill", "house|bold", "house|regular". */
export function glyph(id: string): Glyph {
  if (id.startsWith("ion:")) return svg(`${ionicons}/${id.slice(4)}.svg`);
  if (id.startsWith("own:")) return own[id.slice(4)]!;
  const [name, weight] = id.split("|");
  return svg(`${phosphor}/${weight}/${name}${weight === "regular" ? "" : `-${weight}`}.svg`);
}
const weigh = (symbol: string, name: string) => name.includes(":") ? name : `${name}|${symbol.split(".").includes("fill") ? "fill" : "bold"}`;

export function picker() {
  const list = JSON.parse(readFileSync(here("./symbols.json"), "utf8")) as Record<string, string>;
  const symbols = Object.fromEntries(Object.entries(list).map(([s, name]) => [s, weigh(s, name)]));
  return { symbols, glyphs: Object.fromEntries(Object.values(symbols).map((id) => [id, glyph(id)])) };
}

// Names the two sets have another word for.
const words: Record<string, string> = { ellipsis: "dots-three", cursorarrow: "cursor", person: "user", bubble: "chat-circle", message: "chat-circle", doc: "file", document: "file", photo: "image", gearshape: "gear", bolt: "lightning", speaker: "speaker-high",
  mic: "microphone", pawprint: "paw-print", checkmark: "check", xmark: "x", flame: "fire", cart: "shopping-cart", creditcard: "credit-card", video: "video-camera", figure: "person-simple", safari: "compass", character: "text-aa",
  iphone: "device-mobile", ipad: "device-tablet", applewatch: "watch", macbook: "laptop", music: "music-note", lightbulb: "lightbulb", location: "navigation-arrow", tray: "tray", wrench: "wrench", exclamationmark: "warning",
  questionmark: "question", externaldrive: "hard-drive", button: "square", app: "app-window", light: "lightbulb", die: "dice-five", fuelpump: "gas-pump", steeringwheel: "steering-wheel", suv: "car", convertible: "car", text: "text-align-left",
  arrow: "arrow-right", arrowshape: "arrow-fat-right", arrowtriangle: "caret-right", chevron: "caret-right", dollarsign: "currency-dollar", eurosign: "currency-eur", bitcoinsign: "currency-btc", moonphase: "moon", earbuds: "headphones",
  hifispeaker: "speaker-hifi", poweroutlet: "plug", shoe: "sneaker", slider: "sliders-horizontal", capsule: "pill", wave: "waves", mug: "coffee", rosette: "medal", internaldrive: "hard-drive", display: "monitor", server: "hard-drives", "square-grid-2x2": "squares-four", archivebox: "archive" };

/** What else can be drawn, by its name alone; for what only comes close, `near`: a space of the Mac's may have any of them. */
export function more(): More {
  const taken = picker().symbols, data = swift("Packages/CraCore/Sources/CraCore/SFSymbolCatalog+Data.swift");
  const release = Object.fromEntries([...data.matchAll(/"([\d.]+)": \("([\d.]+)", "[\d.]+"\)/g)].map((m) => [m[1]!, m[2]!.split(".").map(Number)]));
  // macOS 14 is the oldest Cra has, and has to draw what is picked here.
  const draws = (r?: string) => !!r && !!release[r] && (release[r]![0]! < 14 || (release[r]![0] === 14 && !release[r]![1]));
  const out: More = { symbols: {}, near: {}, glyphs: {}, rows: [],
    categories: [...data.split("categoryData")[1]!.split("\n    ]")[0]!.matchAll(/\("(\w+)", "([^"]+)", "([^"]+)"\)/g)].map((m) => [m[1]!, m[2]!, m[3]!]) };
  for (const line of data.split(`rowData = #"""\n`)[1]!.split(`"""#`)[0]!.trim().split("\n")) {
    const [latest, since, categories, keywords, before] = line.split("|") as [string, string, string, string, string];
    const [old, oldSince] = (before ?? "").split(":");
    for (const [name, r] of [[latest, since], [old, oldSince]]) {
      if (!name) continue;
      const parts = name.split(".").filter((p) => p !== "fill"), whole = parts.join("-");
      if (!taken[name]) {
        if (has.has(whole)) out.symbols[name] = weigh(name, whole);
        else {
          const at = parts.map((_, i) => parts.slice(0, parts.length - i).join("-")).find((p) => has.has(p) || words[p]);
          out.near[name] = weigh(name, at ? words[at] ?? at : "shapes");
        }
      }
      if ((taken[name] ?? out.symbols[name]) && (draws(since) ? name === latest : draws(r)))
        out.rows.push([name, categories.split(",").filter(Boolean), keywords.toLowerCase().split(/[, ]/).filter(Boolean)]);
    }
  }
  for (const id of new Set([...Object.values(out.symbols), ...Object.values(out.near)])) out.glyphs[id] = glyph(id);
  return out;
}

/** EmojiCatalog, with its bar's glyphs. */
export function emoji(): Emoji[] {
  const bar: Record<string, string> = { smileys: "smiley", nature: "sun", food: "coffee", activities: "medal", travel: "truck", objects: "gift", symbols: "heart", flags: "flag" };
  return [...swift("Packages/CraCore/Sources/CraCore/EmojiCatalog+Data.swift").matchAll(/\("(\w+)", """\n([\s\S]*?)\n"""\)/g)].map((m) => ({
    id: m[1]!, glyph: glyph(`${bar[m[1]!]}|regular`), entries: m[2]!.split("\n").map((l): Entry => { const at = l.indexOf(" "), [name, keywords, toned] = l.slice(at + 1).split("|"); return toned === undefined ? [l.slice(0, at), name!, keywords ?? ""] : [l.slice(0, at), name!, keywords ?? "", 1]; }) }));
}

/** What Settings' pictures and tiles show (settingsArt.ts), by the Mac's names. */
export function art(): Record<string, Glyph> {
  const drawn: Record<string, string> = { sparkle: "sparkle|fill", "arrow.up": "arrow-up|bold", "arrow.left": "arrow-left|bold", "arrow.right": "arrow-right|bold", "arrow.turn.down.left": "arrow-elbow-down-left|bold", "arrow.up.left.and.arrow.down.right": "arrows-out-simple|bold", "chevron.left": "caret-left|bold",
    folder: "folder|bold", plus: "plus|bold", xmark: "x|bold", "music.note": "music-note|fill", "house.fill": "house|fill", "briefcase.fill": "briefcase|fill", "star.fill": "star|fill", "book.fill": "book|fill", "leaf.fill": "leaf|fill", "moon.fill": "moon|fill", "sun.max.fill": "sun|fill",
    heart: "heart|bold", gift: "gift|bold", "star.bold": "star|bold", pin: "push-pin|regular", star: "star|regular", "rectangle.split.2x1": "square-split-horizontal|regular", "bubble.left": "chat-circle|regular", "pin.fill": "push-pin|fill", magnifyingglass: "magnifying-glass|bold", globe: "globe|bold", cursorarrow: "cursor|fill", "character.cursor.ibeam": "cursor-text|bold",
    "computermouse.fill": "mouse|fill", "doc.plaintext": "article|bold", "puzzlepiece.extension.fill": "puzzle-piece|fill", "envelope.fill": "envelope-simple|fill", "clock.fill": "clock|fill", "archivebox.fill": "archive|fill", curlybraces: "brackets-curly|bold", "clock.arrow.circlepath": "clock-counter-clockwise|bold",
    "checkmark.circle.fill": "check-circle|fill", timer: "timer|bold", "eye.fill": "eye|fill", "lock.fill": "lock|fill",
    // The Boost code's suggestions.
    wrench: "wrench|bold", "chevron.left.forwardslash.chevron.right": "code|bold",
    // SettingsTileRow's.
    "speaker.wave.2.fill": "speaker-high|fill", sparkles: "sparkle|fill", "hand.draw.fill": "hand-swipe-right|fill", "paintpalette.fill": "palette|fill", "paintbrush.fill": "paint-brush|fill", "play.square": "monitor-play|bold", "square.stack": "stack|bold" };
  return Object.fromEntries(Object.entries(drawn).map(([name, id]) => [name, glyph(id)]));
}

export function icons(): Plugin {
  const made: Record<string, () => unknown> = { "virtual:art": art, "virtual:glyphs": picker, "virtual:glyphs-more": more, "virtual:emoji": emoji };
  if (!existsSync(ionicons)) throw new Error("npm ci first");
  return { name: "cra-icons", resolveId: (id) => made[id] ? `\0${id}` : undefined, load: (id) => made[id.slice(1)] ? `export default ${JSON.stringify(made[id.slice(1)]!())}` : undefined };
}
