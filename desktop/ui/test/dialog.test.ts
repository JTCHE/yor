// The sheet that asks before tabs move to another profile (ProfileMoveDialog).
import { expect, it } from "vitest";
import { theWindow } from "./window";

const w = theWindow();
it("has the space's name in bold, and keeps from asking again", () => {
  w.retell((s) => ({ ...s, dialog: { title: "Move tab to Work?", message: "Work is using a different Profile.\n\nWork", lines: [], icon: "mark", requiresInput: false, held: false, spacing: [38.5, 16, 18, 38], width: 450, outset: 10.5,
    suppression: "Don’t ask again", strong: "Work", buttons: [{ n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Move it", key: "↩", style: "accent", leading: false }] } }));
  const card = document.querySelector("[role=alertdialog]")!;
  expect([card.querySelector("h2")!.textContent, card.querySelector("h2 strong")!.textContent, card.querySelectorAll("p strong").length]).toEqual(["Move tab to Work?", "Work", 1]);
  w.fire(card.querySelector("[type=checkbox]")!, "click");
  w.fire(card.querySelector(".accent")!, "click");
  expect(w.last("dialog")).toEqual({ do: "dialog", n: 0, on: true });
});
