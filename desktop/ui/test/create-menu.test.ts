import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import { hung, lines, size, tops } from "../src/CreateMenu.svelte";
import { core, css, mac, number } from "./mac";
import { theWindow } from "./window";

describe("the + menu [SidebarCreationMenu]", () => {
  const w = theWindow();
  const source = mac("Sidebar/SidebarCreationMenu"), layout = core("SidebarCreationMenuLayout");
  const plus = () => document.querySelector<HTMLElement>("button[aria-label=Create]")!;
  const open = () => { plus().click(); flushSync(); return document.querySelector<HTMLElement>(".create")!; };
  const rows = () => [...document.querySelectorAll<HTMLButtonElement>(".create button")];
  const name = (b?: Element | null) => b?.querySelector(".name")!.textContent;

  it("is as big as the Mac's, its rows and lines where they are", () => {
    expect(source).toContain(`width: ${size[0]}, height: ${size[1]}`);
    expect(source).toContain(`rowOrigins: [CGFloat] = [${tops.join(", ")}]`);
    expect(source).toContain(`for y: CGFloat in [${lines.join(", ")}]`);
    expect(css("CreateMenu.svelte", "button")).toMatch(/left: 8px; right: 8px; .*height: 40px; .*border-radius: 7px/);
    expect(css("CreateMenu.svelte", ".card")).toContain("border-radius: 12px");
  });
  it("hangs over the +, inside the window, its tail on it", () => {
    const centre = number(layout, "buttonCentre"), tail = number(layout, "tailOffset"), gap = number(layout, "tipGap"), inset = number(layout, "windowInset");
    expect(hung(240, 700, 1200)).toEqual({ x: 240 - centre, y: 700 - gap - 296, tail: centre - tail });
    expect(hung(100, 700, 1200)).toEqual({ x: inset, y: 394, tail: 100 - inset - tail });
    expect(hung(1190, 700, 1200)).toEqual({ x: 1200 - 210 - inset, y: 394, tail: 210 - number(layout, "arrowMargin") });
  });
  it("has the Mac's six rows in its order, in the space's colours, with their keys", () => {
    const menu = { fill: "rgb(1 1 1)", hover: "rgb(2 2 2)", separator: "rgb(3 3 3)", shortcut: "rgb(4 4 4)", disabled: "rgb(5 5 5)", ink: "rgb(6 6 6)" };
    w.retell((s) => ({ ...s, tipKeys: { newTab: "Ctrl+T" }, spaces: s.spaces.map((p) => ({ ...p, palette: { ...p.palette, menu } })) }));
    const drawn = open();
    expect(rows().map(name)).toEqual(["New Space", "New Folder", "New Easel", "New Boost", "New Split", "New Tab"]);
    expect(rows().at(-1)!.querySelector("kbd")!.textContent).toBe("Ctrl+T");
    expect(["--fill", "--over", "--line", "--keys", "--off", "--ink"].map((n) => drawn.style.getPropertyValue(n))).toEqual(Object.values(menu));
  });
  it("opens with New Tab picked, the arrows step past what is dimmed, and Return does it", () => {
    w.retell((s) => ({ ...s, splitFull: true }));
    const menu = open(), press = (key: string) => w.key(key, 0, {}, menu), picked = () => name(document.querySelector(".create .picked"));
    expect([picked(), rows()[4]!.disabled]).toEqual(["New Tab", true]);
    press("ArrowUp");
    expect(picked()).toBe("New Boost");
    press("ArrowDown"); press("ArrowDown");
    expect(picked()).toBe("New Space");
    press("Enter");
    expect(w.last("perform")).toEqual({ do: "perform", title: "newSpace" });
  });
  it("turns its + while it is open", () => {
    w.retell((s) => s);
    const menu = open();
    expect(plus().classList.contains("making")).toBe(true);
    expect(w.last("overlay")).toEqual({ do: "overlay", on: true });
    w.key("Escape", 27, {}, menu);
    expect(plus().classList.contains("making")).toBe(false);
    expect(w.sent.filter((c) => c.do === "perform")).toEqual([]);
  });
});

it("is as wide as its longest name and keys, its tail still on the +", () => {
  expect(hung(270, 700, 1200)).toMatchObject({ x: 76 });
  const wide = hung(270, 700, 1200, 260);
  expect([wide.x, wide.x + wide.tail]).toEqual([26, 266.5]);
});
