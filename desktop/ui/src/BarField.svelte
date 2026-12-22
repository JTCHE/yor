<!-- What the command bar is typed in (CommandTextField), in its own panel or on the home page. -->
<script lang="ts">
  import { t } from "./l10n";
  import type { Bar, Command } from "./host";

  let { bar, placeholder = bar.placeholder, send }: { bar: Bar; placeholder?: string; send: (c: Command) => void } = $props();
  let field = $state<HTMLInputElement>();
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
      if (push.selected) input.select(); else input.setSelectionRange(push.caret ?? push.text.length, push.caret ?? push.text.length);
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
  const focus = (node: HTMLInputElement): void => { node.focus(); };
</script>

<input bind:this={field} {@attach focus} oninput={edited} onkeydown={key} spellcheck="false" autocomplete="off" role="combobox" aria-expanded={!!bar.rows.length} aria-controls="suggestions" aria-autocomplete="both" aria-activedescendant={bar.rows[bar.selected] ? `suggestion-${bar.selected}` : undefined} aria-label={t("Search or address")} {placeholder} />

<style>
  input { flex: 1; min-width: 0; padding: 0; border: 0; outline: 0; background: none; user-select: text; }
</style>
