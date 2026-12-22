// Keys pressed while the interface has them: the shell says what they do (cra_shell_key), but for a field's own.
const typing = new Set(["a", "c", "v", "x", "y", "z", "backspace", "delete", "arrowleft", "arrowright", "home", "end"]);

/** The modifiers down, as cra_shell_key takes them. */
export const held = (e: { ctrlKey: boolean; altKey: boolean; shiftKey: boolean }): number => (e.ctrlKey ? 1 : 0) | (e.altKey ? 2 : 0) | (e.shiftKey ? 4 : 0);

/** Windows says AltGr for Ctrl+Alt too, where the two make a character: only the right Alt is AltGr. */
export function rightAlt(e: KeyboardEvent, was: boolean): boolean {
  return e.code === "AltRight" ? e.type === "keydown" : was;
}

/** The press as the shell takes it, or nothing for one that types, edits or copies words picked in the interface. `altGr`: AltGraph is the right Alt's. */
export function shellKey(e: KeyboardEvent, inField: boolean, altGr = true, picked = false): { code: number; modifiers: number } | undefined {
  const graph = e.getModifierState?.("AltGraph") === true, both = graph && !altGr;
  if (e.metaKey || (graph && altGr) || ["Control", "Shift", "Alt", "Meta"].includes(e.key)) return undefined;
  if (!both && !e.ctrlKey && !e.altKey && e.key !== "F12") return undefined;
  if (inField && e.ctrlKey && !e.altKey && typing.has(e.key.toLowerCase())) return undefined;
  if (picked && e.ctrlKey && !e.altKey && !e.shiftKey && e.key.toLowerCase() === "c") return undefined;
  return { code: e.keyCode, modifiers: held(e) | (both ? 3 : 0) | (e.repeat ? 8 : 0) };
}
