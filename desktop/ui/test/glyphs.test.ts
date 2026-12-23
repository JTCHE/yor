import { mount, tick, unmount } from "svelte";
import { afterEach, describe, expect, it, vi } from "vitest";
import Favicon from "../src/Favicon.svelte";
import { colours } from "../src/palette";
import { homeMenu } from "../src/home";
import { toneOf } from "../src/tone";
import { theWindow } from "./window";
import { core, css, number, mac } from "./mac";

const w = theWindow();
/** 32 × 32: `n` pixels of a colour, the others see-through. */
const icon = (n: number, rgb: [number, number, number]) => Array.from({ length: 32 * 32 }, (_, i) => (i < n ? [...rgb, 255] : [0, 0, 0, 0])).flat();

describe("a one-colour icon its ground would swallow [FaviconCache.glyphIsDark]", () => {
  it("is mostly see-through, and nearly all black or all white", () => {
    expect([toneOf(icon(500, [20, 20, 22])), toneOf(icon(500, [250, 250, 250])), toneOf(icon(500, [200, 30, 30])), toneOf(icon(1000, [0, 0, 0])), toneOf(icon(15, [0, 0, 0]))]).toEqual(["dark", "light", undefined, undefined, undefined]);
  });
  afterEach(() => { delete (window as { craEngine?: unknown }).craEngine; });
  it("takes the row's ink, and on a white tile the row's colour by its shape", async () => {
    (window as { craEngine?: unknown }).craEngine = {};
    let pixels = icon(500, [0, 0, 0]);
    HTMLCanvasElement.prototype.getContext = vi.fn(() => ({ drawImage() {}, getImageData: () => ({ data: pixels }) })) as never;
    const show = async (url: string, ink?: string) => {
      const app = mount(Favicon, { target: document.body, props: { url, ink } }), imageAt = () => document.querySelector("img[src^='icon.png']")!;
      await tick();
      imageAt().dispatchEvent(new Event("load"));
      await tick();
      const left = document.querySelector("img[src^='icon.png']")?.className, shape = document.querySelector<HTMLElement>("i[data-icon], i[style*=picture]")?.style.background;
      await unmount(app);
      return [left?.replace(/ ?s(velte)?-\S+/, ""), shape];
    };
    expect(await show("https://black.test/")).toEqual(["dark", undefined]);
    pixels = icon(500, [255, 255, 255]);
    expect(await show("https://white.test/")).toEqual(["light", undefined]);
    expect(await show("https://white.test/", "red")).toEqual([undefined, "red"]);
    const space = w.now.spaces[0]!, on = (dark: boolean) => colours({ ...space, palette: { ...space.palette, dark } });
    expect(on(true)).toContain("--darkGlyph: brightness(0) invert(1) opacity(0.92)");
    expect(on(true)).toContain("--lightGlyph: none");
    expect(on(false)).toContain("--lightGlyph: brightness(0) opacity(0.85)");
    expect(on(false)).toContain("--darkGlyph: none");
  });
});

describe("the tab switcher [TabSwitcherView]", () => {
  it("shows a split as its panes in a frame, with an icon under each and no title", () => {
    w.retell((s) => ({ ...s, switcher: { selected: 0, dark: true, highlight: "red", cards: [
      { id: "a", title: "Both", panes: [{ id: "a", x: 4, width: 73 }, { id: "b", x: 81, width: 73 }] },
      { id: "c", title: "One", space: { title: "Work", emoji: "🌙" } }] } }));
    const [split, one] = document.querySelectorAll<HTMLElement>("[role=option]");
    expect([...split!.querySelectorAll<HTMLElement>(".pane")].map((p) => [p.style.left, p.style.width, p.querySelector("img")!.getAttribute("src")!.split("?")[0]])).toEqual([["4px", "73px", "./page/a.jpg"], ["81px", "73px", "./page/b.jpg"]]);
    expect([...split!.querySelectorAll<HTMLElement>(".mark")].map((m) => m.style.left)).toEqual(["44.5px", "121.5px"]);
    expect([split!.textContent!.trim(), one!.querySelector("b")!.textContent, one!.querySelector("i")!.textContent!.trim()]).toEqual(["", "One", "🌙Work"]);
    const layout = core("SwitcherSplitLayout"), inset = number(layout, "inset"), corner = number(mac("TabSwitcher/TabSwitcherView"), "paneCornerRadius");
    expect(css("Switcher.svelte", ".pane")).toContain(`top: ${inset}px; bottom: ${inset}px; border-radius: ${corner}px;`);
    expect(css("Switcher.svelte", ".dark")).toContain("--frame: rgb(22 22 22)");
  });
});

describe("the symbols of a menu", () => {
  it("are the corner button's, beside its first rows", () => {
    expect(homeMenu([{ action: "editTheme", title: "Edit Theme…", symbol: "paintbrush.pointed" }], () => {})[0]).toMatchObject({ space: { symbol: "paintbrush.pointed" } });
  });
});
