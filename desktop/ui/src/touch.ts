// A finger held on the interface, as everywhere on Windows: let go in place, it opens the menu a right click does; moved, it takes
// the row along. Chromium's own way of it depends on the system, and there isn't one on every Linux desktop: this is in its place.
const hold = 500, slop = 10;

interface Held { id: number; x: number; y: number; on: Element; timer: ReturnType<typeof setTimeout>; lifted?: boolean; from?: Element; data?: DataTransfer; over?: Element; taken?: boolean }

let held: Held | undefined;
/** The finger has what is under it: it no longer scrolls nor goes from space to space. */
export const lifted = () => !!held?.lifted;

export function fingers(node: HTMLElement): () => void {
  const at = (event: { clientX: number; clientY: number; screenX: number; screenY: number }) => ({ clientX: event.clientX, clientY: event.clientY, screenX: event.screenX, screenY: event.screenY });
  const tell = (type: string, on: Element, event: PointerEvent, relatedTarget?: Element | null) => !on.dispatchEvent(new DragEvent(type, { bubbles: true, cancelable: true, composed: true, dataTransfer: held!.data, relatedTarget, ...at(event) }));
  function finish(event?: PointerEvent) {
    const was = held;
    if (!was) return;
    clearTimeout(was.timer);
    if (was.from && event) {
      if (was.over && was.taken) tell("drop", was.over, event);
      tell("dragend", was.from, event);
    } else if (was.lifted && event) was.on.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, button: 2, ...at(event) }));
    held = undefined;
  }
  function down(event: PointerEvent) {
    if (event.pointerType !== "touch") return;
    // A second finger: neither.
    if (held) return void finish();
    const on = event.target as Element;
    if (on.closest("input, textarea, select, [contenteditable=true], [data-touch=own]")) return;
    const mine: Held = held = { id: event.pointerId, x: event.clientX, y: event.clientY, on, timer: setTimeout(() => { mine.lifted = true; navigator.vibrate?.(10); }, hold) };
  }
  function move(event: PointerEvent) {
    if (!held || event.pointerId !== held.id) return;
    const far = Math.hypot(event.clientX - held.x, event.clientY - held.y) > slop;
    if (!held.lifted) { if (far) finish(); return; }
    if (!held.from) {
      const from = far && held.on.closest("[draggable=true]");
      if (!from) return;
      [held.data, held.from] = [new DataTransfer(), from];
      if (tell("dragstart", from, event)) { held = undefined; return; }
    }
    const under = document.elementFromPoint(event.clientX, event.clientY) ?? undefined;
    if (held.over && held.over !== under) tell("dragleave", held.over, event, under);
    held.over = under;
    held.taken = !!under && tell("dragover", under, event);
  }
  const up = (event: PointerEvent) => { if (held && event.pointerId === held.id) finish(event); };
  const cancel = (event: PointerEvent) => {
    if (!held || event.pointerId !== held.id) return;
    if (held.from) { held.taken = false; tell("dragend", held.from, event); held.from = undefined; }
    held.lifted = false;
    finish();
  };
  // Chromium's own, while a finger is down.
  const own = (event: Event) => { if (event.isTrusted && held) { event.preventDefault(); event.stopImmediatePropagation(); } };
  const still = (event: TouchEvent) => { if (lifted() && event.cancelable) event.preventDefault(); };
  const all: [string, (e: never) => void, AddEventListenerOptions?][] = [["pointerdown", down], ["pointermove", move], ["pointerup", up], ["pointercancel", cancel], ["dragstart", own], ["contextmenu", own], ["touchmove", still, { passive: false }], ["touchend", still, { passive: false }]];
  for (const [type, run, more] of all) node.addEventListener(type, run as EventListener, { capture: true, ...more });
  return () => { clearTimeout(held?.timer); held = undefined; for (const [type, run] of all) node.removeEventListener(type, run as EventListener, { capture: true }); };
}
