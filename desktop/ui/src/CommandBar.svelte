<script lang="ts">
  import Favicon from "./Favicon.svelte";
  import type { Bar, BarRow, Command } from "./host";
  import Icon, { type IconName } from "./Icon.svelte";

  let { bar, dark = false, little, send }: { bar: Bar; /** IncognitoLook.commandBarDark. */ dark?: boolean; /** A Little Window's, or its card. */ little?: "card" | "window"; send: (c: Command) => void } = $props();
  let field = $state<HTMLInputElement>();
  let list = $state<HTMLElement>();
  /** The field's own text without the completion after it; what the shell last heard. */
  let typed = "";
  let pushed = -1;
  let previewed = 0;
  /** The completion is in the field, selected. */
  let completed = false;

  // The shell answers a moment after a key: what it says about older text is left alone.
  $effect(() => {
    const input = field, { push, preview, previewVersion, completion, query } = bar;
    if (!input) return;
    if (push.version !== pushed) {
      pushed = push.version;
      previewed = previewVersion;
      typed = input.value = push.text;
      completed = false;
      if (push.selected) input.select(); else input.setSelectionRange(push.text.length, push.text.length);
      input.focus();
    } else if (previewVersion !== previewed) {
      previewed = previewVersion;
      input.value = preview ?? typed;
      completed = false;
      input.setSelectionRange(input.value.length, input.value.length);
    } else if (completion && query === typed && input.value === typed && completion.toLowerCase().startsWith(typed.toLowerCase())) {
      input.value = typed + completion.slice(typed.length);
      input.setSelectionRange(typed.length, input.value.length);
      completed = true;
    }
  });
  $effect(() => { list?.children[bar.selected]?.scrollIntoView?.({ block: "nearest" }); });

  function edited(event: Event) {
    const input = event.currentTarget as HTMLInputElement;
    typed = input.value;
    completed = false;
    const removes = (event as InputEvent).inputType?.startsWith("delete") === true;
    send({ do: "barQuery", title: typed, on: !removes && input.selectionStart === typed.length });
  }
  /** The completion becomes typed text (CommandTextField's Tab and →). */
  function take(): boolean {
    if (!completed || !field) return false;
    typed = field.value;
    completed = false;
    field.setSelectionRange(typed.length, typed.length);
    send({ do: "barQuery", title: typed, on: false });
    return true;
  }
  // Tab goes to the shell without a hint too: typed at once after a keyword, it comes before the hint does.
  function key(event: KeyboardEvent) {
    if (event.isComposing) return;
    const plain = !event.ctrlKey && !event.altKey && !event.metaKey;
    // Arc's ⌃J and ⌃K are Alt+J and Alt+K here, as ⌃ is Alt.
    const step = event.altKey && !event.ctrlKey ? { KeyJ: 1, KeyK: -1 }[event.code] : plain ? { ArrowDown: 1, ArrowUp: -1 }[event.key] : undefined;
    if (step) send({ do: "barMove", n: step });
    else if (event.key === "Enter") send(event.altKey ? { do: "barReturn", on: false, title: "split" } : { do: "barReturn", on: event.ctrlKey });
    else if (event.key === "Escape") send({ do: "barEscape" });
    else if (event.key === "Tab") { if (completed && !bar.hint) take(); else send({ do: "barTab" }); }
    else if (plain && !event.shiftKey && (event.key === "ArrowRight" || event.key === "End") && completed) take();
    else if (event.key === "Backspace" && bar.scope && !field?.value) send({ do: "barLeaveScope" });
    else return;
    event.preventDefault();
    event.stopPropagation();
  }
  const symbols: Record<string, IconName> = { magnifyingglass: "search", globe: "globe", command: "command", plus: "plus", "arrow.clockwise": "reload", trash: "close", clock: "reload" };
  const icon = (row: BarRow): IconName => symbols[row.symbol ?? "globe"] ?? (row.kind === "command" ? "command" : "globe");
  const focus = (node: HTMLInputElement): void => { node.focus(); };
</script>

<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) send({ do: "barClose" }); }}>
  <div class={["bar", little]} role="dialog" aria-label="Command Bar" style:color-scheme={dark ? "dark" : undefined} style:--selection={bar.selection} style:--fieldSelection={bar.fieldSelection} style:--places={bar.places}>
    <div class="field">
      <span class="lead"><Icon name="search" size={18} line={1.8} /></span>
      {#if bar.scope}<span class="scope">{bar.scope}</span>{/if}
      <input bind:this={field} {@attach focus} oninput={edited} onkeydown={key} spellcheck="false" autocomplete="off" aria-label="Search or address" placeholder={bar.placeholder} />
      {#if bar.hint}<span class="hint">{bar.hint}<kbd>Tab</kbd></span>{/if}
      {#if little}<button class="shut" aria-label="Close" onclick={() => send({ do: "barClose" })}><Icon name="close" size={14} line={1.8} /></button>{/if}
    </div>
    {#if bar.rows.length}
      <div class="rows" role="listbox" aria-label="Suggestions" bind:this={list} onscroll={() => send({ do: "barScrolled" })}>
        {#each bar.rows as row, i (row.id)}
          <div class={["row", { selected: i === bar.selected }]} role="option" tabindex="-1" aria-selected={i === bar.selected}
            onpointermove={(e) => { if (i !== bar.selected) send({ do: "barHover", n: i, x: e.screenX, y: e.screenY }); }}
            onpointerdown={(e) => e.preventDefault()} onclick={() => send({ do: "barPick", n: i })} onkeydown={() => {}}>
            <span class={["tile", { framed: row.kind === "command" || row.pill, white: row.kind === "tab" || row.kind === "page" }]}>
              {#if row.pill}<Icon name="arrow" />{:else if row.url && row.kind !== "search"}<Favicon url={row.url} />{:else}<Icon name={icon(row)} />{/if}
            </span>
            <span class="title">{row.title}{#if row.detail}<i> — {row.detail}</i>{/if}</span>
            {#if row.pill}<span class="pill">{row.emoji} {row.pill}</span>{/if}
            <span class="space"></span>
            {#if row.trailing}<span class="end">{row.trailing}</span>{/if}
            {#if row.arrow}<span class="tile framed go"><Icon name="arrow" /></span>{/if}
            {#if row.deletable && i === bar.selected}
              <button class="tile" aria-label="Delete suggestion" onclick={(e) => { e.stopPropagation(); send({ do: "barDelete", n: i }); }}><Icon name="close" size={14} line={1.7} /></button>
            {/if}
          </div>
        {/each}
      </div>
    {/if}
  </div>
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 4; }
  /* CommandBarView: the top is 168.5 pt over the window's middle; dark (26,26,26) at 0.85, light white at 0.94. */
  .bar { position: absolute; left: 50%; top: max(20px, calc(50% - 168.5px)); width: min(var(--commandBarWidth), 100vw - 80px); translate: -50% 0; border-radius: 12px; overflow: hidden;
         color: light-dark(rgb(0 0 0 / 0.85), #d6d6d6); --dim: light-dark(rgb(0 0 0 / 0.4), #757575); --faint: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.05));
         background: light-dark(rgb(255 255 255 / 0.94), rgb(26 26 26 / 0.85)); backdrop-filter: blur(30px); box-shadow: 0 24px 88px rgb(0 0 0 / 0.41), 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.15), rgb(255 255 255 / 0.18)); }
  .field { display: flex; align-items: center; gap: 10px; height: var(--barFieldHeight); padding: 0 22px 0 52px; }
  .lead { position: absolute; left: 21px; display: grid; place-items: center; width: 22px; color: var(--dim); }
  input { flex: 1; min-width: 0; padding: 0; border: 0; outline: 0; background: none; color: light-dark(#000, #fff); font: 500 var(--commandFieldSize)/1.4 var(--font); user-select: text; }
  input::placeholder { color: var(--dim); opacity: 1; }
  input::selection { background: var(--fieldSelection); }
  .scope, .pill { padding: 0 9px; border-radius: 4px; height: 24px; line-height: 24px; background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.13)); white-space: nowrap; }
  .hint { display: flex; align-items: center; gap: 8px; color: var(--dim); font-size: 13px; }
  kbd { padding: 2px 6px; border-radius: 4px; background: var(--faint); font: 500 11px var(--font); }
  .rows { height: calc(var(--places) * var(--barRowHeight) + (var(--places) - 1) * var(--barRowGap) + 18px); overflow-y: auto; scrollbar-width: none; padding: 8px 10px; position: relative; }
  .rows::before { content: ""; position: absolute; left: 16px; right: 16px; top: 0; height: 1px; background: light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.1)); }
  .row { display: flex; align-items: center; height: var(--barRowHeight); margin-bottom: var(--barRowGap); padding: 0 12px 0 10px; gap: 8px; border-radius: 6px; font-size: var(--barTitleSize); font-weight: 500; outline: 0; }
  .tile { display: grid; place-items: center; flex: none; width: 24px; height: 24px; border-radius: 4px; }
  .framed { background: var(--faint); }
  .title { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  i { font-style: normal; font-weight: 400; color: var(--dim); }
  .space { flex: 1; }
  .end { color: var(--dim); white-space: nowrap; }
  .go { margin-left: 2px; }
  .selected { background: var(--selection); color: #fff; --dim: rgb(255 255 255 / 0.85); }
  .selected .white, .selected .go, .selected .framed { background: #fff; color: rgb(from var(--selection) r g b / 1); }
  .selected .end { color: #fff; }
  /* [LittleCard] A Little Window's: its top a third of the way down; and the card's, which is the window. */
  .window { top: 33.333vh; width: min(500px, 100vw - 40px); max-height: calc(66.667vh - 1px); display: flex; flex-direction: column; }
  .card { left: 1px; right: 1px; top: 1px; width: auto; max-height: calc(100vh - 2px); display: flex; flex-direction: column; translate: none; border-radius: 0 0 9px 9px; background: #15141c; backdrop-filter: none; box-shadow: 0 0 0 1px #4b4a50; }
  .window .field, .card .field { flex: none; padding-right: 21px; }
  .card .field { padding-right: 21.5px; }
  .window .rows, .card .rows { min-height: 0; }
  .card .rows::before { left: 12px; right: 12px; background: #2c2b32; }
  .shut { flex: none; display: grid; place-items: center; width: 24px; height: 24px; border-radius: 6px; color: var(--dim); background: var(--faint); }
  .card .shut { color: #9c9a9e; background: #28262d; }
  button.tile { color: rgb(255 255 255 / 0.6); }
  button.tile:hover { background: rgb(255 255 255 / 0.2); color: #fff; }
</style>
