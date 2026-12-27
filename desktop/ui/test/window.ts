// The window on the stand-in shell, for a test file of its own.
import { flushSync, mount, unmount } from "svelte";
import { afterEach, beforeEach } from "vitest";
import App from "../src/App.svelte";
import { demoHost } from "../src/demo";
import type { CaptionsTold, Command, DragTold, Host, Row, ShellState, WindowTold } from "../src/host";

export function theWindow() {
  let app: Record<string, unknown>, shell: Host, now: ShellState;
  const w = {
    /** What the engine says of the fingers on the pad. */
    fingers: (_: { phase: "began" | "ended"; touch: boolean }) => {},
    /** What the engine says of the window itself. */
    place: (_: WindowTold) => {},
    /** And of the desktop's own buttons. */
    captions: (_: CaptionsTold) => {},
    /** What the engine says a page has of a drag. */
    pageHas: (_: DragTold) => {},
    sent: [] as Command[],
    get now() { return now; },
    /** The window as the shell would tell it, changed; nothing reaches the stand-in from then on. */
    retell(change: (s: ShellState) => ShellState) {
      unmount(app);
      let told: ((s: ShellState) => void) | undefined;
      app = mount(App, { target: document.body, props: { host: { listen: (t) => { told = t; t(now = change(now)); }, send: (c) => w.sent.push(c), wheel: (t) => { w.fingers = t; }, captions: (t) => { w.captions = (c) => { t(c); flushSync(); }; }, window: (t) => { w.place = (s) => { t(s); flushSync(); }; }, drag: (t) => { w.pageHas = (s) => { t(s); flushSync(); }; } } } });
      flushSync();
      return (s: ShellState) => { told!(now = s); flushSync(); };
    },
    row: (title: string) => [...document.querySelectorAll<HTMLElement>("nav .row")].find((e) => e.querySelector(".title")?.textContent === title)!,
    /** The button of the row. */
    face: (title: string) => w.row(title).querySelector<HTMLElement>(".open")!,
    fire(on: Element, type: string, at: MouseEventInit = {}, more: object = {}) {
      const event = new MouseEvent(type, { bubbles: true, cancelable: true, ...at });
      for (const [k, v] of Object.entries(more)) Object.defineProperty(event, k, { value: v });
      on.dispatchEvent(event);
      flushSync();
      return event;
    },
    key(key: string, keyCode: number, more: KeyboardEventInit = {}, on: EventTarget = document.body) {
      const event = new KeyboardEvent("keydown", { key, keyCode, bubbles: true, cancelable: true, ...more });
      on.dispatchEvent(event);
      flushSync();
      return event;
    },
    /** What a right click there offers: "—" a line, "(…)" dimmed, "▸" what opens another. */
    menu(on: Element) {
      w.fire(on, "contextmenu");
      return w.items(document.querySelector(".menu")!);
    },
    items: (menu: Element) => [...menu.querySelector(":scope > .rows")!.children].map((e) => {
      if (e.tagName === "HR") return "—";
      const b = e.matches(".sub") ? e.querySelector("button")! : e, name = b.matches(".colours") ? "◉" : b.textContent!.slice(0, -(b.querySelector(".keys")?.textContent!.length ?? 0) || undefined).trim();
      return `${(b as HTMLButtonElement).disabled ? `(${name})` : name}${e.matches(".sub") ? " ▸" : ""}`;
    }),
    choose(...titles: string[]) {
      for (const title of titles) {
        [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].findLast((e) => { const t = e.textContent!.replace("✓", "").trim(); return t === title || (!!e.querySelector("i") && t.endsWith(title)); })!.click();
        flushSync();
      }
    },
    close: () => { w.fire(document.querySelector(".veil[role=presentation]")!, "pointerdown"); },
    /** Straight to the stand-in. */
    tell: (c: Command) => { shell.send(c); flushSync(); },
    last: (verb: string) => w.sent.findLast((c) => c.do === verb),
  };
  beforeEach(() => {
    window.matchMedia = (query: string) => ({ matches: query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} }) as unknown as MediaQueryList;
    window.ResizeObserver = class { observe() {} unobserve() {} disconnect() {} } as unknown as typeof ResizeObserver;
    HTMLCanvasElement.prototype.getContext = () => null;
    Element.prototype.animate = () => {
      const animation = { onfinish: null as null | (() => void), cancel() {}, currentTime: 0, startTime: 0, effect: null };
      queueMicrotask(() => animation.onfinish?.());
      return animation as unknown as Animation;
    };
    w.sent = [];
    const demo = shell = demoHost();
    app = mount(App, { target: document.body, props: { host: { listen: (t) => demo.listen((s) => t(now = s)), send: (c) => { if (c.do !== "sidebarHold") w.sent.push(c); shell.send(c); } } } });
    flushSync();
  });
  afterEach(() => unmount(app));
  return w;
}

/** A tab, or with `children` a folder. */
export const row = (id: string, title: string, more: Partial<Row> = {}): Row => ({ id, title, folder: !!more.children, children: [], ...(more.children ? { expanded: true } : { url: `https://${id}.example/` }), ...more });
/** The first space, changed. */
export const inSpace = (s: ShellState, change: Partial<ShellState["spaces"][number]>): ShellState => ({ ...s, spaces: s.spaces.map((x, i) => (i ? x : { ...x, ...change })) });
