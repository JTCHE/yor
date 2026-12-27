import { parse } from "svelte/compiler";
import { readdirSync, readFileSync } from "node:fs";
import { afterEach, describe, expect, it, vi } from "vitest";
import { demoHost } from "../src/demo";
import type { Command, Host, ShellState } from "../src/host";
import { halves, install, lookup, named, plural, t } from "../src/l10n";
import { translated } from "../src/translated";

afterEach(() => install(undefined));

describe("the interface's text", () => {
  it("is English without a translation, its values in place", () => {
    expect(t("Close")).toBe("Close");
    expect(t("%@ of %@ selected", 2, 5)).toBe("2 of 5 selected");
    expect(t("Its address, with %%s where")).toBe("Its address, with %s where");
    expect(halves("Click the %@ to change this")).toEqual(["Click the ", " to change this"]);
    expect([0, 1, 2].map((n) => plural("%lld tabs", "%lld tab", n))).toEqual(["0 tabs", "1 tab", "2 tabs"]);
  });
  it("is the translation's, values in its own order", () => {
    install("fr", { Close: "Fermer", "%@ of %@": "%2$@, dont %1$@", "Change %@ Profile": "Changer le profil %@", "%lld tabs|one": "%lld onglet", "%lld tabs|other": "%lld onglets", "100%%": "100 %%" });
    expect([t("Close"), t("%@ of %@", 2, 5), t("Open")]).toEqual(["Fermer", "5, dont 2", "Open"]);
    expect(halves("Change %@ Profile")).toEqual(["Changer le profil ", ""]);
    expect([0, 1, 2].map((n) => plural("%lld tabs", "%lld tab", n))).toEqual(["0 onglet", "1 onglet", "2 onglets"]);
    expect([lookup("Close"), lookup("100%"), lookup("toString"), lookup("Mine")]).toEqual(["Fermer", "100 %", "toString", "Mine"]);
  });
  it("has two texts for an English word with two meanings", () => {
    expect(lookup("Archive action", "Archive")).toBe("Archive");
    install("fr", { Archive: "Archives", "Archive action": "Archiver" });
    expect([t("Archive"), lookup("Archive action", "Archive")]).toEqual(["Archives", "Archiver"]);
  });
  it("is in the middle of a wide button: the interface's buttons start on the left", () => {
    const rules = (file: string, selector: string) => [...readFileSync(`src/${file}`, "utf8").matchAll(/^ {2}([^{}\n]+) \{([^}]*)\}/gm)].filter((r) => r[1] === selector).map((r) => r[2]).join();
    expect(rules("Update.svelte", ".main")).toContain("text-align: center");
    expect(rules("NotifyMe.svelte", "button")).toContain("text-align: center");
  });
  it("shows what goes through here in the pseudo-language", () => {
    install("pseudo");
    expect([t("Hide %@", "x"), plural("%lld tabs", "%lld tab", 1)]).toEqual(["[Hide x]", "[1 tab]"]);
  });
});

describe("the start", () => {
  const shell = (language?: string, answers = true) => {
    const sent: Command[] = [];
    let told: (s: ShellState) => void = () => {}, state!: ShellState;
    demoHost().listen((s) => { state ??= { ...s, ...(language ? { language } : {}) }; });
    const host: Host = { listen: (l) => { told = l; l(state); }, send: (c) => { sent.push(c); if (c.do === "texts" && answers) told({ ...state, texts: { Close: "Fermer" } }); } };
    return { host, sent, tell: (s: Partial<ShellState>) => told({ ...state, ...s }) };
  };
  it("asks for nothing in English, and tells the listener what came before it", async () => {
    const s = shell(), host = await translated(s.host), heard: ShellState[] = [];
    expect(s.sent).toEqual([]);
    host.listen((state) => heard.push(state));
    s.tell({ loading: true });
    expect(heard.length).toBe(2);
    expect(heard[1]!.loading).toBe(true);
  });
  it("passes on what the engine tells of a touch pad's fingers, of a drag and of the window", async () => {
    for (const language of [undefined, "fr"]) {
      const s = shell(language), told: unknown[] = [], tell: Record<string, (what: never) => void> = {};
      const from = (name: string) => (listener: (what: never) => void) => { tell[name] = listener; };
      const host = await translated({ ...s.host, wheel: from("wheel"), drag: from("drag"), window: from("window") });
      host.wheel?.((what) => told.push(what));
      host.drag?.((what) => told.push(what));
      host.window!((what) => told.push(what));
      for (const name of ["wheel", "drag", "window"]) tell[name]?.(name as never);
      expect(told).toEqual(["wheel", "drag", "window"]);
    }
  });
  it("has the translations first in another language, and keeps them out of the state", async () => {
    const s = shell("fr"), host = await translated(s.host);
    expect(s.sent).toEqual([{ do: "texts" }]);
    expect([t("Close"), document.documentElement.lang]).toEqual(["Fermer", "fr"]);
    let heard: ShellState | undefined;
    host.listen((state) => { heard = state; });
    expect(heard && "texts" in heard).toBe(false);
  });
  it("asks again when another state took the place of theirs", async () => {
    vi.useFakeTimers();
    const s = shell("fr", false), opened = translated(s.host);
    s.tell({});
    s.tell({});
    vi.advanceTimersByTime(100);
    expect(s.sent.length).toBe(2);
    s.tell({ texts: { Close: "Fermer" } });
    vi.advanceTimersByTime(3000);
    vi.useRealTimers();
    await opened;
    expect(t("Close")).toBe("Fermer");
    expect(s.sent.length).toBe(2);
  });
  it("opens in English when they never come", async () => {
    vi.useFakeTimers();
    const s = shell("fr", false), opened = translated(s.host);
    vi.advanceTimersByTime(3000);
    vi.useRealTimers();
    await opened;
    expect([t("Close"), document.documentElement.lang]).toEqual(["Close", "en"]);
  });
});

describe("the app's name", () => {
  it("is Yor where the Mac's text says Cra, but for what is Cra's", () => {
    // The shell's translations come with the name in them (L10nCatalog.texts); English is this file's own.
    install("fr", { "Quit Cra": "Quitter Yor", "%@ in Cra": "%@ dans Yor" });
    expect([t("Quit Cra"), t("Welcome to Cra"), t("%@ in Cra", "Cra for beginners")]).toEqual(["Quitter Yor", "Welcome to Yor", "Cra for beginners dans Yor"]);
    for (const kept of ["Based on Cra by Victor Kildahl", "Sync with Cra for Mac", "a “Cra” folder", "Crane"]) expect(named(kept)).toBe(kept);
    expect(named("The same list is at chrome://settings/handlers.")).toBe("The same list is at yor://settings/handlers.");
  });
});

/** Text that is the same in every language, or that nobody reads. */
const same = new Set(["Yor", "Alt+ArrowLeft Alt+ArrowRight", "My Yor Card.png", "YOR", "CSS", "JS", "Aa", "Tab", "Ctrl", "yorbrowser.com", "Control", "Shift", "Alt", "Meta", "Enter", "Escape", "Windows", "Auto", "White", "Black", "button square", "button wide", "note in", "./App.svelte", "./CodeField.svelte"]);
const reads = (text: string) => { const s = text.replaceAll("%@", " ").trim(); return /[A-Z][a-z]|[a-z]{2,}\s+[a-z]{2,}|^[A-Z]{2,}/.test(s) && !/^(?:[a-z0-9]+(?:[-_.:/][A-Za-z0-9]*)*|[A-Za-z0-9]*[a-z][A-Z][A-Za-z0-9]*|[a-z][\w+.-]*:\S*)$/.test(s); };
type Node = { type: string; start: number; end: number; [key: string]: unknown };

/** What a file draws without `t`. */
function plain(file: string): string[] {
  const raw = readFileSync(`src/${file}`, "utf8"), source = file.endsWith(".ts") ? `<script lang="ts">\n${raw}\n</script>` : raw, out: string[] = [];
  const at = (n: Node) => source.slice(n.start, n.end);
  const walk = (n: unknown, compared = false): void => {
    if (Array.isArray(n)) { n.forEach((x) => walk(x, compared)); return; }
    if (!n || typeof n !== "object") return;
    const node = n as Node;
    if (["ImportDeclaration", "StyleSheet", "Comment", "StyleDirective"].includes(node.type) || (node.type?.startsWith("TS") && !["TSAsExpression", "TSNonNullExpression", "TSSatisfiesExpression"].includes(node.type))) return;
    if (node.type === "CallExpression") {
      const name = at(node.callee as Node);
      if (/^(t|halves|plural|lookup)$/.test(name)) { walk((node.arguments as Node[]).slice(1).filter((a) => a.type !== "Literal")); return; }
      if (/(querySelector|closest|matches|getContext|includes|animate|normalize|Error)(All)?$/.test(name)) return;
    }
    if (node.type === "Attribute" && !["title", "aria-label", "placeholder", "alt", "label", "tip"].includes(node.name as string) && (node.name === "class" || Array.isArray(node.value))) return;
    const text = node.type === "Text" ? node.data as string : node.type === "Literal" && typeof node.value === "string" ? node.value
      : node.type === "TemplateLiteral" ? (node.quasis as { value: { cooked: string } }[]).map((q) => q.value.cooked).join("%@") : undefined;
    if (text !== undefined && !compared && reads(text) && !same.has(text.trim()) && !/px|var\(--|rgb|svg|url\(|ms linear|^M\s?\d|^<[a-z]|^mask:/.test(text)) out.push(`${file}: ${text.trim()}`);
    const compares = node.type === "BinaryExpression" && /[=!]==?/.test(node.operator as string);
    for (const [key, value] of Object.entries(node)) {
      if (["type", "start", "end", "loc", "parent", "metadata", "leadingComments", "trailingComments"].includes(key) || (node.type === "Property" && key === "key")) continue;
      walk(value, compares);
    }
  };
  const ast = parse(source, { modern: true });
  walk(ast.instance); walk(ast.module); walk(ast.fragment);
  return out;
}

it("draws nothing that skips the translations", () => {
  // demo.ts is the stand-in shell, homeLight.ts shaders.
  const files = readdirSync("src").filter((f) => /\.(svelte|ts)$/.test(f) && !/^(demo|homeLight|virtual\.d|l10n)\.ts$/.test(f));
  expect(files.flatMap(plain)).toEqual([]);
});
