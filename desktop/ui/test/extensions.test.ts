import { describe, expect, it } from "vitest";
import type { ExtensionsState, ShellState } from "../src/host";
import { panelWidth } from "../src/sidePanel";
import { theWindow } from "./window";

const page = (extensions: ExtensionsState) => (s: ShellState): ShellState => ({ ...s, settings: { page: "extensions", tab: "extensions", tabs: [{ id: "extensions", title: "Extensions", first: "extensions", pages: [] }], sections: [], extensions } as unknown as ShellState["settings"] });
const button = (text: string) => [...document.querySelectorAll<HTMLButtonElement>("button")].find((b) => b.textContent!.trim().startsWith(text))!;

describe("Settings ▸ Extensions", () => {
  const w = theWindow();
  const own = { id: "b", name: "Buoy", version: "1.2", description: "Floats", lines: [], profile: "Default", shares: true };
  const shared = { id: "b", name: "Buoy", version: "1.2", lines: ["Shared with every profile"], on: true, stop: "Stop Sharing (uncheck the other profiles first)", canStop: false,
    menu: [{ folder: "Default", title: "Personal (its settings)", on: true, off: true }, { folder: "Profile W", title: "Work", on: true }] };

  it("lists each profile's, and adds one", () => {
    const tell = w.retell(page({ sections: [{ title: "Personal", rows: [own] }] }));
    expect(document.querySelector(".setting b")!.textContent).toBe("Buoy 1.2");
    w.fire(button("Remove…"), "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "remove", url: "b", text: "Default" });
    w.fire(button("Share across"), "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "sheet", url: "b", text: "Default" });
    w.fire(button("Install from .crx"), "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "addFile" });
    tell(page({ sections: [], problem: "Not a package" })(w.now));
    expect(document.querySelector(".none")!.textContent).toContain("No extensions installed.");
    expect(document.querySelector("[role=alert]")!.textContent).toBe("Not a package");
  });
  it("a shared one has a switch and its profiles", () => {
    w.retell(page({ sections: [{ title: "Shared across Profiles", rows: [shared] }] }));
    const box = document.querySelector<HTMLInputElement>("[role=switch]")!;
    box.checked = false; w.fire(box, "change");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "switch", url: "b", on: false });
    w.fire(button("Profiles"), "click");
    const rows = [...document.querySelectorAll<HTMLButtonElement>(".menu button")];
    expect(rows.map((r) => [r.disabled, r.getAttribute("aria-checked")])).toEqual([[true, "true"], [false, "true"], [true, null]]);
    // Escape closes the menu alone.
    w.key("Escape", 27);
    expect(document.querySelector(".menu")).toBeNull();
    expect(w.last("closeSettings")).toBeUndefined();
    w.fire(button("Profiles"), "click");
    w.fire(document.querySelectorAll(".menu button")[1]!, "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "include", url: "b", text: "Profile W", on: false });
  });
  it("lists the live folder plugins: turned off, and only an added one removed", () => {
    const plugins = { rows: [{ id: "cra.rss", name: "RSS Feed", version: "1.0.0", own: true, on: true }, { id: "t", name: "Tides", version: "2", own: false, on: true }], adds: true, problems: ["No ZIP"] };
    const tell = w.retell((s) => { const now = page({ sections: [] })(s); return { ...now, settings: { ...now.settings!, plugins } }; });
    const box = document.querySelector<HTMLInputElement>("[aria-label='Enable Tides']")!;
    box.checked = false; w.fire(box, "change");
    expect(w.last("plugins")).toEqual({ do: "plugins", title: "turn", url: "t", on: false });
    expect(document.querySelector("[aria-label='Remove RSS Feed']")).toBeNull();
    w.fire(document.querySelector("[aria-label='Remove Tides']")!, "click");
    expect(w.last("plugins")).toEqual({ do: "plugins", title: "remove", url: "t" });
    w.fire(button("Add Plugin"), "click");
    expect(w.last("plugins")).toEqual({ do: "plugins", title: "add" });
    tell({ ...w.now, settings: { ...w.now.settings!, plugins: { ...plugins, adds: false } } });
    expect(button("Add Plugin")).toBeUndefined();
  });
  it("the sheet picks who gets it", () => {
    const sheet = { id: "b", home: "Default", title: "Share “Buoy” across Profiles", message: "…", profiles: [{ folder: "Default", title: "Personal (set up here)", on: true, off: true }, { folder: "P1", title: "Work", on: true }, { folder: "P2", title: "School", on: false }] };
    w.retell(page({ sections: [], sheet }));
    const boxes = () => [...document.querySelectorAll<HTMLInputElement>(".sheet input")].map((b) => b.checked);
    expect(boxes()).toEqual([true, true, false]);
    w.fire(button("Select All"), "click");
    expect(boxes()).toEqual([true, true, true]);
    w.fire([...document.querySelectorAll(".sheet button")].find((b) => b.textContent === "Share")!, "click");
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "share", url: "b", text: "Default\nP1\nP2" });
    w.fire(button("Select None"), "click");
    expect((button("Share") as HTMLButtonElement).disabled).toBe(true);
    w.key("Escape", 27);
    expect(w.last("extensionList")).toEqual({ do: "extensionList", title: "closeSheet" });
  });
});

describe("A pinned extension's button", () => {
  const w = theWindow();
  it("has its menu, with its own rows and its access to the site", () => {
    const tile = { id: "b", name: "Buoy", pinned: true, ringed: false, menu: [[{ action: "store", title: "Buoy" }], [{ action: "item:slock", title: "Lock", on: true }], [{ action: "", title: "This Can Read and Change Site Data", under: [[{ action: "access:onClick", title: "When You Click the Extension" }]] }]] };
    w.retell((s) => ({ ...s, siteControls: { tiles: [tile], more: [], settings: [], canBoost: false, boosts: [], secure: true } }));
    w.fire(document.querySelector(".tile[aria-label=Buoy]")!, "contextmenu");
    const rows = [...document.querySelectorAll("[role^=menuitem]")];
    expect(rows.map((r) => r.textContent!.replace(/[✓▸›]/g, "").trim())).toEqual(["Buoy", "Lock", "This Can Read and Change Site Data"]);
    w.fire(rows[1]!, "click");
    expect(w.last("extensionAct")).toEqual({ do: "extensionAct", title: "item:slock", url: "b" });
  });
});

describe("An extension's popup and side panel", () => {
  const w = theWindow();
  const panel = { key: "window", name: "Buoy", width: 360, pages: 300 };
  it("a pinned extension says where its button is, then runs", () => {
    w.retell((s) => ({ ...s, panes: undefined, extensionIcons: { b: { symbol: "star" } }, loosePins: [{ id: "b", name: "Buoy", icon: "AAAA", pinned: true, ringed: false, menu: [] }] }));
    expect([!!document.querySelector(".loose svg"), document.querySelector(".loose img")]).toEqual([true, null]);
    w.retell((s) => ({ ...s, extensionIcons: { b: { image: "BBBB" } } }));
    expect(document.querySelector<HTMLImageElement>(".loose img")!.src).toContain("BBBB");
    w.retell((s) => ({ ...s, extensionIcons: undefined }));
    expect(document.querySelector<HTMLImageElement>(".loose img")!.width).toBe(28);
    w.retell((s) => ({ ...s, panes: undefined, loosePins: [{ id: "b", name: "Buoy", pinned: true, ringed: false, menu: [] }] }));
    w.sent.length = 0;
    w.fire(document.querySelector(".loose button")!, "click");
    expect(w.sent.filter((c) => c.do === "popupAt" || c.do === "extensionAct")).toEqual([{ do: "popupAt", at: [[0, 0, 0, 0]] }, { do: "extensionAct", url: "b", title: "run" }]);
  });
  it("the panel is a card beside the page, and closes", () => {
    const tell = w.retell((s) => ({ ...s, sidePanel: panel }));
    const card = document.querySelector<HTMLElement>("aside.panel")!;
    expect(card.getAttribute("aria-label")).toBe("Buoy");
    expect(card.style.width).toBe("360px");
    expect(card.querySelector("header")!.style.height).toBe("36px");
    w.fire(card.querySelector("header button")!, "click");
    expect(w.last("sidePanel")).toEqual({ do: "sidePanel", title: "shut", url: "window" });
    tell({ ...w.now, extensionLook: { headerAbove: true } });
    expect(document.querySelector("aside.panel.above header")!.getAttribute("style")).toContain("40px");
    // No room for the page beside it: it waits for a wider window.
    tell({ ...w.now, sidePanel: { ...panel, pages: 4000 } });
    expect(document.querySelector("aside.panel")).toBeNull();
  });
  it("is as wide as ExtensionSidePanelWidth says", () => {
    expect([panelWidth(360, 1200, 10, 400), panelWidth(900, 1200, 10, 400), panelWidth(500, 800, 10, 400), panelWidth(100, 1200, 10, 400), panelWidth(360, 729, 10, 400)]).toEqual([360, 640, 390, 320, 0]);
  });
});
