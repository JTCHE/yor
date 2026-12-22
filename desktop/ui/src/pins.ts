// A press on an extension pinned in a bar: its popup hangs from its own button (ExtensionPopupWindow.swift), not from the
// site controls'.
import type { Command } from "./host";

export function pressPin(button: Element, run: Command, send: (c: Command) => void) {
  const at = button.getBoundingClientRect();
  send({ do: "popupAt", at: [[at.x, at.y, at.width, at.height]] });
  send(run);
}
