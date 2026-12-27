import { describe, expect, it } from "vitest";
import { createMenu, spaceMenu, type MenuItem } from "../src/menus";
import { inSpace, theWindow } from "./window";

describe("a space locked on a Mac", () => {
  const w = theWindow();
  const lock = () => w.retell((s) => ({ ...inSpace(s, { locked: true, selectedTab: undefined, favorites: [], favoritesCard: undefined, pinned: [], today: [] }), home: undefined, panes: undefined }));

  it("has a lock and Unlock where its tabs and its page were", () => {
    lock();
    const space = w.now.spaces[0]!, places = [...document.querySelectorAll(`[data-locked="${space.id}"]`)];
    expect(places.map((e) => !!e.closest("aside"))).toEqual([true, false]);
    expect(document.querySelector("aside nav[data-space]")).toBeNull();
    expect(places[1]!.querySelector("h2")!.textContent).toBe(`“${space.title}” is locked`);
    for (const place of places) {
      const button = place.querySelector("button")!;
      expect([button.textContent, button.getAttribute("aria-label")]).toEqual(["Unlock", `Unlock “${space.title}”`]);
      w.sent.length = 0;
      w.fire(button, "click");
      expect(w.last("act")).toEqual({ do: "act", id: space.id, title: "header.unlock" });
    }
  });

  it("has its lock in a Little Window that came from it, where the desktop couldn't hide one", () => {
    const little = { url: "", card: false, insecure: false, space: "Space", chevron: false, tones: { light: false }, extensions: [], extensionsOpen: false };
    w.retell((s) => ({ ...inSpace(s, { locked: true, selectedTab: undefined, favorites: [], pinned: [], today: [] }), standalone: true, home: undefined, panes: undefined, little }) as unknown as typeof s);
    const place = document.querySelector(".little main [data-locked]")!;
    expect(place.querySelector("h2")!.textContent).toBe(`“${w.now.spaces[0]!.title}” is locked`);
    w.sent.length = 0;
    w.fire(place.querySelector("button")!, "click");
    expect(w.last("act")).toEqual({ do: "act", id: w.now.spaces[0]!.id, title: "header.unlock" });
    w.retell((s) => ({ ...inSpace(s, { locked: undefined }), little }) as unknown as typeof s);
    expect(document.querySelector("[data-locked]")).toBeNull();
  });

  it("has the lock's rows in its menu, and takes nothing new", () => {
    const base = w.now, space = { ...base.spaces[0]!, menu: { ...base.spaces[0]!.menu!, header: [["rename"], ["unlock", "removeLock"]] } };
    const titles = (locked: boolean, header = space.menu.header) => spaceMenu({ ...space, locked, menu: { ...space.menu, header } }, base).filter((m): m is MenuItem & object => typeof m !== "string").map((m) => (m as { title: string }).title);
    expect(titles(true)).toEqual(["Rename Space…", "Unlock Space…", "Remove Space Lock…"]);
    expect(titles(false, [["lockNow", "removeLock"]])).toEqual(["Lock Space Now", "Remove Space Lock"]);
    expect(createMenu({ ...space, locked: true }, base).filter((m) => m.off).map((m) => m.id)).toEqual(expect.arrayContaining(["newFolder", "newEasel"]));
  });
});
