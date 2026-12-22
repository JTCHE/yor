// Keys pressed while the interface has them: the shell says what they do (cra_shell_key), but for a field's own.
const typing = new Set(["a", "c", "v", "x", "y", "z", "backspace", "delete", "arrowleft", "arrowright", "home", "end"]);

/** The modifiers down, as cra_shell_key takes them. */
export const held = (e: KeyboardEvent): number => (e.ctrlKey ? 1 : 0) | (e.altKey ? 2 : 0) | (e.shiftKey ? 4 : 0);

/** The press as the shell takes it, or nothing for one that types or edits. */
export function shellKey(e: KeyboardEvent, inField: boolean): { code: number; modifiers: number } | undefined {
  if (e.metaKey || e.getModifierState?.("AltGraph") || ["Control", "Shift", "Alt", "Meta"].includes(e.key)) return undefined;
  if (!e.ctrlKey && !e.altKey && e.key !== "F12") return undefined;
  if (inField && e.ctrlKey && !e.altKey && typing.has(e.key.toLowerCase())) return undefined;
  return { code: e.keyCode, modifiers: held(e) | (e.repeat ? 8 : 0) };
}
