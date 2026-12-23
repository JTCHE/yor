// The icon picker's emoji, by EmojiCatalogTests' own cases (upstream's #2320), and the strip of skin tones.
import { expect, it } from "vitest";
import { all, isShown, search, tones } from "../src/emoji";
import { theWindow } from "./window";

const w = theWindow();
const found = (q: string) => search(q).map(([e]) => e), entry = (e: string) => all.find((x) => x[0] === e)!;

it("finds an emoji by what people call it, whatever the case and the accents", () => {
  for (const [q, e] of [["scared", "😨"], ["fearful", "😨"], ["office", "💼"], ["home", "🏠"], ["kitty", "🐱"], ["doctor", "👩‍⚕️"], ["DENMARK", "🇩🇰"], ["atm", "🏧"], ["pinata", "🪅"], ["piñata", "🪅"], ["sao tome", "🇸🇹"], ["scar", "😨"], ["scared face", "😨"]] as const)
    expect(found(q), q).toContain(e);
  expect(found("  SCARED\n")).toEqual(found("scared"));
  expect(found("cared")).not.toContain("😨");
  expect([found("scared briefcase"), found("zzzz"), found(" \n")]).toEqual([[], [], []]);
  const house = search("house").map(([, name]) => name.includes("house"));
  expect([house[0], house.at(-1), house.lastIndexOf(true) < house.indexOf(false)]).toEqual([true, false, true]); // names first
});
it("gives a person or a hand five tones", () => {
  expect(tones(entry("👍"))).toEqual(["👍", "👍🏻", "👍🏼", "👍🏽", "👍🏾", "👍🏿"]);
  expect(tones(entry("☝️"))).toEqual(["☝️", "☝🏻", "☝🏼", "☝🏽", "☝🏾", "☝🏿"]);
  expect(tones(entry("👩‍⚕️"))[3]).toBe("👩🏽‍⚕️");
  expect(tones(entry("🤝"))[1]).toBe("🤝🏻");
  expect(tones(entry("🧑‍🤝‍🧑"))[5]).toBe("🧑🏿‍🤝‍🧑🏿");
  for (const one of ["🏠", "😨", "👨‍👩‍👦", "🤼", "🇩🇰"]) expect(tones(entry(one))).toEqual([]);
  expect(all.filter((e) => isShown(e, "👍🏽")).map(([e]) => e)).toEqual(["👍"]);
  expect(all.filter((e) => isShown(e, "")).length).toBe(0);
});
it("a click on 👍 opens its tones under it, Esc closes them alone, and a click on one picks it", () => {
  const strip = () => [...document.querySelectorAll<HTMLElement>(".tones button")], cell = (e: string) => document.querySelector<HTMLElement>(`[data-emoji="${e}"]`)!;
  const open = () => { w.fire(document.querySelector("h1")!, "contextmenu"); w.choose("Change Space Icon…"); };
  open();
  w.fire(cell("👍"), "click");
  expect(strip().map((e) => e.textContent)).toEqual(["👍", "👍🏻", "👍🏼", "👍🏽", "👍🏾", "👍🏿"]);
  w.key("Escape", 27);
  expect([strip().length, !!document.querySelector(".grid.emoji")]).toEqual([0, true]);
  w.fire(cell("👍"), "click");
  w.fire(strip()[3]!, "click");
  expect(document.querySelector(".grid.emoji")).toBeNull();
  expect(document.querySelector("h1 .emoji")!.textContent).toBe("👍🏽");
  open();
  expect(document.querySelector(".grid .current")!.textContent).toBe("👍"); // marked, whatever its tone
  w.fire(cell("🏠"), "click");
  expect(document.querySelector("h1 .emoji")!.textContent).toBe("🏠");
});
