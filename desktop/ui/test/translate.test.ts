import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import type { ShellState, TranslatePopover, TranslationSettings } from "../src/host";
import { theWindow } from "./window";

const options: TranslatePopover["options"] = [
  [{ action: "", title: "Choose Another Language", under: [{ action: "to:en", title: "English" }, { action: "to:es", title: "Spanish" }] }, { action: "always", title: "Always Translate German" }, { action: "never", title: "Never Translate German" }, { action: "neverSite", title: "Never Translate This Site" }],
  [{ action: "settings", title: "Language Settings" }],
];

describe("Page translation", () => {
  const w = theWindow();
  const page = () => w.now.spaces.find((s) => s.id === w.now.focusedSpace)!.selectedTab!;
  const offered = (more: object = {}) => (s: ShellState): ShellState => ({ ...s, page: undefined, translate: { page: page(), line: "Translation Available", narrow: "Translate", ...more } });
  const popover = (more: Partial<TranslatePopover> = {}): TranslatePopover => ({ page: page(), field: true, prompt: "Translate this page to French?", button: "Translate", options, ...more });
  const buttons = () => [...document.querySelectorAll("[role=dialog] .buttons button")].map((b) => b.textContent);

  it("is offered under the sidebar's address, which opens the popover", () => {
    const tell = w.retell(offered());
    const line = document.querySelector("[data-address] .line")!;
    expect(line.textContent).toBe("Translation Available");
    w.sent.length = 0;
    w.fire(line, "click");
    // The address itself isn't pressed.
    expect(w.sent.filter((c) => c.do === "translate" || c.do === "address")).toEqual([{ do: "translate", title: "open", id: page(), on: true }]);
    tell({ ...w.now, sidebarWidth: 150 });
    expect(document.querySelector("[data-address] .line")!.textContent).toBe("Translate");
    tell({ ...w.now, translate: undefined });
    expect(document.querySelector("[data-address] .line")).toBeNull();
  });

  it("asks in the popover, whose Options has the languages", () => {
    const tell = w.retell(offered({ popover: popover() }));
    expect(document.querySelector("[role=dialog] p")!.textContent).toBe("Translate this page to French?");
    expect(buttons()).toEqual(["Options", "Translate"]);
    w.fire(document.querySelector("[role=dialog] .main")!, "click");
    expect(w.last("translate")).toEqual({ do: "translate", title: "press", id: page() });
    w.fire(document.querySelector("[role=dialog] [aria-haspopup]")!, "click");
    expect(w.items(document.querySelector(".menu")!)).toEqual(["Choose Another Language ▸", "Always Translate German", "Never Translate German", "Never Translate This Site", "—", "Language Settings"]);
    w.choose("Never Translate This Site");
    expect(w.last("translate")).toEqual({ do: "translate", title: "neverSite", id: page() });
    tell({ ...w.now, translate: { ...w.now.translate, translated: true, line: "Translated", popover: popover({ prompt: "Translated from German.", button: "Use Original" }) } });
    expect(buttons()).toEqual(["Options", "Use Original"]);
    w.key("Escape", 27);
    expect(w.last("translate")).toEqual({ do: "translate", title: "close", id: page() });
  });

  it("says what a download is before it, and how far it is", () => {
    const tell = w.retell(offered({ popover: popover({ prompt: "Download German, French?", detail: "50 MB from Mozilla, once.", button: "Download", options: [], asks: true }) }));
    expect(buttons()).toEqual(["Cancel", "Download"]);
    expect(document.querySelector("[role=dialog] small")!.textContent).toBe("50 MB from Mozilla, once.");
    tell({ ...w.now, translate: { popover: popover({ prompt: "Downloading languages…", detail: "12 MB of 50 MB", button: "", options: [], asks: true, progress: 0.24 }) } });
    expect(document.querySelector("progress")!.value).toBeCloseTo(0.24);
    expect(buttons()).toEqual(["Cancel"]);
    w.fire(document.querySelector("[role=dialog] .buttons button")!, "click");
    expect(w.last("translate")).toEqual({ do: "translate", title: "cancel", id: page() });
  });

  it("shows a selection's translation, which Copy takes", () => {
    const at = { page: page(), x: 200, y: 100, side: "below" as const };
    const tell = w.retell((s) => ({ ...s, translate: { selection: { ...at, note: "Translating…" } } }));
    const copy = () => document.querySelector<HTMLButtonElement>("[aria-label=Translation] button")!;
    expect(document.querySelector("[aria-label=Translation] p")!.textContent).toBe("Translating…");
    expect(copy().disabled).toBe(true);
    tell({ ...w.now, translate: { selection: { ...at, text: "Good day\n<b>" } } });
    expect(document.querySelector("[aria-label=Translation] p")!.textContent).toBe("Good day\n<b>");
    w.fire(copy(), "click");
    expect(w.last("translate")).toEqual({ do: "translate", title: "selection:copy" });
    tell({ ...w.now, translate: { selection: { ...at, asks: "Download German, French?", note: "50 MB" } } });
    w.fire(copy(), "click");
    expect(w.last("translate")).toEqual({ do: "translate", title: "selection:download" });
    w.fire(document.querySelector(".veil:has([aria-label=Translation])")!, "wheel");
    expect(w.last("translate")).toEqual({ do: "translate", title: "selection:close" });
  });

  it("lists the languages in Settings", () => {
    const translation: TranslationSettings = { installed: [{ id: "de", title: "German", detail: "25 MB" }], always: [{ id: "de", title: "German" }], never: [], sites: [{ id: "a.test", title: "a.test" }], languages: [{ id: "de", title: "German" }, { id: "es", title: "Spanish" }], note: "On this computer." };
    w.retell((s) => ({ ...s, settings: { page: "privacy", tab: "privacy", tabs: [{ id: "privacy", title: "Privacy", first: "privacy", pages: [] }], sections: [], translation } as unknown as ShellState["settings"] }));
    const group = (name: string) => document.querySelector(`[role=group][aria-label="${name}"]`)!;
    expect(group("On this computer").querySelector(".row")!.textContent).toContain("German25 MB");
    w.fire(group("On this computer").querySelector("button")!, "click");
    expect(w.last("translate")).toEqual({ do: "translate", title: "list:remove", text: "de" });
    const add = group("Always translate").querySelector("select")!;
    expect([...add.options].map((o) => o.text)).toEqual(["Add a Language…", "Spanish"]);
    add.value = "es";
    add.dispatchEvent(new Event("change", { bubbles: true }));
    flushSync();
    expect(w.last("translate")).toEqual({ do: "translate", title: "list:always", text: "es", on: true });
    w.fire(group("Sites never translated").querySelector("button")!, "click");
    expect(w.last("translate")).toEqual({ do: "translate", title: "list:site", text: "a.test", on: false });
    w.key("Escape", 27);
    expect(w.last("translate")).toEqual({ do: "translate", title: "list:close" });
  });
});
