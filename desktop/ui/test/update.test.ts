import { describe, expect, it, vi } from "vitest";
import type { UpdateState } from "../src/host";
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
    appIcon: { current: "plain", name: "No Background", marks: [choice("plain", "No Background"), choice("mono", "Mono")], readyMade: [choice("neon", "Neon")], sizes: [16, 256], ...more } } }));
  const draws = () => {
    HTMLCanvasElement.prototype.getContext = function (this: HTMLCanvasElement) { return this.isConnected ? null : { drawImage() {} }; } as never;
    HTMLCanvasElement.prototype.toDataURL = function (this: HTMLCanvasElement) { return `data:image/png;base64,${this.width}`; };
  };
  const tile = (label: string) => document.querySelector<HTMLElement>(`[role=radio][aria-label="${label}"]`)!;
  it("sends the picked picture at each size, and none for Cra's own", async () => {
    show();
    HTMLImageElement.prototype.decode = () => Promise.resolve();
    draws();
    expect(tile("Neon app icon").querySelector("img")).toBeTruthy();
    expect([tile("No Background app icon").getAttribute("aria-checked"), tile("Neon app icon").getAttribute("aria-checked")]).toEqual(["true", "false"]);
    tile("Neon app icon").click();
    await vi.waitFor(() => expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "neon", paths: ["16", "256"] }));
    tile("No Background app icon").click();
    expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "plain" });
  });
  it("takes a dropped picture, says when it isn't one, and removes it", async () => {
    show();
    draws();
    const card = document.querySelector<HTMLElement>("[role=group][aria-label='Your own icon']")!;
    const drop = (file: File) => w.fire(card, "drop", {}, { dataTransfer: { files: [file] } });
    HTMLImageElement.prototype.decode = () => Promise.reject(new Error("no picture"));
    drop(new File(["x"], "notes.txt"));
    await vi.waitFor(() => expect(document.querySelector("[role=status]")!.textContent).toBe("“notes.txt” isn’t an image Cra can read."));
    HTMLImageElement.prototype.decode = () => Promise.resolve();
    drop(new File(["x"], "me.png", { type: "image/png" }));
    await vi.waitFor(() => expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "custom", paths: ["16", "256"] }));
    show({ current: "custom", name: "Your own icon", own: "AAAA" });
    [...document.querySelectorAll<HTMLElement>("[aria-label='Your own icon'] button")].find((b) => b.textContent === "Remove")!.click();
    expect(w.last("appIcon")).toEqual({ do: "appIcon", title: "remove" });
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
