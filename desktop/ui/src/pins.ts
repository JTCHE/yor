// A press on an extension pinned in a bar: its popup hangs from its own button (ExtensionPopupWindow.swift), not from the
// site controls'. And their order (ToolbarGlyphButton): one dragged takes another's place, among those beside it.
import type { Command } from "./host";
import { moves } from "./motion";

export function pressPin(button: Element, run: Command, send: (c: Command) => void) {
  const at = button.getBoundingClientRect();
  send({ do: "popupAt", at: [[at.x, at.y, at.width, at.height]] });
  send(run);
}

export type Slot = { left: number; top: number; right: number; bottom: number };
/** [PinnedExtensions.nearestSlot] The place under the pointer, the gaps between them included; none outside them all. */
export function nearestSlot(x: number, y: number, slots: readonly Slot[]): number | undefined {
  const inside = (s: Slot) => x >= s.left && x < s.right && y >= s.top && y < s.bottom;
  if (!slots.length || !inside({ left: Math.min(...slots.map((s) => s.left)), top: Math.min(...slots.map((s) => s.top)), right: Math.max(...slots.map((s) => s.right)), bottom: Math.max(...slots.map((s) => s.bottom)) })) return undefined;
  const at = slots.findIndex(inside);
  if (at >= 0) return at;
  const far = slots.map((s) => Math.max(0, s.left - x, x - s.right) ** 2 + Math.max(0, s.top - y, y - s.bottom) ** 2);
  return far.indexOf(Math.min(...far));
}

/** A press that moved this far drags, and never runs the extension. */
const slop = 3;
const slide = "translate 0.16s ease-out"; // [Design.Motion.pinReorder]

/**
 * On each pin, which says whose it is in `data-pin`; those of one surface are in one `data-pins`. The pins slide into the order there
 * would be, over their own places, which stay where the pointer looks for them; nothing is told before it is let go. It is the same
 * function for the whole life of the button: the shell tells its state at each change, and a drag goes on through it.
 */
export const pinDrag = (send: (c: Command) => void) => (node: HTMLElement): (() => void) => {
  let press: { x: number; y: number; id: number } | undefined, dragged = false;
  let pins: HTMLElement[] = [], slots: Slot[] = [], to: number | undefined, settles: (() => void) | undefined;
  const beside = () => [...(node.closest("[data-pins]")?.querySelectorAll<HTMLElement>("[data-pin]") ?? [])];
  const told = (onto?: HTMLElement) => {
    const id = node.dataset.pin, text = onto?.dataset.pin;
    if (!id || !text || id === text) return false;
    send({ do: "extensionAct", title: "moveOnto", url: id, text });
    return true;
  };
  const clean = () => { for (const p of pins) for (const k of ["transition", "translate", "z-index", "background", "pointer-events"]) p.style.removeProperty(k); };
  /** Without a jump: the new order has come, and each is in its own place. */
  function settled() {
    settles?.();
    settles = undefined;
    clean();
    pins = [];
  }
  function drag(e: PointerEvent) {
    if (!press || e.pointerId !== press.id) return;
    e.stopPropagation();   // The bar it is in lifts its pane (Panes.svelte).
    const x = e.clientX - press.x, y = e.clientY - press.y;
    if (!dragged) {
      if (Math.hypot(x, y) <= slop) return;
      dragged = true;
      settled();
      pins = beside();
      slots = pins.map((p) => { const { left, top, right, bottom } = p.getBoundingClientRect(); return { left, top, right, bottom }; });
      to = undefined;
      // Its icon alone goes with the pointer.
      for (const [k, v] of [["z-index", "1"], ["background", "none"], ["transition", "none"]] as const) node.style.setProperty(k, v);
    }
    node.style.translate = `${x}px ${y}px`;
    const from = pins.indexOf(node), at = nearestSlot(e.clientX, e.clientY, slots), now = at === from || pins[at ?? -1]?.isConnected === false ? undefined : at;
    if (now !== to) show(from, (to = now));
  }
  /** The others in the places they would have. */
  function show(from: number, at?: number) {
    const order = pins.filter((p) => p !== node);
    order.splice(at ?? from, 0, node);
    order.forEach((p, i) => {
      if (p === node) return;
      const own = slots[pins.indexOf(p)]!, there = slots[i]!, x = there.left - own.left, y = there.top - own.top;
      p.style.transition = moves() ? slide : "none";
      p.style.translate = x || y ? `${x}px ${y}px` : "";
    });
  }
  function drop(e: PointerEvent) {
    if (!press || e.pointerId !== press.id) return;
    press = undefined;
    if (!dragged) return;
    const from = pins.indexOf(node), at = e.type === "pointerup" ? to : undefined, onto = at === undefined ? undefined : pins[at];
    if (!told(onto)) {
      show(from);
      if (moves()) node.style.transition = slide;
      node.style.translate = "";
      const over = setTimeout(settled, moves() ? 160 : 0);
      settles = () => clearTimeout(over);
      return;
    }
    // In its new place until the shell's order is drawn.
    node.style.translate = `${slots[at!]!.left - slots[from]!.left}px ${slots[at!]!.top - slots[from]!.top}px`;
    const watch = new MutationObserver(settled), over = setTimeout(settled, 500);
    watch.observe(node.closest("[data-pins]")!, { childList: true, subtree: true });
    settles = () => { watch.disconnect(); clearTimeout(over); };
  }
  function down(e: PointerEvent) {
    dragged = false;
    if (e.button !== 0 || !node.dataset.pin) return;
    press = { x: e.clientX, y: e.clientY, id: e.pointerId };
    node.setPointerCapture?.(e.pointerId);
  }
  /** What ends a drag isn't a click. */
  const click = (e: MouseEvent) => { if (!dragged) return; dragged = false; e.preventDefault(); e.stopImmediatePropagation(); };
  function key(e: KeyboardEvent) {
    if (press && dragged && e.key === "Escape") { e.preventDefault(); e.stopPropagation(); return drop(new PointerEvent("pointercancel", { pointerId: press.id })); }
    if (!e.altKey || e.ctrlKey || e.shiftKey || e.metaKey || (e.key !== "ArrowLeft" && e.key !== "ArrowRight") || !node.dataset.pin) return;
    e.preventDefault();
    e.stopPropagation();
    if (press) return;
    const all = beside(), next = all[all.indexOf(node) + (e.key === "ArrowLeft" ? -1 : 1)];
    if (!told(next)) return;
    // Its button is put elsewhere, which takes the keys from it.
    const box = node.closest("[data-pins]")!, watch = new MutationObserver(() => { watch.disconnect(); node.focus({ preventScroll: true }); });
    watch.observe(box, { childList: true, subtree: true });
    setTimeout(() => watch.disconnect(), 500);
  }
  const on = [["pointerdown", down], ["pointermove", drag], ["pointerup", drop], ["pointercancel", drop], ["keydown", key]] as [string, EventListener][];
  for (const [type, does] of on) node.addEventListener(type, does);
  node.addEventListener("click", click, true);
  node.setAttribute("aria-keyshortcuts", "Alt+ArrowLeft Alt+ArrowRight");
  return () => {
    for (const [type, does] of on) node.removeEventListener(type, does);
    node.removeEventListener("click", click, true);
    settled();
  };
};
