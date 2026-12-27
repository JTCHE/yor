import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import type { ReaderLook, ShellState } from "../src/host";
import { theWindow } from "./window";

const menu: ReaderLook["menu"] = {
  fonts: [{ id: "serif", title: "Serif", on: true }, { id: "sans", title: "Sans Serif", on: false }], widths: [{ id: "narrow", title: "Narrow", on: false }, { id: "medium", title: "Medium", on: true }, { id: "wide", title: "Wide", on: false }],
  themes: [{ id: "automatic", title: "Automatic", on: true, dot: ["#fbfaf8", "#1c1c1e"] }, { id: "light", title: "Light", on: false, dot: ["#fbfaf8"] }, { id: "sepia", title: "Sepia", on: false, dot: ["#f5ecd9"] }, { id: "dark", title: "Dark", on: false, dot: ["#1c1c1e"] }],
  size: "14 pt", shrinks: false, grows: true,
};

describe("Sites installed as apps", () => {
  const w = theWindow();
  const list = (rows: { name: string; host: string }[]) => (s: ShellState): ShellState => ({ ...s, settings: { page: "behavior", tab: "tabs", tabs: [{ id: "tabs", title: "Tabs", first: "behavior", pages: [] }], sections: [], apps: { rows } } as unknown as ShellState["settings"] });
  it("opens and removes each, and Escape closes the list", () => {
    const tell = w.retell(list([{ name: "Mail", host: "mail.test" }, { name: "Notes", host: "notes.test" }]));
    const rows = [...document.querySelectorAll(".sheet .row")];
    expect(rows.map((r) => r.querySelector("span")!.textContent)).toEqual(["Mailmail.test", "Notesnotes.test"]);
    w.fire(rows[1]!.querySelector("button")!, "click");
    expect(w.last("apps")).toEqual({ do: "apps", title: "open", n: 1 });
    w.fire(document.querySelector("[aria-label='Remove Mail']")!, "click");
    expect(w.last("apps")).toEqual({ do: "apps", title: "remove", n: 0 });
    tell(list([])(w.now));
    expect(document.querySelector(".none")!.textContent).toContain("Install Page as App…");
    w.key("Escape", 27);
    expect(w.last("apps")).toEqual({ do: "apps", title: "close" });
  });
});

describe("Reader", () => {
  const w = theWindow();
  const read = (more?: Partial<ReaderLook>, bar = true) => (s: ShellState): ShellState => ({ ...s, page: { readers: [{ page: s.spaces[0]!.selectedTab!, close: "Hide Reader (Ctrl+Alt+R)", look: { ink: "#8a8a8e", dark: false, ...more } }], ...(bar ? { reader: true } : {}) } });
  const named = (name: string) => document.querySelector<HTMLElement>(`[aria-label="${name}"]`);
  const press = (name: string) => { w.fire(named(name)!, "click"); return w.last("reader"); };

  it("has its two buttons over the page, which takes the pointer around them", () => {
    w.retell(read());
    const id = w.now.spaces[0]!.selectedTab!;
    expect(w.last("notice")).toMatchObject({ at: [[0, 0, 0, 0]] });
    expect(w.sent).not.toContainEqual({ do: "overlay", on: true });
    expect(press("Reader Settings")).toEqual({ do: "reader", id, title: "menu" });
    expect(press("Hide Reader (Ctrl+Alt+R)")).toEqual({ do: "reader", id, title: "close" });
    w.key("Escape", 27);
    expect(w.last("key")).toEqual({ do: "key", code: 27, modifiers: 0 });
  });
  it("Aa picks the font, the size, the width and the page", () => {
    const tell = w.retell(read({ menu }));
    const pick = (name: string) => { w.fire([...document.querySelectorAll("[role=radio]")].find((e) => e.textContent!.trim() === name)!, "click"); return (w.last("reader") as { title: string }).title; };
    expect(["Sans Serif", "Wide", "Sepia"].map(pick)).toEqual(["font:sans", "width:wide", "theme:sepia"]);
    // The Mac's order, and the pages as round swatches named under them.
    expect([...document.querySelectorAll("[role=dialog] .row > span")].map((e) => e.textContent)).toEqual(["Text Size", "Font", "Width", "Page"]);
    expect([...document.querySelectorAll(".themes button")].map((e) => [e.firstElementChild!.tagName, e.textContent!.trim()])).toEqual([["I", "Automatic"], ["I", "Light"], ["I", "Sepia"], ["I", "Dark"]]);
    expect([...document.querySelectorAll("[role=radio][aria-checked=true]")].map((e) => e.textContent!.trim())).toEqual(["Serif", "Medium", "Automatic"]);
    expect((named("Smaller Text") as HTMLButtonElement).disabled).toBe(true);
    expect(press("Larger Text")).toMatchObject({ title: "size:larger" });
    // Escape is the menu's first.
    w.key("Escape", 27, {}, document.querySelector("[role=dialog]")!);
    expect(w.last("reader")).toMatchObject({ title: "menuClosed" });
    expect(w.last("key")).toBeUndefined();
    w.fire(document.body, "pointerdown");
    expect(w.sent.filter((c) => c.do === "reader" && c.title === "menuClosed")).toHaveLength(2);
    tell(read()(w.now));
    expect(document.querySelector("[role=dialog]")).toBeNull();
  });
  it("its button ends the address field, only with the setting on", () => {
    const tell = w.retell(read());
    w.fire(document.querySelector("[data-address] [aria-label='Hide Reader']")!, "click");
    expect(w.last("perform")).toEqual({ do: "perform", title: "readerMode" });
    tell({ ...w.now, page: { reader: false } });
    expect(document.querySelector("[data-address] [aria-label='Show Reader']")).not.toBeNull();
    tell({ ...w.now, page: undefined });
    expect(document.querySelector("[data-address] [aria-label='Show Reader']")).toBeNull();
  });
});

describe("Notify Me", () => {
  const w = theWindow();
  const often = [{ id: "hourly", title: "Every Hour" }, { id: "daily", title: "Every Day" }];
  const type = (el: Element, text: string) => { (el as HTMLInputElement).value = text; w.fire(el, "input"); };
  it("asks what to look for and how often, and says why it can't", () => {
    const ask = { page: "Shoes", lookFor: "", interval: "daily", often, watched: false };
    const tell = w.retell((s) => ({ ...s, notifyMe: ask }));
    expect(w.last("overlay")).toEqual({ do: "overlay", on: true });
    const input = document.querySelector("form input")!;
    expect(document.activeElement).toBe(input);
    const how = document.querySelector<HTMLElement>("form [aria-haspopup=menu]")!;
    expect(how.textContent).toBe("Check Every Day");
    how.click(); flushSync();
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Every Hour", "Every Day✓"]);
    w.choose("Every Hour");
    expect(how.textContent).toBe("Check Every Hour");
    type(input, "price below $300");
    w.fire(document.querySelector("form")!, "submit");
    expect(w.last("notifyMe")).toEqual({ do: "notifyMe", title: "confirm", text: "price below $300", url: "hourly" });
    tell({ ...w.now, notifyMe: { ...ask, watched: true, problem: "No room" } });
    expect(document.querySelector("[role=alert]")!.textContent).toBe("No room");
    expect([...document.querySelectorAll("form button")].map((b) => b.textContent)).toEqual(["Check Every Hour", "Stop Watching", "Done"]);
    w.key("Escape", 27);
    expect(w.last("notifyMe")).toEqual({ do: "notifyMe", title: "close" });
  });
  it("lists the watched pages, each edited in its row", () => {
    const rows = [{ id: "a", name: "Shoes", lookFor: "in stock", interval: "hourly", what: "in stock · Every Hour", status: "Not checked yet" }];
    w.retell((s) => ({ ...s, settings: { page: "pages", tab: "tabs", tabs: [{ id: "tabs", title: "Tabs", first: "pages", pages: [] }], sections: [], watches: { rows, often } } as unknown as ShellState["settings"] }));
    const button = (name: string) => [...document.querySelectorAll(".sheet button")].find((b) => b.textContent === name)!;
    w.fire(button("Check Now"), "click");
    expect(w.last("notifyMe")).toEqual({ do: "notifyMe", title: "checkNow", id: "a" });
    w.fire(button("Edit"), "click");
    expect((document.querySelector(".sheet input") as HTMLInputElement).value).toBe("in stock");
    type(document.querySelector(".sheet input")!, "sold out");
    w.fire(document.querySelector(".sheet form")!, "submit");
    expect(w.last("notifyMe")).toEqual({ do: "notifyMe", title: "save", id: "a", text: "sold out", url: "hourly" });
    w.fire(button("Remove"), "click");
    expect(w.last("notifyMe")).toEqual({ do: "notifyMe", title: "remove", id: "a" });
  });
});
