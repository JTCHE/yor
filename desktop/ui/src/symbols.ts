// The glyph an SF Symbol's name is drawn with, and the icon picker's search (SFSymbolCatalog.pickerResults).
import { t } from "./l10n";
import type { Glyph, More } from "../icons";
import base from "virtual:glyphs";

/** SpaceIcon.pickerSymbols. */
export const suggestions = Object.keys(base.symbols);

/** The rest, about a megabyte: once a space has one of them, or the picker opens. */
let rest: Promise<More> | undefined;
export const more = () => (rest ??= import("virtual:glyphs-more").then((m) => m.default));

/** FolderSymbol: Arc's own 24, in its order, by the name of the Ionicon each is, and FolderSymbolImages' titles. */
export const folders: [id: string, title: string, ion: string][] = [["star", t("Star"), "star"], ["bookmark", t("Bookmark"), "bookmark"], ["heart", t("Heart"), "heart"], ["bolt", t("Lightning"), "flash"], ["triangle", t("Triangle"), "triangle"],
  ["asterisk", t("Asterisk"), "medical"], ["bell", t("Bell"), "notifications"], ["lightbulb", t("Lightbulb"), "bulb"], ["chat", t("Chat"), "chatbubble-ellipses"], ["people", t("People"), "people"], ["tools", t("Tools"), "construct"], ["egg", t("Egg"), "egg"],
  ["circle", t("Circle"), "ellipse"], ["moon", t("Moon"), "moon"], ["planet", t("Planet"), "planet"], ["leaf", t("Leaf"), "leaf"], ["cloud", t("Cloud"), "cloud"], ["paw", t("Paw"), "paw"], ["cutlery", t("Cutlery"), "restaurant"], ["airplane", t("Airplane"), "airplane"],
  ["music", t("Music"), "musical-note"], ["video", t("Video"), "videocam"], ["code", t("Code"), "code"], ["skull", t("Skull"), "skull"]];
const arc = new Map(folders.map(([id, title, ion]) => [`folder:${id}`, { title, glyph: base.glyphs[`ion:${ion}`]! }]));
/** What the grid's cell says it is. */
export const titleOf = (name: string) => arc.get(name)?.title ?? name;

export const known = (name: string): Glyph | undefined => arc.get(name)?.glyph ?? base.glyphs[base.symbols[name] ?? ""];
export const found = (all: More, name: string): Glyph => known(name) ?? all.glyphs[all.symbols[name] ?? all.near[name] ?? base.symbols["triangle.circle.fill"]!] ?? base.glyphs[base.symbols["triangle.circle.fill"]!]!;

export type Scope = "suggested" | "all" | (string & {});
// shapes, planet, pizza and skull: a search finds them by their own names, not by the symbols they stand in for.
const stands = new Set(["triangle.circle.fill", "globe.americas.fill", "birthday.cake.fill", "theatermasks.fill"]);
/** FolderIconPick.pickerSuggestions. */
export const folderSuggestions = [...arc.keys(), ...suggestions.filter((s) => !stands.has(s))];

/** 0: a part of the name, 1: the start of one, 2: the start of a keyword, 3: inside the name. */
function match(term: string, name: string, words: string[]): number | undefined {
  const parts = name.split(".");
  if (parts.includes(term)) return 0;
  if (parts.some((p) => p.startsWith(term))) return 1;
  if (words.some((w) => w.startsWith(term))) return 2;
  return name.includes(term) ? 3 : undefined;
}

export function search(all: More, query: string, scope: Scope, first = suggestions): string[] {
  const terms = query.toLowerCase().split(/\s+/).filter(Boolean);
  if (scope === "suggested" && !terms.length) return first;
  const rows = all.rows.filter(([name, categories]) => (scope === "suggested" || scope === "all" || categories.includes(scope)) && !stands.has(name));
  if (!terms.length) return rows.map(([name]) => name);
  return rows.flatMap(([name, , words], at) => {
    const each = terms.map((t) => match(t, name, words));
    return each.some((m) => m === undefined) ? [] : [{ name, rank: (Math.max(...(each as number[])) * 2 + (terms.some((t) => name.split(".")[0]!.startsWith(t)) ? 0 : 1)) * 256 + Math.min(name.length, 255), at }];
  }).sort((a, b) => a.rank - b.rank || a.at - b.at).map((r) => r.name);
}
