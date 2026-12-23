import { describe, expect, it } from "vitest";
import { bannerOf, tier } from "../src/agentPages.svelte";
import type { AgentsState, SettingsState, ShellState } from "../src/host";
import { theWindow } from "./window";

const none: AgentsState = { pills: [], cursors: [], faces: [], spaces: [], cards: [] };
const open = (s: ShellState) => s.spaces.find((x) => x.id === s.focusedSpace)!;

describe("Agents", () => {
  const w = theWindow();
  const one = <T extends HTMLElement>(selector: string) => document.querySelector<T>(selector)!;
  const press = (selector: string) => { w.fire(one(selector), "click"); return w.last("agents"); };

  it("have a pill over the page that says what they do, and is taken over from", () => {
    const pill = { text: "Claude Code is clicking “Compare”", face: false, title: "Take Over", keys: ["Ctrl", "."] };
    const tell = w.retell((s) => ({ ...s, agents: { ...none, pills: [pill] } }));
    expect(one(".pill .words").textContent).toBe(pill.text);
    expect([...document.querySelectorAll(".pill kbd")].map((k) => k.textContent)).toEqual(["Ctrl", "."]);
    expect(press(".pill .take")).toEqual({ do: "agents", title: "takeOver" });
    expect(press(".pill .hide")).toEqual({ do: "agents", title: "hide" });
    w.fire(one(".pill"), "pointerenter");
    expect(w.last("agents")).toEqual({ do: "agents", title: "hover", on: true });
    // Its tab isn't the one looked at: only the face, with nothing to read.
    tell({ ...w.now, agents: { ...none, pills: [{ ...pill, face: true }] } });
    expect(one(".pill .take")).toBeNull();
    expect(press(".pill .opens")).toEqual({ do: "agents", title: "open" });
  });

  it("have a pill for a page of its own, and its buttons say which", () => {
    const page = open(w.now).selectedTab!;
    w.retell((s) => ({ ...s, agents: { ...none, pills: [{ page, text: "Codex is typing", face: false, title: "Take Over", keys: [] }] } }));
    expect(press(".pill .take")).toEqual({ do: "agents", title: "takeOver", id: page });
  });

  it("draw their cursor where they point, by the page's zoom, and nothing of it takes the pointer", () => {
    const page = open(w.now).selectedTab!, cursor = { page, x: 100, y: 40, zoom: 1.5, ms: 300, look: [1, 0], scrolls: 0, presses: 0, turn: 1 };
    const tell = w.retell((s) => ({ ...s, agents: { ...none, cursors: [cursor], glow: { page, steps: 1 } } }));
    expect(one(".cursor").style.translate).toBe("150px 60px");
    expect(one(".cursor").style.transitionDuration).toBe("300ms");
    expect(one(".ripple")).toBeNull();
    tell({ ...w.now, agents: { ...none, cursors: [{ ...cursor, presses: 1 }] } });
    expect(one(".ripple")).not.toBeNull();
    expect(one(".glow")).toBeNull();
    // Each tells the engine of a place with no size.
    expect(w.last("notice")).toBeDefined();
  });

  it("mark the tab's row, a favorite and a space", () => {
    const space = open(w.now), row = space.today[0]!, favorite = space.favorites[0]!;
    const tell = w.retell((s) => ({ ...s, agents: { ...none, faces: [row.id, favorite.id], mark: "glow", spaces: [{ id: space.id, tip: "Codex is working in 1 tab in Studio" }] } }));
    expect(w.row(row.title).querySelector('[aria-label="Agent working"]')).not.toBeNull();
    expect(w.row(row.title).classList.contains("agent-glow")).toBe(true);
    expect(one(`[data-tile="${favorite.id}"] .agent`)).not.toBeNull();
    expect(one(`[data-icon="dock ${space.id}"] .agent`).getAttribute("aria-label")).toBe("Codex is working in 1 tab in Studio");
    tell({ ...w.now, agents: undefined });
    expect(document.querySelectorAll(".agent, .agent-glow")).toHaveLength(0);
  });

  it("have cards in the sidebar for what isn't on screen", () => {
    w.retell((s) => ({ ...s, agents: { ...none, cards: [{ tab: "a", text: "Codex is typing", click: "open" }, { tab: "b", text: "Codex is saving a PDF", click: "takeOver" }] } }));
    const cards = [...document.querySelectorAll<HTMLElement>(".cards button")];
    w.fire(cards[0]!, "click");
    expect(w.last("agents")).toEqual({ do: "agents", title: "card", id: "a" });
    w.fire(cards[1]!, "click");
    const over = [...document.querySelectorAll<HTMLElement>("[role=menuitem]")].find((i) => i.textContent?.includes("Take Over"))!;
    w.fire(over, "click");
    expect(w.last("agents")).toEqual({ do: "agents", title: "cardTakeOver", id: "b" });
  });

  it("say above a page that its headers are changed", () => {
    expect([bannerOf(), bannerOf({ small: false }), bannerOf({ small: true })]).toEqual([0, 34, 6]);
    expect([420, 419, 260, 259].map(tier)).toEqual([0, 1, 1, 2]);
    const page = open(w.now).selectedTab!, line = { page, texts: ["Headers modified on this tab: X-A · Codex", "Headers: X-A · Codex", "X-A"], tip: "Status", paused: false, conflict: false, small: false };
    const tell = w.retell((s) => ({ ...s, headers: [line] }));
    expect(one("main").style.marginTop).toContain("34px");
    const button = (name: string) => [...document.querySelectorAll<HTMLElement>(".line button")].find((b) => (b.getAttribute("aria-label") ?? b.textContent) === name)!;
    for (const [name, title] of [["Abort", "headersAbort"], ["Dismiss", "headersDismiss"]] as const) {
      w.fire(button(name), "click");
      expect(w.last("agents")).toEqual({ do: "agents", title, id: page });
    }
    tell({ ...w.now, headers: [{ ...line, small: true }] });
    expect(one("main").style.marginTop).toContain("6px");
    expect(press(".strip")).toEqual({ do: "agents", title: "headersExpand", id: page });
  });

  it("have their page in Settings", () => {
    const tile = { id: "codex", name: "Codex", state: "absent", installed: true, word: "Add", tip: "Add it", popular: true } as const;
    const agents = { on: false, line: "Pick your agent below.", names: ["Codex"], more: 2, allProfiles: true, profiles: [{ name: "Default", on: true, colours: [] }, { id: "p", name: "Work", on: true, colours: [] }], profilesLine: "All profiles",
      tiles: [tile, { ...tile, id: "cursor", name: "Cursor", state: "current", word: "Added" }, { ...tile, id: "gemini-cli", name: "Gemini CLI", popular: false }, { ...tile, id: "vscode", name: "VS Code", installed: false }],
      failed: false, command: { name: "yor", word: "Install", current: false, failed: false }, answered: [{ id: "codex|path:/a", title: "Codex", detail: "Allowed · /a", path: true }], answeredNote: "Note" };
    const settings = { page: "agents", tab: "ai", tabs: [{ id: "ai", title: "AI", first: "agents", pages: [{ id: "agents", title: "Agents" }] }],
      sections: [{ title: "What agents may do", rows: [{ id: "agentScripts", title: "Let agents run JavaScript in pages", detail: "", value: "off" }] }], agents } as unknown as SettingsState;
    w.retell((s) => ({ ...s, settings }));
    const named = (name: string) => [...document.querySelectorAll<HTMLElement>("[role=dialog] button")].find((b) => (b.getAttribute("aria-label") ?? b.textContent)!.trim() === name)!;
    const click = (name: string) => { w.fire(named(name), "click"); return w.last("agents"); };
    expect(click("Codex: Add")).toEqual({ do: "agents", title: "connect", name: "codex" });
    expect(click("Remove")).toEqual({ do: "agents", title: "disconnect", name: "cursor" });
    expect((named("VS Code: Add") as HTMLButtonElement).disabled).toBe(true);
    expect(click("Copy MCP Configuration")).toEqual({ do: "agents", title: "copyConfiguration" });
    expect(click("Install")).toEqual({ do: "agents", title: "installCommand" });
    expect(click("Work")).toEqual({ do: "agents", title: "profile", id: "p" });
    expect(click("Default")).toEqual({ do: "agents", title: "profile" });
    expect(click("Forget")).toEqual({ do: "agents", title: "forget", name: "codex|path:/a" });
    const on = one<HTMLInputElement>("[role=dialog] .status input");
    on.checked = true;
    w.fire(on, "change");
    expect(w.last("agents")).toEqual({ do: "agents", title: "allow", on: true });
    expect(document.querySelector("[role=dialog] [data-row=agentScripts]")).not.toBeNull();
  });
});
