// What is done to an element as it comes is done once: the shell tells the whole window at each change, a page's title or its progress.
import { flushSync } from "svelte";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import { theWindow } from "./window";

describe("what is told again", () => {
  const w = theWindow(), was = Element.prototype.animate, media = window.matchMedia;
  let moved: Element[] = [];
  const on = (selector: string) => moved.filter((e) => e.matches(selector)).length;
  beforeEach(() => {
    moved = [];
    window.matchMedia = ((query: string) => ({ matches: false, media: query, addEventListener() {}, removeEventListener() {} })) as unknown as typeof window.matchMedia;
    Element.prototype.animate = function (this: Element) { moved.push(this); return { onfinish: null, cancel() {}, finished: Promise.resolve() } as unknown as Animation; };
  });
  afterEach(() => { Element.prototype.animate = was; window.matchMedia = media; });
  /** As the shell tells it: every part of it anew. */
  const anew = <T,>(state: T): T => JSON.parse(JSON.stringify(state)) as T;

  it("“Yor updated!” pops in once, not at each change of the window", () => {
    const tell = w.retell((s) => ({ ...s, updateCard: { title: "Yor updated!", subtitle: "", rows: [{ id: "whatsNew", title: "What’s new" }] } }));
    expect(on(".card.updated")).toBe(1);
    for (let i = 0; i < 3; i++) tell(anew(w.now));
    expect(on(".card.updated")).toBe(1);
    // It went and came: it pops in again.
    tell({ ...anew(w.now), updateCard: undefined });
    tell({ ...anew(w.now), updateCard: { title: "Yor updated!", subtitle: "", rows: [{ id: "whatsNew", title: "What’s new" }] } });
    expect(on(".card.updated")).toBe(2);
  });
  it("a finished download falls onto the Library button once", () => {
    const tell = w.retell((s) => ({ ...s, downloads: {}, bin: { n: 3, name: "cra.zip", running: false } }));
    const first = on("[data-library] .bin");
    expect(first).toBeGreaterThan(0);
    for (let i = 0; i < 3; i++) tell(anew(w.now));
    expect(on("[data-library] .bin")).toBe(first);
  });
  it("what is typed in the address edited in place stays while the page goes on loading, and moves on", () => {
    const tell = w.retell((s) => ({ ...s, editAddress: "https://site.test/a" }));
    document.querySelector<HTMLElement>("aside [data-address]")!.click(); flushSync();
    const field = () => document.querySelector<HTMLInputElement>("input[aria-label='Edit address']")!;
    expect(field().value).toBe("https://site.test/a");
    field().value = "other.te";
    field().setSelectionRange(3, 3);
    tell(anew(w.now));
    expect(field().value).toBe("other.te");
    tell({ ...anew(w.now), editAddress: "https://site.test/b" });
    expect([field().value, field().selectionStart]).toEqual(["other.te", 3]);
  });
});
