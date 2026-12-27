// The sidebar's rows measure and move as the Mac's do.
import { describe, expect, it, vi } from "vitest";
import { sidebarCurve, sidebarMs } from "../src/motion";
import { core, css, mac, number } from "./mac";
import { inSpace, row, theWindow } from "./window";

const rows = mac("Sidebar/List/SidebarRowViews"), list = mac("Sidebar/List/SpaceListView"), column = mac("Sidebar/List/SpaceColumnView");

describe("the sidebar's motion", () => {
  it("hides and comes back in the Mac's time, on its curve", () => {
    const swift = core("SidebarMotion");
    expect(sidebarMs).toBe(number(swift, "duration") * 1000);
    expect(/static let curve: .* = \((.*)\)/.exec(swift)![1]!.split(", ").map(Number)).toEqual([...sidebarCurve]);
  });
  it("lights a row at once, and its buttons in a tenth of a second", () => {
    expect(css("TabRow.svelte", ".row")).not.toContain("background 0");
    expect(css("Sidebar.svelte", ".new")).not.toMatch(/transition:[^;]*background/);
    expect(css("Sidebar.svelte", "h1")).not.toContain("transition");
    expect(css("TabRow.svelte", ".sound, .close")).toContain(`--hoverFade: ${number(core("SidebarHoverTiming"), "tabRowButton")}s`);
  });
});

describe("a tab's row", () => {
  const w = theWindow();
  const show = (...today: ReturnType<typeof row>[]) => w.retell((s) => inSpace(s, { selectedTab: "x", pinned: [], today: [row("x", "Open"), ...today] }));
  it("lifts the open one on a light theme, as the Mac's shadow does", () => {
    const swift = core("SidebarRowShadow"), lift = css("Sidebar.svelte", "section");
    expect(lift).toContain(`--lift: 0 ${number(swift, "drop")}px ${2 * number(swift, "sigma")}px light-dark(rgb(0 0 0 / ${number(swift, "opacity")}), transparent)`);
    expect(css("TabRow.svelte", ".lit")).toContain("var(--lit, var(--lift))");
    w.retell((s) => inSpace(s, { selectedTab: "x", today: [row("s", "2 Tabs", { folder: false, children: [row("x", "X"), row("y", "Y")], split: { vertical: false, named: false, full: false } })] }));
    expect(document.querySelector("nav .split.selected > .lit")).not.toBeNull();
  });
  it("has a dot where its button shows when it is unread, not a bold name", () => {
    show(row("a", "News", { unread: true }), row("b", "Read"));
    expect(w.row("News").querySelector(".dot")).not.toBeNull();
    expect(w.row("Read").querySelector(".dot")).toBeNull();
    expect(css("TabRow.svelte", ".dot")).toContain("width: 6px; height: 6px; margin-right: 15px");
    expect(css("TabRow.svelte", ".dot")).toContain("opacity: 0.55");
    expect(css("TabRow.svelte", ".unread")).toBe("");
  });
  it("has no dot while it is the open one", () => {
    w.retell((s) => inSpace(s, { selectedTab: "a", today: [row("a", "News", { unread: true })] }));
    expect(w.row("News").querySelector(".dot")).toBeNull();
  });
  it("has its speaker between its icon and its name", () => {
    show(row("a", "Song", { audible: true }), row("b", "Quiet"));
    const speaker = w.row("Song").querySelector<HTMLElement>(".sound")!;
    // The name starts 10 after the icon; the glyph is 17.5 in a button of 24, and the name 8 after it.
    expect(speaker.style.left).toBe("calc(var(--rowLeading) + var(--favicon) + 6.75px)");
    expect(number(rows, "soundGlyphWidth")).toBe(17.5);
    expect(css("TabRow.svelte", ".lines.sounds")).toBe("margin-left: 25.5px;");
    expect(w.row("Quiet").querySelector(".sound, .sounds")).toBeNull();
    w.fire(speaker, "click");
    expect(w.last("act")).toEqual({ do: "act", id: "a", title: "mute" });
  });
  it("ends its name and its buttons where the Mac does", () => {
    const swift = core("TabRowTrailing"), at = (name: string) => number(swift, name);
    expect(css("TabRow.svelte", ".open")).toContain(`padding: 0 ${at("restingTail")}px 0 var(--rowLeading)`);
    expect(css("TabRow.svelte", ".row:hover > .open, .trails > .open, .row:has(> .close:focus-visible) > .open")).toBe(`padding-right: ${at("nameGap")}px;`);
    expect(css("TabRow.svelte", ".sound, .close")).toContain(`width: 24px; height: 24px; margin-right: ${at("endInset")}px; border-radius: 7px`);
  });
  it("keeps its Peek's icon in place under the pointer: its close button, dot and face are before it (#944)", () => {
    const swift = core("TabRowTrailing"), at = (name: string) => number(swift, name), px = (n: number) => `margin-right: ${n}px;`;
    show(row("a", "One", { unread: true, peek: "https://b.example/" }), row("b", "Two"));
    const last = [...w.row("One").children].filter((e) => e.matches(".dot, .close, .peek")).map((e) => e.classList[0]);
    expect(last).toEqual(["dot", "close", "peek"]);
    expect([w.row("One").classList.contains("peeks"), w.row("Two").classList.contains("peeks")]).toEqual([true, false]);
    // Its 16 is in the middle of a slot of 24, in every state of the row.
    const slack = (24 - 16) / 2;
    expect(css("TabRow.svelte", ".peek")).toContain(`width: 24px; ${px(at("endInset"))}`);
    expect(css("TabRow.svelte", ".row:hover .peek")).toBe("");
    expect(css("TabRow.svelte", ".peeks > .close")).toBe(px(at("peekGap") - slack));
    expect(css("TabRow.svelte", ".peeks > .dot")).toBe(px((24 - 6) / 2 + at("peekGap") - slack));
    expect(css("TabRow.svelte", ".peeks > .agent")).toBe(px(at("controlGap")));
    expect(css("TabRow.svelte", ".agent:has(+ .dot)")).toBe(px(at("controlGap") + slack));
    // The name ends as far from the first of them.
    expect(css("TabRow.svelte", ".peeks:not(:hover, .trails) > .open, .peeks.over > .open")).toBe(`padding-right: ${at("nameGap") - slack}px;`);
    w.retell((s) => ({ ...inSpace(s, { selectedTab: "x", today: [row("x", "Open"), row("a", "One", { peek: "https://b.example/" })] }), renaming: "a" }));
    expect(document.querySelector("[data-row=a] .peek"), "none beside the name's field").toBeNull();
  });
  it("draws the close button's strokes, not a small cross", () => {
    show(row("a", "One"));
    const mark = w.row("One").querySelector(".close svg")!;
    expect(mark.getAttribute("stroke-width")).toBe("2");
    expect(mark.querySelector("path")!.getAttribute("d")).toBe("M-4.25-4.25 4.25 4.25M4.25-4.25-4.25 4.25");
  });
  it("cuts a long name with an ellipsis", () => {
    for (const file of ["TabRow.svelte", "SplitRow.svelte"]) {
      expect(css(file, ".title")).toContain("text-overflow: ellipsis");
      expect(css(file, ".title")).not.toContain("mask");
    }
  });
  it("starts its fill after its indent in a folder", () => {
    show(row("f", "Folder", { children: [row("a", "Inside"), row("s", "Two", { folder: false, children: [row("p", "P"), row("q", "Q")], split: { vertical: false, named: true, full: false } })] }));
    expect(w.row("Inside").style.marginLeft).toBe("calc(1 * var(--indent))");
    expect(w.row("Two").style.marginLeft).toBe("calc(1 * var(--indent))");
    expect(w.row("Folder").style.marginLeft).toBe("");
  });
  it("has a folder's name in medium, 11 from its glyph, and its count 8 from the end", () => {
    expect(css("TabRow.svelte", ".folder > .open")).toBe("gap: 11px; padding-right: 19px; font-weight: 500;");
    expect(css("TabRow.svelte", ".tabs")).toContain("margin-right: 8px");
  });
});

describe("a pinned tab away from its page", () => {
  const w = theWindow();
  const show = (more = {}) => w.retell((s) => inSpace(s, { selectedTab: "x", pinned: [row("p", "Mail", { away: true, home: "https://home.example/", ...more })], today: [row("x", "Open")] }));
  const point = (clientX: number, more = {}) => w.fire(w.row("Mail"), "pointermove", { clientX, ...more });
  const under = () => w.row("Mail").querySelector("small")?.textContent;
  it("has a slash after its icon, and only there", () => {
    show();
    expect(w.row("Mail").querySelector(".slash")).not.toBeNull();
    expect(w.row("Open").querySelector(".slash")).toBeNull();
    show({ away: false });
    expect(w.row("Mail").querySelector(".slash")).toBeNull();
  });
  it("offers its page under the pointer on its icon, and Ctrl a tab of its own", () => {
    show();
    point(60);
    expect(under()).toBeUndefined();
    point(20);
    expect(under()).toBe("Back to Pinned URL");
    expect(w.row("Mail").classList.contains("over")).toBe(true);
    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Control", ctrlKey: true }));
    point(20, { ctrlKey: true });
    expect(under()).toBe("Separate From Pinned Tab");
  });
  it("goes back with a click on its icon, and a second one does nothing", () => {
    show();
    point(20);
    w.fire(w.face("Mail"), "click", { detail: 1 });
    expect(w.last("act")).toEqual({ do: "act", id: "p", title: "backToPinned" });
    const sent = w.sent.length;
    w.fire(w.face("Mail"), "click", { detail: 2 });
    expect(w.sent.length).toBe(sent);
    point(20);
    w.fire(w.face("Mail"), "click", { detail: 1, ctrlKey: true });
    expect(w.last("act")).toEqual({ do: "act", id: "p", title: "separatePinned" });
  });
  it("opens with a click on its name", () => {
    show();
    point(60);
    w.fire(w.face("Mail"), "click", { detail: 1 });
    expect(w.last("selectTab")).toEqual({ do: "selectTab", id: "p" });
  });
  it("bounces when its button keeps it, on the Mac's spring", () => {
    show();
    window.matchMedia = (() => ({ matches: false, addEventListener() {}, removeEventListener() {} })) as unknown as typeof matchMedia;
    const animate = vi.spyOn(Element.prototype, "animate");
    w.fire(w.row("Mail").querySelector(".close")!, "click");
    const steps = animate.mock.calls.at(-1)![0] as { scale: number }[];
    expect(steps[0]!.scale).toBe(0.9);
    expect(steps.at(-1)!.scale).toBe(1);
    expect(Math.max(...steps.map((s) => s.scale))).toBeLessThanOrEqual(1);
    expect(rows).toContain("spring.stiffness = 119\n        spring.damping = 21.8");
    animate.mockRestore();
  });
});

describe("the list", () => {
  const w = theWindow();
  it("has the Mac's 18 pt between the pinned tabs and Today's, and none with nothing under the line", () => {
    expect(list).toContain("let h: CGFloat = afterLine ? 18 : 0");
    expect(css("Sidebar.svelte", ".line")).toContain("height: 18px");
    expect(css("Sidebar.svelte", "nav.noToday .line")).toContain("height: 0");
    w.retell((s) => inSpace(s, { pinned: [row("p", "Mail")], today: [] }));
    expect([...document.querySelector("nav")!.classList].filter((c) => !c.startsWith("s"))).toEqual(["pins", "noToday"]);
    w.retell((s) => inSpace(s, { pinned: [row("p", "Mail")], today: [row("t", "One")] }));
    expect(document.querySelector("nav")!.classList.contains("noToday")).toBe(false);
  });
  it("says Clear in small bold, with no arrow, and fades it", () => {
    w.retell((s) => inSpace(s, { today: [row("t", "One")] }));
    const clear = document.querySelector('[aria-label="Clear Today"]')!;
    expect([clear.textContent, clear.querySelector("svg")]).toEqual(["Clear", null]);
    expect(rows).toContain("NSTextField.sidebarLabel(size: 10, weight: .bold)");
    expect(css("Sidebar.svelte", ".line button")).toContain("font-size: 10px; font-weight: 700");
    expect(css("Sidebar.svelte", "aside:hover .line button")).toContain(`margin-left: 10px; opacity: 1; visibility: visible; transition: opacity ${number(core("SidebarHoverTiming"), "control")}s ease-out`);
  });
});

describe("Tidy on the line above Today", () => {
  const w = theWindow();
  const tidy = () => document.querySelector<HTMLElement>('section:not([inert]) [aria-label="Tidy"]');
  const with_ = (state?: "offered" | "running") => w.retell((s) => inSpace(s, { today: [row("t", "One")], tidy: state }));
  it("stands before Clear while the tabs can be sorted, and asks for it once", () => {
    with_();
    expect(tidy()).toBeNull();
    with_("offered");
    expect(tidy()!.textContent!.trim()).toBe("Tidy");
    expect(tidy()!.compareDocumentPosition(document.querySelector('[aria-label="Clear Today"]')!) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    tidy()!.click();
    expect(w.sent).toContainEqual({ do: "act", id: expect.any(String), title: "tidy" });
    with_("running");
    w.sent.length = 0;
    tidy()!.click();
    expect(w.sent.filter((c) => "title" in c && c.title === "tidy")).toEqual([]);
  });
  it("sweeps its broom and waves the line while it sorts, in the Mac's time", () => {
    with_("running");
    expect(document.querySelector("section:not([inert]) .wave path")).not.toBeNull();
    const metrics = rows.slice(rows.indexOf("enum SidebarTidyMetrics"));
    expect(css("Tidy.svelte", ".tidy.running svg")).toContain(`sweep ${number(metrics, "sweep")}s infinite`);
    expect(css("Tidy.svelte", ".wave svg")).toContain(`travel ${1 / number(metrics, "cyclesPerSecond")}s linear infinite`);
    expect(document.querySelector(".wave path")!.getAttribute("d")).toContain(`L${number(metrics, "period") * 2} ${(5).toFixed(2)}`);
  });
  it("is gone with no tab under the line", () => {
    w.retell((s) => inSpace(s, { today: [], tidy: "offered" }));
    expect(tidy()).toBeNull();
  });
});

describe("a space's name", () => {
  const w = theWindow();
  const name = () => document.querySelector("section:not([inert]) h1")!;
  it("is 36 high, its list a point closer", () => {
    expect(column).toContain("height: header.isHidden ? 0 : 36)");
    expect(css("Sidebar.svelte", "h1")).toContain("height: 36px; margin: 0 0 -1px");
  });
  it("has the chevron, turned while folded, only with something pinned", () => {
    w.retell((s) => inSpace(s, { pinned: [row("p", "Mail")] }));
    expect(name().querySelector(".chevron")).not.toBeNull();
    expect(name().classList.contains("folded")).toBe(false);
    w.retell((s) => inSpace(s, { pinned: [], folded: true }));
    expect(name().classList.contains("folded") && name().classList.contains("pins")).toBe(true);
    w.retell((s) => inSpace(s, { pinned: [], folded: undefined }));
    expect(name().querySelector(".chevron")).toBeNull();
    expect(css("Sidebar.svelte", ".folded .chevron")).toContain("rotate: -90deg");
  });
  it("is at the row's edge without an icon", () => {
    w.retell((s) => inSpace(s, { emoji: "", symbol: undefined, image: undefined }));
    expect(name().classList.contains("bareName")).toBe(true);
    expect(css("Sidebar.svelte", "h1.bareName")).toBe("padding-left: 8px;");
  });
  it("offers Done while it is a field", () => {
    w.retell((s) => ({ ...inSpace(s, {}), renaming: s.spaces[0]!.id }));
    expect(name().querySelector(".done")!.textContent).toBe("Done");
    expect(name().querySelector(".more")).toBeNull();
    expect(name().classList.contains("lit")).toBe(true);
  });
  it("stays lit while its menu is open", () => {
    w.fire(name().querySelector(".more")!, "click");
    expect(name().classList.contains("lit")).toBe(true);
  });
  it("takes a tab of Today while its pinned tabs are folded", () => {
    const drop = (folded?: boolean) => {
      w.retell((s) => inSpace(s, { folded, pinned: [], today: [row("t", "One")] }));
      w.fire(w.row("One"), "dragstart");
      w.fire(name(), "dragover");
      const band = name().classList.contains("band");
      w.fire(name(), "drop");
      return band;
    };
    expect(drop(true)).toBe(true);
    expect(w.last("moveItem")).toMatchObject({ id: "t", url: w.now.spaces[0]!.pinnedList });
    w.sent.length = 0;
    expect(drop()).toBe(false);
    expect(w.last("moveItem")).toBeUndefined();
  });
});
