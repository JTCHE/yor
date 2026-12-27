import type { Attachment } from "svelte/attachments";
import type { Command, PageExtras } from "./host";
import type { MenuItem } from "./menus";
import look from "./page.json";

/** What every bar shows of the pages, and where Back's or Forward's menu hangs. */
export const over = $state<{ popups: NonNullable<PageExtras["popups"]>; anchor?: DOMRect; send: (c: Command) => void }>({ popups: [], send: () => {} });

/** Back or Forward, right-clicked or held (ButtonHold): the history that way, of the page `id` or the one shown. The press that opened it does no more. */
export const histories = (forward: boolean, id?: string): Attachment<HTMLButtonElement> => (node) => {
  let waiting: ReturnType<typeof setTimeout> | undefined, held = false;
  const show = () => { over.anchor = node.getBoundingClientRect(); over.send({ do: "page", title: "history", on: forward, ...(id ? { id } : {}) }); };
  const down = (e: PointerEvent) => { held = false; clearTimeout(waiting); if (e.button === 0 && !node.disabled) waiting = setTimeout(() => { held = true; show(); }, look.hold); };
  const up = () => clearTimeout(waiting);
  const click = (e: MouseEvent) => {
    // Ctrl-click: the nearest page that way in a new tab (BackForwardMenu.opensNewTab).
    if (!held && !(e.ctrlKey && e.detail)) return;
    if (!held) over.send({ do: "page", title: "historyTab", on: forward, ...(id ? { id } : {}) });
    held = false; e.preventDefault(); e.stopImmediatePropagation();
  };
  const menu = (e: MouseEvent) => { e.preventDefault(); if (!node.disabled) show(); };
  node.addEventListener("pointerdown", down); node.addEventListener("pointerup", up); node.addEventListener("pointerleave", up);
  node.addEventListener("click", click, true); node.addEventListener("contextmenu", menu);
  return () => {
    up();
    node.removeEventListener("pointerdown", down); node.removeEventListener("pointerup", up); node.removeEventListener("pointerleave", up);
    node.removeEventListener("click", click, true); node.removeEventListener("contextmenu", menu);
  };
};

/** What a press on Reload sends when it copies the tab: the middle button, or Ctrl [ReloadClick]. */
export const copies = (e: MouseEvent, id?: string): Command | undefined =>
  e.button === 1 || (e.ctrlKey && e.button === 0) ? { do: "reloadClick", ...(id ? { id } : {}), n: e.button, ...(e.ctrlKey ? { on: true } : {}), ...(e.shiftKey ? { back: true } : {}) } : undefined;

/** The pop-ups held back on a page (MainWindowController.blockedPopupsMenu). */
export function popupMenu(p: NonNullable<PageExtras["popups"]>[number]): MenuItem[] {
  const run = (title: string, more: { n?: number; on?: boolean } = {}): Command => ({ do: "page", title, id: p.page, ...more });
  return [
    { title: p.heading, off: true },
    ...p.rows.map((r): MenuItem => ({ title: r.title, tip: r.url, run: run("popup", { n: r.n }) })),
    ...(p.all ? ["line", { title: p.all, run: run("popup") }] as MenuItem[] : []),
    ...(p.allow ? ["line", { title: p.allow, on: !!p.allowed, run: run("allowPopups", { on: !p.allowed }) }] as MenuItem[] : []),
  ];
}
