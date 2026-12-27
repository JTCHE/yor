<!-- The Boost's code (BoostCodeEditor.swift): its lines counted, in its colours, each hex colour with its swatch, and what can follow
     the caret in a list. CodeMirror holds the text, its selection and its steps back. -->
<script lang="ts">
  import { history, historyKeymap, insertNewline, insertTab, standardKeymap } from "@codemirror/commands";
  import { Annotation, EditorState, Prec, StateEffect, StateField, type Range } from "@codemirror/state";
  import { Decoration, EditorView, highlightActiveLineGutter, keymap, lineNumbers, WidgetType, type DecorationSet } from "@codemirror/view";
  import type { Attachment } from "svelte/attachments";
  import { untrack } from "svelte";
  import CodePicker from "./CodePicker.svelte";
  import { broken, kinds, taken, typed, type Edit } from "./code";
  import type { BoostEditorState } from "./host";
  import art from "virtual:art";

  let { editor, change, suggest }: { editor: BoostEditorState; /** Its text, and the caret if something can follow it. */ change: (text: string, caret?: number) => void; suggest: (caret: number) => void } = $props();
  const css = untrack(() => !editor.js), glyph = art[css ? "wrench" : "chevron.left.forwardslash.chevron.right"]!;

  // The colours stay with their words until the shell has read the new text.
  class Swatch extends WidgetType {
    readonly literal: string;
    constructor(literal: string) { super(); this.literal = literal; }
    override eq(other: Swatch) { return other.literal === this.literal; }
    override toDOM() { const i = document.createElement("i"); i.className = "swatch"; i.dataset.hex = this.literal; i.style.setProperty("--hex", this.literal); return i; }
    override ignoreEvent() { return false; }
  }
  const coloured = StateEffect.define<number[]>();
  const marks = kinds.map((kind) => Decoration.mark({ class: kind === "keyword" && css ? "selector" : kind }));
  const colours = StateField.define<DecorationSet>({
    create: () => Decoration.none,
    update(was, tr) {
      const spans = tr.effects.find((e) => e.is(coloured))?.value as number[] | undefined;
      if (!spans) return was.map(tr.changes);
      const all: Range<Decoration>[] = [], text = tr.state.doc;
      for (let i = 0; i < spans.length; i += 3) {
        const [kind, from, to] = spans.slice(i, i + 3) as [number, number, number];
        if (to > text.length || from >= to) continue;
        // Room for it is made after what is before it, on the same line.
        if (kinds[kind] === "hex") { if (from > text.lineAt(from).from) all.push(Decoration.widget({ widget: new Swatch(text.sliceString(from, to)), side: 1 }).range(from)); }
        else all.push(marks[kind]!.range(from, to));
      }
      return Decoration.set(all, true);
    },
    provide: (f) => EditorView.decorations.from(f),
  });
  /** The shell's own text, not typed here. */
  const told = Annotation.define<boolean>();

  let view = $state.raw<EditorView>(), box = $state<HTMLElement>(), list = $state<HTMLElement>();
  /** What the list was closed on, and the row the arrows are on. */
  let closed = $state.raw<unknown>(), selected = $state(0), caret = $state(0), text = $state(""), alone = $state(true), focused = $state(false);
  const choices = $derived(focused && alone && editor.choices && editor.choices !== closed && editor.choices.at === caret && editor.text === text ? editor.choices : undefined);
  $effect(() => { void editor.choices; selected = 0; });
  $effect(() => { list?.children[selected]?.scrollIntoView?.({ block: "nearest" }); });
  // Asking where the caret is makes the view look at itself first: not while drawing.
  let place = $state.raw<{ x: number; y: number; width: number; height: number }>();
  $effect(() => { place = choices && under(choices); });
  function under(choices: NonNullable<BoostEditorState["choices"]>) {
    if (!view || !box) return;
    const at = view.coordsAtPos(choices.at), r = box.getBoundingClientRect();
    const width = Math.min(430, r.width - 12), height = Math.min(choices.rows.length, 12) * 21 + 2, foot = (at?.bottom ?? r.y) - r.y + 2;
    return { x: Math.max(0, Math.min((at?.left ?? r.x) - r.x - 28, r.width - width - 16)), y: foot + height <= r.height ? foot : Math.max(0, (at?.top ?? r.y) - r.y - height - 2), width, height };
  }
  let picker = $state.raw<{ literal: string; from: number; x: number; y: number; foot: number }>();
  const shut = () => { closed = editor.choices; };

  const put = (v: EditorView, e: Edit) => { v.dispatch({ changes: { from: e.from, to: e.to, insert: e.text }, selection: { anchor: e.caret }, scrollIntoView: true, userEvent: "input" }); return true; };
  function accept(i: number) {
    if (!view || !choices) return false;
    const { more, ...edit } = taken(text, choices.at, choices.prefix, choices.rows[i]!, css);
    put(view, edit);
    if (!more) shut();
    return true;
  }
  function key(event: KeyboardEvent, v: EditorView): boolean {
    if (event.isComposing) return false;
    if (picker) { picker = undefined; if (event.key === "Escape") { event.stopPropagation(); return true; } }
    const main = v.state.selection.main;
    if (event.code === "Space" && event.ctrlKey && main.empty) { closed = undefined; suggest(main.head); return true; }
    if (choices) {
      const step = { ArrowDown: 1, ArrowUp: -1 }[event.key];
      if (step) { selected = (selected + step + choices.rows.length) % choices.rows.length; return true; }
      if (event.key === "Enter" || event.key === "Tab") return accept(selected);
      if (event.key === "Escape") { shut(); event.stopPropagation(); return true; }
    }
    if (event.key === "Enter" && main.empty && !event.altKey && !event.ctrlKey && !event.metaKey) return put(v, broken(v.state.doc.toString(), main.head));
    return false;
  }
  const edits: Attachment<HTMLElement> = (node) => untrack(() => {
    text = editor.text;
    const v = view = new EditorView({
      parent: node,
      state: EditorState.create({ doc: text, extensions: [
        lineNumbers(), highlightActiveLineGutter(), history(), colours, EditorView.lineWrapping,
        EditorView.contentAttributes.of({ "aria-label": css ? "CSS" : "JavaScript", spellcheck: "false", autocapitalize: "off", autocorrect: "off" }),
        EditorState.lineSeparator.of("\n"),
        Prec.highest(EditorView.domEventHandlers({ keydown: key, scroll: () => { picker = undefined; shut(); }, mousedown: () => { picker = undefined; shut(); } })),
        EditorView.inputHandler.of((v, from, to, typing) => { const edit = from === to && !v.composing && typed(v.state.doc.toString(), from, typing); return !!edit && put(v, edit); }),
        keymap.of([{ key: "Tab", run: insertTab }, { key: "Enter", run: insertNewline }, ...historyKeymap, ...standardKeymap]),
        EditorView.updateListener.of((u) => {
          if (!u.docChanged && !u.selectionSet && !u.focusChanged) return;
          const main = u.state.selection.main;
          (caret = main.head, alone = main.empty, focused = v.hasFocus);
          if (!u.docChanged) return;
          picker = undefined;
          text = u.state.doc.toString();
          if (u.transactions.some((tr) => tr.annotation(told))) return;
          change(text, main.empty && !v.composing && !u.transactions.some((tr) => tr.isUserEvent("undo") || tr.isUserEvent("redo")) ? main.head : undefined);
        }),
      ] }),
    });
    return () => v.destroy();
  });
  // The shell's text comes in only as another's (an undone edit); its colours when they are this text's.
  $effect(() => {
    const now = editor.text, spans = editor.spans, v = view;
    if (!v) return;
    const mine = v.state.doc.toString();
    if (now === mine) v.dispatch({ effects: coloured.of(spans) });
    else if (!v.hasFocus) v.dispatch({ changes: { from: 0, to: mine.length, insert: now }, effects: coloured.of(spans), annotations: told.of(true) });
  });

  /** Over a swatch its picker opens, and stays while the pointer is by it. */
  function over(event: PointerEvent) {
    if (!view || !box || event.buttons) return;
    const r = box.getBoundingClientRect(), x = event.clientX - r.x, y = event.clientY - r.y;
    if (picker && x > picker.x - 12 && x < picker.x + 314 && y > picker.y - 10 && y < picker.y + 200) return;
    const swatch = (event.target as Element).closest?.<HTMLElement>(".swatch");
    if (!swatch) return void (picker = undefined);
    const at = swatch.getBoundingClientRect(), foot = at.bottom - r.y;
    shut();
    picker = { literal: swatch.dataset.hex!, from: view.posAtDOM(swatch), x: Math.max(0, Math.min(at.right - r.x + 2, r.width - 302 - 16)), y: foot + 190 + 6 < r.height ? foot + 6 : at.top - r.y - 190 - 6, foot };
  }
  function recolour(literal: string) {
    if (!view || !picker) return;
    const { from, literal: was } = picker;
    put(view, { from, to: from + was.length, text: literal, caret: from + literal.length });
    shut();
  }
  /** The part of a suggestion that is typed already. */
  const cut = (row: string, prefix: string) => { const at = prefix ? row.toLowerCase().indexOf(prefix.toLowerCase()) : -1; return at < 0 ? [row, "", ""] : [row.slice(0, at), row.slice(at, at + prefix.length), row.slice(at + prefix.length)]; };
</script>

<div class="code" bind:this={box} role="presentation" onpointermove={over} onpointerleave={() => (picker = undefined)}>
  <div class="text" {@attach edits}></div>
  {#if choices && place}
    <div class="list" role="listbox" style:left="{place.x}px" style:top="{place.y}px" style:width="{place.width}px" style:height="{place.height}px" bind:this={list}>
      {#each choices.rows as row, i (row)}{const [a, b, c] = $derived(cut(row, choices.prefix))}
        <button role="option" tabindex="-1" aria-selected={i === selected} onpointerdown={(e) => e.preventDefault()} onclick={() => accept(i)}><svg width="20" height="14" viewBox={glyph[0]} fill="currentColor" aria-hidden="true">{@html glyph[1]}</svg><span>{a}<b>{b}</b>{c}</span></button>
      {/each}
    </div>
  {/if}
  {#if picker}{#key picker}<div class="over" style:left="{picker.x}px" style:top="{picker.y}px"><CodePicker literal={picker.literal} commit={recolour} /></div>{/key}{/if}
</div>

<style>
  .code { position: relative; flex: 1; min-height: 0; overflow: hidden; background: rgb(251 251 251); user-select: text; }
  .text { height: 100%; }
  .code :global(.cm-editor) { height: 100%; outline: 0; color: #000; }
  /* Its lines start 68 in, their numbers end 41 in. */
  .code :global(.cm-scroller) { font: 14px/21px ui-monospace, "SF Mono", Menlo, Consolas, "DejaVu Sans Mono", monospace; }
  .code :global(.cm-content) { padding: 10px 0; caret-color: #000; }
  .code :global(.cm-line) { padding: 0 16px 0 0; }
  .code :global(.cm-gutters) { box-sizing: border-box; width: 68px; border: 0; color: rgb(128 128 128); background: none; }
  .code :global(.cm-lineNumbers) { width: 41px; }
  .code :global(.cm-lineNumbers .cm-gutterElement) { min-width: 0; padding: 0; text-align: right; }
  .code :global(.cm-activeLineGutter) { color: #237893; background: none; }
  .code :global(.property) { color: #0000ff; }
  .code :global(.keyword) { color: #0000ff; }
  .code :global(.selector) { color: #e00000; }
  .code :global(.string) { color: #a31515; }
  .code :global(.comment) { color: #008000; }
  .code :global(.number) { color: #098658; }
  .code :global(.swatch) { box-sizing: border-box; display: inline-block; width: 11px; height: 11px; margin: 0 2px; vertical-align: -1px; border: 1px solid #000; background: var(--hex); cursor: default; }
  .list { position: absolute; z-index: 1; box-sizing: border-box; overflow: hidden auto; border: 1px solid rgb(0 0 0 / 0.25); background: rgb(242 242 242); }
  .list button { display: flex; align-items: center; gap: 4px; width: 100%; height: 21px; padding: 0 3px; font: 14px/21px ui-monospace, "SF Mono", Menlo, Consolas, "DejaVu Sans Mono", monospace; text-align: left; white-space: nowrap; color: rgb(31 31 31); }
  .list button > :global(svg) { flex: none; color: rgb(97 97 97); }
  .list b { font-weight: 700; color: #0066bf; }
  .list [aria-selected="true"] { color: #fff; background: #0060c0; }
  .list [aria-selected="true"] > :global(svg) { color: #fff; }
  .list [aria-selected="true"] b { color: #9cdcfe; }
  .over { position: absolute; z-index: 1; }
</style>
