// The Boost's code as it is typed (BoostCodeEditor.swift): what a key does to it, and its colours. What they are and what
// can follow is CraCore's (BoostCode), told with the text.

/** The state's order (DesktopBoostEditor.kinds). */
export const kinds = ["comment", "string", "hex", "number", "property", "selector", "keyword"] as const;

/** What takes the place of `from`–`to`, and where the caret goes. */
export interface Edit { from: number; to: number; text: string; caret: number }

const space = (c?: string) => c === undefined || /\s/.test(c);
/** A bracket brings its other half where nothing follows it; the half that is there is typed over. */
export function typed(source: string, at: number, text: string): Edit | undefined {
  const next = source[at], close = { "{": "}", "(": ")", "[": "]" }[text];
  if (close && space(next)) return { from: at, to: at, text: text + close, caret: at + 1 };
  if (text.length === 1 && "}]);".includes(text) && next === text) return { from: at, to: at, text: "", caret: at + 1 };
}
/** A new line starts as far in as the last, two further in a block, whose end goes under it. */
export function broken(source: string, at: number): Edit {
  const line = source.slice(source.lastIndexOf("\n", at - 1) + 1, at), indent = /^\s*/.exec(line)![0], opening = line.endsWith("{");
  const lead = `\n${indent}${opening ? "  " : ""}`;
  return { from: at, to: at, text: lead + (opening && source[at] === "}" ? `\n${indent}` : ""), caret: at + lead.length };
}
/** A suggestion taken: a property brings its colon and its end, and is offered its values. */
export function taken(source: string, at: number, prefix: string, value: string, css: boolean): Edit & { more: boolean } {
  const from = at - prefix.length, declaration = source.slice(0, at).split(/[;{]/).at(-1)!, more = css && !declaration.includes(":") && !source.slice(at).startsWith(":");
  return { from, to: at, text: value + (more ? ": ;" : ""), caret: from + value.length + (more ? 2 : 0), more };
}

/** A colour's hue (0–360), and the rest from 0 to 1 [BoostCode.CSSColor]. */
export interface Colour { h: number; s: number; v: number; a: number }
export function colourOf(literal: string): Colour {
  const digits = literal.slice(1), full = digits.length <= 4 ? [...digits].map((d) => d + d).join("") : digits;
  const [r, g, b, a = 1] = full.match(/../g)!.map((x) => parseInt(x, 16) / 255) as [number, number, number, number?];
  const v = Math.max(r, g, b), d = v - Math.min(r, g, b);
  const h = !d ? 0 : v === r ? ((g - b) / d + 6) % 6 : v === g ? (b - r) / d + 2 : (r - g) / d + 4;
  return { h: h * 60, s: v ? d / v : 0, v, a };
}
const byte = (x: number) => Math.round(Math.min(1, Math.max(0, x)) * 255).toString(16).padStart(2, "0");
export function rgbOf({ h, s, v }: Colour): string {
  const f = (n: number) => { const k = (n + h / 60) % 6; return v - v * s * Math.max(0, Math.min(k, 4 - k, 1)); };
  return `#${[5, 3, 1].map((n) => byte(f(n))).join("")}`;
}
export const literalOf = (c: Colour) => rgbOf(c) + (byte(c.a) === "ff" ? "" : byte(c.a));
/** Black ink on it, or white [HexColor.luminance]. */
export const pale = (c: Colour) => { const [r, g, b] = rgbOf(c).slice(1).match(/../g)!.map((x) => parseInt(x, 16) / 255) as [number, number, number]; return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.55; };
