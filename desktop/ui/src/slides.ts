// The rows of a list as they change place [SpaceListView.placeViews]: each keeps its size and slides from where it was drawn,
// a new one fades in, and one that goes fades where it stood while the others slide over it.
import type { TransitionConfig } from "svelte/transition";
import type { Row } from "./host";
import { drag } from "./drag.svelte";
import { settled } from "./gapList";
import { moves, rowMotion } from "./motion";

/** What makes the rows move: which there are, in what order, and the folders that are open. */
export const order = (rows: Row[]): string => rows.map((r) => `${r.id}${r.expanded ? `(${order(r.children)})` : r.peeked?.length ? `[${r.peeked.map((p) => p.row.id)}]` : ""}`).join();

interface Stood { x: number; y: number; width: number; height: number }
/** The slide being worked out: from before the list changes until just after. */
let now: { stood: Map<string, Stood>; stays: Set<string>; open: Set<string>; leaving: [HTMLElement, Stood][]; ms: number; ease: (t: number) => number; easing: string } | undefined;

const css = { row: "cubic-bezier(0.2, 0.9, 0.25, 1)", open: "cubic-bezier(0, 0, 0.58, 1)", close: "cubic-bezier(0.25, 0.1, 0.25, 1)" };
const nameOf = (e: HTMLElement) => e.dataset.row ?? (e.dataset.in ? `in ${e.dataset.in}` : e.dataset.box ? `box ${e.dataset.box}` : `.${e.className.split(" ")[0]}`);
const opens = (key: string) => new Set(key.match(/[^,()[\]]+(?=\()/g));

export class Slides {
  #running: Animation[] = [];
  #key?: string;

  #each(list: HTMLElement): Map<string, [HTMLElement, Stood]> {
    const box = list.getBoundingClientRect(), all = new Map<string, [HTMLElement, Stood]>();
    // Rows, and what stands among them; `data-in`: a folder's own; `data-box`: its card.
    for (const e of list.querySelectorAll<HTMLElement>("[data-row], [data-in], [data-box], .line, .new, .toPin")) {
      if (e.style.position === "absolute") continue;
      const r = e.getBoundingClientRect();
      all.set(nameOf(e), [e, { x: r.x - box.x, y: r.y - box.y, width: r.width, height: r.height }]);
    }
    return all;
  }

  /** `key`: [order] of what the list is about to show. */
  before(list: HTMLElement | undefined, key: string) {
    const was = this.#key;
    this.#key = key;
    now = undefined;
    if (!list || was === undefined || was === key || !moves()) return;
    const [shut, open] = [opens(was), opens(key)], as = [...open].some((id) => !shut.has(id) && was.includes(id)) ? "open" : [...shut].some((id) => !open.has(id) && key.includes(id)) ? "close" : "row";
    const stood = new Map([...this.#each(list)].map(([id, [, at]]) => [id, at]));
    now = { stood, stays: new Set(key.split(/[,()[\]]+/)), open, leaving: [], ...rowMotion[as], easing: css[as] };
  }

  after(list: HTMLElement | undefined) {
    const slide = now;
    now = undefined;
    // What was dragged on cards shows where it landed at once: the gap was there.
    const landed = list && settled(list) ? drag.settles : undefined;
    if (landed) drag.settles = undefined;
    if (!list || !slide) return;
    for (const a of this.#running) a.cancel();
    this.#running = [];
    for (const [node] of slide.leaving) Object.assign(node.style, { position: "absolute", margin: "0", pointerEvents: "none" });
    const timing = { duration: slide.ms, easing: slide.easing }, foot = list.clientHeight, seen = (s: Stood) => s.y + s.height > -40 && s.y < foot + 40, all = this.#each(list), box = list.getBoundingClientRect();
    const slides: [HTMLElement, Keyframe][] = [], fresh: [HTMLElement, boolean][] = [];
    for (const [id, [node, is]] of all) {
      const was = slide.stood.get(id);
      if (id.startsWith("in ") || landed?.has(id)) continue;
      if (!was) { if (seen(is)) fresh.push([node, id.startsWith("box ") ? false : Number(node.dataset.depth) > 0]); }
      else if (!seen(was) && !seen(is)) continue;
      // A card grows and shrinks; a row never.
      else if (id.startsWith("box ")) { if (was.y !== is.y || was.height !== is.height) slides.push([node, { top: `${was.y - is.y}px`, bottom: `${is.y + is.height - was.y - was.height}px` }]); }
      else if (was.y !== is.y || was.x !== is.x) slides.push([node, { translate: `${was.x - is.x}px ${was.y - is.y}px` }]);
    }
    for (const [node, was] of slide.leaving) {
      const of = (node.offsetParent ?? list).getBoundingClientRect(), scrolled = node.offsetParent === list ? list.scrollTop : 0;
      Object.assign(node.style, { left: `${was.x + box.x - of.x}px`, top: `${was.y + box.y - of.y + scrolled}px`, width: `${was.width}px`, height: `${was.height}px` });
    }
    for (const [node, from] of slides) this.#running.push(node.animate([from, {}], timing));
    for (const [node, drops] of fresh) {
      node.animate([{ opacity: 0 }, {}], timing);
      // Inside a folder they come from just above.
      if (drops) this.#running.push(node.animate([{ translate: "0 -6px" }, {}], timing));
    }
  }
}

/** A row on its way out; or a folder's rows (`in …`) and its card (`box …`), all together. */
export function leaves(node: HTMLElement, { id }: { id: string }): TransitionConfig {
  const was = now?.stood.get(id), within = node.parentElement?.closest<HTMLElement>("[data-in]")?.dataset.in;
  if (!now || !was || now.stays.has(id) || now.open.has(id.replace(/^(in|box) /, "")) || within && !now.open.has(within)) return { duration: 0 };
  now.leaving.push([node, was]);
  return { duration: now.ms, easing: now.ease, css: (t) => `opacity: ${t}` };
}
