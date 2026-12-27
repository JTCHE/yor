import { flushSync } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { UpdateState } from "../src/host";
import { onCard, tilted } from "../src/memberCard";
import { theWindow } from "./window";

const ready: UpdateState = {
  version: "0.1.0", status: "You have v0.1.0. Would you like to install v0.1.1 now?", button: { title: "Install and Relaunch", action: "restart" },
  plain: { title: "Remind me Later", action: "later" }, notes: ["One <b>thing</b>", "Another"],
};

describe("About", () => {
  const w = theWindow();
  it("has Cra's version, copied on a click, its engine and its folder", () => {
    w.retell((s) => ({ ...s, settings: { page: "about", tab: "system", tabs: [{ id: "system", title: "System", first: "about", pages: [] }], sections: [{ rows: [{ id: "about", title: "Cra 0.1.0", detail: "Chromium 159.0.8154.113", value: "", button: "Copy the Cra version", note: "/home/me/Cra" }] }] } }));
    const card = document.querySelector<HTMLElement>("[data-row=about]")!, version = card.querySelector("button")!;
    expect([version.textContent, version.title, card.querySelector("small")!.textContent, card.textContent!.includes("Chromium 159.0.8154.113")]).toEqual(["Cra 0.1.0", "Copy the Cra version", "/home/me/Cra", true]);
    version.click();
    expect(w.last("setSetting")).toEqual({ do: "setSetting", title: "about", url: "" });
  });
});

describe("App Icon", () => {
  const w = theWindow();
  const choice = (id: string, name: string) => ({ id, name, label: `${name} app icon` });
  const show = (more = {}) => w.retell((s) => ({ ...s, settings: { page: "appIcon", tab: "design", tabs: [{ id: "design", title: "Design", first: "appIcon", pages: [] }], sections: [],
    appIcon: { current: "original", name: "Original", marks: [choice("original", "Original"), choice("mono", "Mono"), choice("neon", "Neon")], sizes: [16, 256], ...more } } }));
  const draws = () => {
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement) { return this.isConnected ? null : { drawImage() {} }; } as never;
    HTMLCanvasElement.prototype.toDataURL = function (this: HTMLCanvasElement) { return `data:image/png;base64,${this.width}`; };
  };
  const tile = (label: string) => document.querySelector<HTMLElement>(`[role=radio][aria-label="${label}"]`)!;
  it("sends the picked picture at each size, and none for the program's own", async () => {
    show();
    HTMLImageElement.prototype.decode = () => Promise.resolve();
    draws();
    expect(tile("Neon app icon").querySelector("img")).toBeTruthy();
    expect([tile("Original app icon").getAttribute("aria-checked"), tile("Neon app icon").getAttribute("aria-checked")]).toEqual(["true", "false"]);
    tile("Neon app icon").click();
    await vi.waitFor(() => expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "neon", paths: ["16", "256"] }));
    tile("Original app icon").click();
    expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "original" });
  });
  it("takes a dropped picture, says when it isn't one, and removes it", async () => {
    show();
    draws();
    const card = document.querySelector<HTMLElement>("[role=group][aria-label='Your own icon']")!;
    const drop = (file: File) => w.fire(card, "drop", {}, { dataTransfer: { files: [file] } });
    HTMLImageElement.prototype.decode = () => Promise.reject(new Error("no picture"));
    drop(new File(["x"], "notes.txt"));
    await vi.waitFor(() => expect(document.querySelector("p[role=status]")!.textContent).toBe("“notes.txt” isn’t an image Yor can read."));
    HTMLImageElement.prototype.decode = () => Promise.resolve();
    drop(new File(["x"], "me.png", { type: "image/png" }));
    await vi.waitFor(() => expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "custom", paths: ["16", "256"] }));
    show({ current: "custom", name: "Your own icon", own: "AAAA" });
    [...document.querySelectorAll<HTMLElement>("[aria-label='Your own icon'] button")].find((b) => b.textContent === "Remove")!.click();
    expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "remove" });
  });
});

describe("the member card and Share Cra", () => {
  const w = theWindow();
  const card = { name: "Ada Lovelace", nickname: "Plucky Skipper", since: "1 Dec 2026", theme: 1, stamps: [{ over: "EARLY", number: "’26" }], chosen: "", account: "Ada Lovelace" };
  const show = () => w.retell((s) => ({ ...s, settings: { page: "sync", tab: "sync", tabs: [{ id: "sync", title: "Ada", first: "sync", pages: [] }], sections: [], card, asksDefault: true } }));
  const press = (label: string) => { (document.querySelector<HTMLElement>(`[aria-label="${label}"]`) ?? [...document.querySelectorAll("button")].find((b) => b.textContent === label))!.click(); flushSync(); };
  const pens = () => {
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement) { return this.isConnected ? null : new Proxy({ measureText: () => ({ width: 40 }), createLinearGradient: () => ({ addColorStop() {} }) } as Record<string, unknown>, { get: (o, k: string) => o[k] ?? (() => {}), set: () => true }); } as never;
    HTMLCanvasElement.prototype.toDataURL = () => "data:image/png;base64,iVBORcard";
  };
  it("saves the card's picture and names it", () => {
    pens();
    show();
    expect(document.querySelector<HTMLImageElement>(".place img")!.alt).toBe("Ada Lovelace, Plucky Skipper, 1 Dec 2026");
    press("Save your card as a picture");
    expect(w.last("memberCard")).toEqual({ do: "memberCard", title: "save", text: "iVBORcard" });
    press("Edit the name on your card");
    const field = document.querySelector<HTMLInputElement>("[aria-label='Full name']")!;
    expect(field.placeholder).toBe("Ada Lovelace");
    field.value = "Ada";
    field.dispatchEvent(new Event("input", { bubbles: true }));
    press("Done");
    expect(w.last("memberCard")).toEqual({ do: "memberCard", title: "name", text: "Ada" });
    expect(document.querySelector("[aria-label='Full name']")).toBeNull();
    press("Make Yor your default");
    expect(w.last("memberCard")).toEqual({ do: "memberCard", title: "default" });
    press("Share Yor");
    expect(w.last("shareCra")).toEqual({ do: "shareCra", title: "open" });
  });
  it("shares the card where the computer has a window for it, and has Share Yor between sync and the data", async () => {
    pens();
    HTMLCanvasElement.prototype.toBlob = function (done) { done(new Blob(["x"], { type: "image/png" })); };
    show();
    expect(document.querySelector("[aria-label='Share your card']")).toBeNull();
    w.retell((s) => ({ ...s, settings: undefined }));
    const shared: ShareData[] = [];
    Object.assign(navigator, { canShare: () => true, share: async (what: ShareData) => void shared.push(what) });
    try {
      const row = (id: string) => ({ id, title: id, detail: "", value: "on" });
      w.retell((s) => ({ ...s, settings: { page: "sync", tab: "sync", tabs: [{ id: "sync", title: "Ada", first: "sync", pages: [] }], sections: [{ title: "Sync", rows: [row("a")] }, { title: "Your data", rows: [row("b")] }], card } }));
      press("Share your card");
      await vi.waitFor(() => expect(shared[0]?.files?.[0]?.name).toBe("My Yor Card.png"));
      const parts = [...document.querySelectorAll(".member h3, .member .card")].map((e) => (e.matches("h3") ? e.textContent : e.matches(".share") ? "share" : "card"));
      expect(parts).toEqual(["Sync", "card", "share", "Your data", "card"]);
      expect(document.querySelector(".share .plain svg")).not.toBeNull();
    } finally { Object.assign(navigator, { canShare: undefined, share: undefined }); }
  });
  it("turns toward the pointer, and is flat for less motion", () => {
    expect(tilted(240, 0, false)).toEqual({ yaw: 2, pitch: 2, scale: 1.05, x: 1, y: 0, on: true });
    expect(tilted(240, 0, true)).toEqual({ yaw: 0, pitch: 0, scale: 1, x: 0.5, y: 0.5, on: true });
    expect([onCard(-5, 100, false), onCard(-5, 100, true), onCard(-20, 100, true)]).toEqual([false, true, false]);
  });
  it("shares Cra's link", async () => {
    const wrote: string[] = [];
    Object.defineProperty(navigator, "clipboard", { configurable: true, value: { writeText: async (s: string) => void wrote.push(s) } });
    w.retell((s) => ({ ...s, shareCra: { message: "Here’s a link", link: "https://yorbrowser.com/x" } }));
    expect(w.last("overlay")).toEqual({ do: "overlay", on: true });
    press("COPY LINK");
    await vi.waitFor(() => expect(document.querySelector(".ticket .foot")!.textContent).toBe("COPIED!"));
    expect(wrote).toEqual(["https://yorbrowser.com/x"]);
    w.key("Escape", 27, {}, document.querySelector(".sheet")!);
    expect(w.last("shareCra")).toEqual({ do: "shareCra" });
  });
  it("raises the launch's shimmer once, over the page, and none for less motion", () => {
    // The tests' window asks for less motion.
    w.retell((s) => ({ ...s, launches: true }));
    expect(w.last("launched")).toEqual({ do: "launched" });
    expect(document.querySelector(".shimmer")).toBeNull();
    window.matchMedia = (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as unknown as typeof window.matchMedia;
    const tell = w.retell((s) => ({ ...s, launches: true }));
    expect(w.last("overlay")).toEqual({ do: "overlay", on: true });
    // A panel that opens meanwhile asks for the keys itself.
    const asks = () => w.sent.filter((c) => c.do === "overlay" && c.on).length, before = asks();
    tell({ ...w.now, launches: undefined, essentials: [] });
    expect(asks()).toBe(before + 1);
    tell({ ...w.now, essentials: undefined });
    document.querySelector(".shimmer")!.dispatchEvent(new Event("animationend"));
    flushSync();
    expect(document.querySelector(".shimmer")).toBeNull();
    expect(w.last("overlay")).toEqual({ do: "overlay", on: false });
  });
});

describe("what a screen reader is told", () => {
  const w = theWindow();
  it("says each toast in a place of its own, the same words again too", async () => {
    const tell = w.retell((s) => s), said = () => document.querySelector(".said[role=status]")!.textContent;
    expect(said()).toBe("");
    tell({ ...w.now, toast: { n: 1, text: "Copied" } });
    await vi.waitFor(() => expect(said()).toBe("Copied"));
    tell({ ...w.now, toast: { n: 2, text: "Copied" } });
    expect(said()).toBe("");
    await vi.waitFor(() => expect(said()).toBe("Copied"));
  });
  it("names the command bar's suggestion the arrows are on", () => {
    const rows = ["One", "Two"].map((title) => ({ id: title, kind: "page", title, detail: "", arrow: false, deletable: false }));
    w.retell((s) => ({ ...s, bar: { placeholder: "", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 1, rows, places: 2 } as never }));
    const field = document.querySelector<HTMLElement>("[role=combobox]");
    if (!field) throw new Error("no command bar");
    const on = document.getElementById(field.getAttribute("aria-activedescendant")!)!;
    expect([field.getAttribute("aria-expanded"), on.getAttribute("role"), on.getAttribute("aria-selected")]).toEqual(["true", "option", "true"]);
  });
});

describe("a finger held", () => {
  const w = theWindow();
  const at = (type: string, y = 100, on: Element = w.face("OKLCH Color Picker & Converter")) => w.fire(on, type, { clientX: 60, clientY: y }, { pointerType: "touch", pointerId: 3, isPrimary: true });
  beforeEach(() => {
    vi.useFakeTimers();
    vi.stubGlobal("DataTransfer", class { types = []; setData() {} getData() { return ""; } });
    vi.stubGlobal("DragEvent", class extends MouseEvent { constructor(type: string, public more: { dataTransfer: DataTransfer }) { super(type, more as never); } get dataTransfer() { return this.more.dataTransfer; } });
  });
  afterEach(() => { vi.useRealTimers(); vi.unstubAllGlobals(); });
  const menu = () => !!document.querySelector(".menu");
  it("opens the row's menu as it is let go, and none for a tap or a scroll", () => {
    at("pointerdown"); vi.advanceTimersByTime(200); at("pointerup");
    expect(menu()).toBe(false);
    at("pointerdown"); at("pointermove", 140); vi.advanceTimersByTime(900); at("pointerup", 140);
    expect(menu()).toBe(false);
    at("pointerdown"); vi.advanceTimersByTime(600); at("pointermove", 104); at("pointerup", 104);
    flushSync();
    expect(menu()).toBe(true);
  });
  it("takes the row along once it moves", () => {
    const over = w.row("Yor — A calmer way to browse");
    over.getBoundingClientRect = () => ({ x: 0, y: 130, width: 300, height: 32 }) as DOMRect;
    document.elementFromPoint = () => over;
    at("pointerdown"); vi.advanceTimersByTime(600); at("pointermove", 131); at("pointerup", 131);
    expect(w.last("moveItem")).toMatchObject({ do: "moveItem" });
    expect(menu()).toBe(false);
  });
});

describe("updates", () => {
  const w = theWindow();
  const sheet = () => document.querySelector<HTMLElement>("[aria-label='Software Update']")!;
  const asked = () => w.sent.filter((c) => c.do === "update").map((c) => ("title" in c ? c.title : undefined));
  it("the card is over the sidebar's foot: a click acts, its cross takes it away", () => {
    w.retell((s) => ({ ...s, updateCard: { title: "An update is ready!", subtitle: "Click to restart" } }));
    const card = document.querySelector<HTMLElement>("aside .card .does")!;
    expect(card.textContent!.trim()).toBe("An update is ready!Click to restart");
    expect(card.parentElement!.nextElementSibling!.tagName).toBe("FOOTER");
    card.click();
    document.querySelector<HTMLElement>("aside .card [aria-label=Dismiss]")!.click();
    expect(asked()).toEqual(["banner", "dismiss"]);
  });
  it("after one, the card has its rows, each to its page, and stays", () => {
    w.retell((s) => ({ ...s, updateCard: { title: "Yor updated!", subtitle: "", rows: [{ id: "whatsNew", title: "What’s new" }, { id: "sponsor", title: "Sponsor Yor" }, { id: "star", title: "Star on GitHub" }] } }));
    const card = document.querySelector<HTMLElement>("aside .card.updated")!;
    // [UpdatedCardRow.cardHeight]
    expect(card.style.height).toBe("133.7px");
    expect(card.querySelectorAll(".stars svg").length).toBe(5);
    expect([...card.querySelectorAll(".row")].map((r) => r.textContent!.trim())).toEqual(["What’s new", "Sponsor Yor", "Star on GitHub"]);
    card.querySelectorAll<HTMLElement>(".row")[1]!.click();
    expect(w.sent.at(-1)).toEqual({ do: "update", title: "row", url: "sponsor" });
    card.querySelector<HTMLElement>("[aria-label=Dismiss]")!.click();
    expect(asked().at(-1)).toBe("dismiss");
  });
  it("the ready card's heart ends its beat, and goes on under the pointer", () => {
    w.retell((s) => ({ ...s, updateCard: { title: "An update is ready!", subtitle: "Click to restart" } }));
    const card = document.querySelector<HTMLElement>("aside .card")!;
    const beats = () => !!card.querySelector("svg.beats"), end = () => { card.querySelector(".arrow")!.dispatchEvent(new Event("animationend")); flushSync(); };
    const point = (kind: string) => { card.dispatchEvent(new Event(kind)); flushSync(); };
    expect(beats() && !!card.querySelector(".ripple")).toBe(true);
    end();
    expect(beats()).toBe(false);
    point("pointerenter");
    expect(beats()).toBe(true);
    end();
    expect(beats()).toBe(true);
    point("pointerleave");
    expect(beats()).toBe(true);
    end();
    expect(beats()).toBe(false);
  });
  it("the window offers it with what is new, over the page", () => {
    w.retell((s) => ({ ...s, update: ready }));
    expect(w.sent).toContainEqual({ do: "overlay", on: true });
    expect(sheet().querySelector("[role=status]")!.textContent).toBe(ready.status);
    // The notes come from the network: text, never markup.
    expect([...sheet().querySelectorAll("li")].map((l) => l.textContent)).toEqual(ready.notes);
    for (const b of sheet().querySelectorAll("button")) b.click();
    expect(asked()).toEqual(["restart", "later", "page"]);
  });
  it("Return and Escape press its buttons, and no page gets them", () => {
    w.retell((s) => ({ ...s, update: ready }));
    expect(w.key("Enter", 13).defaultPrevented).toBe(true);
    expect(w.key("Escape", 27).defaultPrevented).toBe(true);
    expect(asked()).toEqual(["restart", "later"]);
  });
  it("shows how far the download is, and a bar with no end while that isn't known", () => {
    const tell = w.retell((s) => ({ ...s, update: { version: "0.1.0", status: "Downloading…", progress: 0.25, label: "50.0 MB of 200.0 MB", plain: { title: "Cancel", action: "later" } } }));
    const bar = () => sheet().querySelector<HTMLElement>("[role=progressbar]")!;
    expect([bar().getAttribute("aria-valuenow"), bar().querySelector("i")!.style.width]).toEqual(["25", "25%"]);
    expect(sheet().textContent).toContain("50.0 MB of 200.0 MB");
    tell({ ...w.now, update: { version: "0.1.0", status: "Preparing update…", progress: -1 } });
    expect([bar().className.includes("unknown"), bar().getAttribute("aria-valuenow"), sheet().querySelectorAll("button").length]).toEqual([true, null, 0]);
  });
  it("with the sidebar hidden a toast says it, and a click on it acts", () => {
    w.retell((s) => ({ ...s, sidebar: false, toast: { n: 1, text: "An update is ready! Restart", updates: true } }));
    document.querySelector<HTMLElement>("output button")!.click();
    expect(asked()).toEqual(["banner"]);
  });
});
