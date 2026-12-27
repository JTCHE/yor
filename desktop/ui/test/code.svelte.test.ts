// The Boost's code, next to the Mac's (BoostCodeEditor.swift).
import { EditorView } from "@codemirror/view";
import { flushSync, mount, unmount } from "svelte";
import { afterEach, describe, expect, it } from "vitest";
import { broken, colourOf, literalOf, rgbOf, taken, typed } from "../src/code";
import CodeField from "../src/CodeField.svelte";
import type { BoostEditorState } from "../src/host";
import { css, mac } from "./mac";

const put = (s: string, e?: { from: number; to: number; text: string; caret: number }) => { if (!e) return undefined; const now = s.slice(0, e.from) + e.text + s.slice(e.to); return `${now.slice(0, e.caret)}|${now.slice(e.caret)}`; };
/** The text with its caret at the bar. */
const at = (s: string) => [s.replace("|", ""), s.indexOf("|")] as const;

describe("what a key does to the code", () => {
  it("closes a bracket and types over the one there is", () => {
    expect(put("p ", typed("p ", 2, "{"))).toBe("p {|}");
    expect(typed("pa", 1, "{")).toBeUndefined();
    expect(put("p {}", typed("p {}", 3, "}"))).toBe("p {}|");
    expect(typed("p {}", 3, ";")).toBeUndefined();
  });
  it("starts a line where the last did, further in a block", () => {
    const line = (s: string) => put(at(s)[0], broken(...at(s)));
    expect(line("  a|b")).toBe("  a\n  |b");
    expect(line("p {|}")).toBe("p {\n  |\n}");
    expect(line("  p {|")).toBe("  p {\n    |");
  });
  it("takes a suggestion, a property with its colon and its end", () => {
    const [s, caret] = at("p { dis|");
    expect(put(s, taken(s, caret, "dis", "display", true))).toBe("p { display: |;");
    const [v, on] = at("p { display: fl|; }");
    expect(put(v, taken(v, on, "fl", "flex", true))).toBe("p { display: flex|; }");
    const [j, there] = at("docu|");
    expect(taken(j, there, "docu", "document", false)).toEqual({ from: 0, to: 4, text: "document", caret: 8, more: false });
  });
  it("reads a hex colour and writes it back", () => {
    for (const hex of ["#ff0000", "#00ff7f", "#123456", "#ffffff", "#000000", "#80808080"]) expect(literalOf(colourOf(hex)), hex).toBe(hex);
    expect(literalOf(colourOf("#f008"))).toBe("#ff000088");
    expect(rgbOf({ h: 210, s: 1, v: 1, a: 1 })).toBe("#0080ff");
  });
});

describe("the code's field", () => {
  let app: Record<string, unknown>;
  afterEach(() => { void unmount(app); document.body.replaceChildren(); });
  const open = (more: Partial<BoostEditorState>) => {
    const said: [string, number?][] = [], asked: number[] = [];
    const props = $state({ editor: { text: "", spans: [], js: false, ...more } as unknown as BoostEditorState, change: (t: string, n?: number) => void said.push([t, n]), suggest: (n: number) => void asked.push(n) });
    app = mount(CodeField, { target: document.body, props });
    flushSync();
    const view = EditorView.findFromDOM(document.querySelector("[role=textbox]")!)!;
    return { said, asked, view, tell: (now: Partial<BoostEditorState>) => { props.editor = { ...props.editor, ...now }; flushSync(); },
      key: (key: string, how: KeyboardEventInit = {}) => { view.contentDOM.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true, ...how })); flushSync(); },
      type: (s: string) => { const c = view.state.selection.main.head; view.dispatch({ changes: { from: c, insert: s }, selection: { anchor: c + s.length }, userEvent: "input" }); flushSync(); } };
  };
  it("numbers its lines, colours its words and puts a swatch by a hex colour", () => {
    // p { / color: #ff0000 / }
    open({ text: "p {\n  color: #ff0000;\n}", spans: [5, 0, 1, 4, 6, 11, 2, 13, 20] });
    expect([...document.querySelectorAll(".cm-lineNumbers .cm-gutterElement")].map((e) => e.textContent).slice(-3)).toEqual(["1", "2", "3"]);
    expect(document.querySelector(".selector")!.textContent).toBe("p");
    expect(document.querySelector(".property")!.textContent).toBe("color");
    expect(document.querySelector<HTMLElement>(".swatch")!.style.getPropertyValue("--hex")).toBe("#ff0000");
    expect(document.querySelector(".cm-content")!.textContent).toBe("p {  color: #ff0000;}");
  });
  it("keeps a word's colour as it is typed before, and takes only its own text's", () => {
    const { view, type, tell, said } = open({ text: "p {}", spans: [5, 0, 1] });
    view.dispatch({ selection: { anchor: 0 } });
    type("/");
    expect(said).toEqual([["/p {}", 1]]);
    expect(document.querySelector(".selector")!.textContent).toBe("p");
    tell({ text: "p {}", spans: [0, 0, 4] }); // an answer about older text, the field not in use
    expect(view.state.doc.toString()).toBe("p {}");
    expect(said).toHaveLength(1);
  });
  it("offers what can follow, and takes it with Return", () => {
    const { view, type, tell, key, said, asked } = open({});
    view.focus(); type("p { dis");
    tell({ text: "p { dis", choices: { at: 7, prefix: "dis", rows: ["display", "displace"] } });
    const rows = () => [...document.querySelectorAll(".list [role=option]")];
    expect(rows().map((r) => [r.textContent, r.querySelector("b")!.textContent, r.getAttribute("aria-selected")])).toEqual([["display", "dis", "true"], ["displace", "dis", "false"]]);
    key("ArrowDown"); expect(rows()[1]!.getAttribute("aria-selected")).toBe("true");
    key("ArrowUp"); key("Enter");
    expect(said.at(-1)).toEqual(["p { display: ;", 13]);
    expect(rows()).toHaveLength(0);
    key(" ", { code: "Space", ctrlKey: true });
    expect(asked).toEqual([13]);
    // Esc closes the list alone.
    tell({ text: "p { display: ;", choices: { at: 13, prefix: "", rows: ["block"] } });
    expect(rows()).toHaveLength(1);
    key("Escape");
    expect(rows()).toHaveLength(0);
    // And a step back does not ask for one.
    key("z", { ctrlKey: true });
    expect(said.at(-1)![1]).toBeUndefined();
  });
  it("has the Mac's colours and measures", () => {
    const source = mac("Boosts/BoostCodeEditor");
    for (const [kind, hex] of [["property", "#0000FF"], ["selector", "#E00000"], ["string", "#A31515"], ["comment", "#008000"], ["number", "#098658"]] as const) {
      expect(source).toContain(`"${hex}"`);
      expect(css("CodeField.svelte", `.code :global(.${kind})`)).toContain(hex.toLowerCase());
    }
    expect(source).toContain("ofSize: 14, weight: .regular"); expect(source).toContain("minimumLineHeight = 21");
    expect(css("CodeField.svelte", ".code :global(.cm-scroller)")).toContain("14px/21px");
    expect(source).toContain("NSPoint(x: 68, y: 10)");
    expect(css("CodeField.svelte", ".code :global(.cm-gutters)")).toContain("width: 68px");
  });
});
