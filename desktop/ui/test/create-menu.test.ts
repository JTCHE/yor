import { flushSync } from "svelte";
import { describe, expect, it } from "vitest";
import { arm, badges, marks } from "../src/CreateMark.svelte";
import { hung, lines, size, tops, written } from "../src/CreateMenu.svelte";
import { go, grow, menuEase } from "../src/motion";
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
  it("writes Shift and = as the + they make, and takes no more room than its rows need", () => {
    expect(source).toContain('replacingOccurrences(of: "⇧=", with: "+")');
    expect([written("Ctrl+Alt+Shift+="), written("Ctrl+Alt+Shift+E"), written("Ctrl+=")]).toEqual(["Ctrl+Alt++", "Ctrl+Alt+Shift+E", "Ctrl+="]);
    w.retell((s) => ({ ...s, tipKeys: { addSplitView: "Ctrl+Shift+=" } }));
    expect([open().style.width, rows()[4]!.querySelector("kbd")!.textContent]).toEqual(["210px", "Ctrl++"]);
  });
  it("draws its three pluses in one size, New Tab's, each where the Mac's badge is", () => {
    // `mark`, in AppKit's coordinates: y goes up.
    const badge = (of: string) => { const [x, y, side] = [...new RegExp(`case \\.${of}:[^]*?mark = NSRect\\(x: ([\\d.]+), y: ([\\d.]+), width: ([\\d.]+)`).exec(source)!].slice(1).map(Number); return [x! + side! / 2, 24 - y! - side! / 2]; };
    expect([badges.space, badges.split, badges.tab]).toEqual([badge("space"), badge("split"), [12, 12]]);
    for (const name of ["space", "split", "tab"] as const) expect(marks[name].at(-1)).toMatch(new RegExp(`^M\\S+ \\S+h${2 * arm}M\\S+ \\S+v${2 * arm}$`));
    // Arc's plus is cut to a 9 px square.
    expect(2 * arm + 1.8).toBeLessThanOrEqual(9);
  });
  it("has the shadow of a window that hasn't the keys [DrawnShadowLook.inactive]", () => {
    const [, blur, drop, opacity, ring] = /static let inactive = DrawnShadowLook\(blur: ([\d.]+), drop: ([\d.]+), opacity: ([\d.]+), ringOpacity: ([\d.]+)/.exec(core("WindowShadow"))!;
    expect(css("CreateMenu.svelte", ".menu")).toContain(`drop-shadow(0 ${drop}px ${Number(blur) / 2}px rgb(0 0 0 / ${opacity}))`);
    expect(css("CreateMenu.svelte", ".menu")).toContain(`--ring: rgb(0 0 0 / ${ring})`);
    // One pixel of a sharp screen.
    expect(css("CreateMenu.svelte", ".card")).toContain("0 0 0 0.5px var(--ring)");
  });
  it("comes and goes as ArcMenu, easing out both ways", () => {
    window.matchMedia = () => ({ matches: false }) as MediaQueryList;
    const [comes, goes] = [grow, go].map((f) => f(document.body));
    expect([comes!.duration, goes!.duration]).toEqual([100, 70]);
    // Svelte gives a way out 1 less the eased time: most of the way is behind it at the middle.
    const left = 1 - goes!.easing!(0.5);
    expect(left).toBeCloseTo(1 - menuEase(0.5), 5);
    expect(left).toBeLessThan(0.2);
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
