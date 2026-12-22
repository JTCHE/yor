// page.js on a page of jsdom's, with a stand-in for the translator. The same in a real Chromium: scripts/test-desktop-translator.sh.
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import agent from "../public/translator/page.js?raw";

interface Agent { start(gen: number, target: string, rtl: boolean): string; take(gen: number): string; put(gen: number, texts: [number, string | null][]): number; stop(): number }
const own = () => (globalThis as unknown as { __craTranslate: Agent }).__craTranslate;
const tick = () => new Promise((r) => setTimeout(r, 0));
const capitals = (html: string) => html.replace(/<[^>]*>|&\w+;|[^<&]+/g, (part) => (/^[<&]/.test(part) ? part : part.toUpperCase()));

describe("What translation does in a page", () => {
  /** The blocks that are near the screen: all, but those marked far. */
  beforeEach(() => {
    globalThis.IntersectionObserver = class {
      constructor(private told: (entries: object[]) => void) {}
      observe(target: Element) { queueMicrotask(() => this.told([{ target, isIntersecting: !target.closest("[data-far]") }])); }
      unobserve() {}
      disconnect() {}
    } as unknown as typeof IntersectionObserver;
    delete (globalThis as { __craTranslate?: Agent }).__craTranslate;
    (0, eval)(agent);
  });
  afterEach(() => { own().stop(); document.body.innerHTML = ""; document.documentElement.removeAttribute("lang"); });

  const asked: string[] = [];
  async function settle(gen: number, translate: (html: string) => string | null = capitals) {
    for (let quiet = 0; quiet < 2;) {
      await tick();
      const { u } = JSON.parse(own().take(gen)) as { u: [number, string][] };
      asked.push(...u.map(([, html]) => html));
      if (u.length) own().put(gen, u.map(([id, html]) => [id, translate(html)]));
      quiet = u.length ? 0 : quiet + 1;
    }
  }
  const begin = async (html: string, translate?: (html: string) => string | null, target = "en", rtl = false) => {
    asked.length = 0;
    document.body.innerHTML = html;
    own().start(1, target, rtl);
    await settle(1, translate);
  };
  const html = (id: string) => document.getElementById(id)!.innerHTML;

  it("translates a sentence whole, in the page's own elements", async () => {
    document.body.innerHTML = "";
    await begin(`<p id="p"> Voici <a href="#x">un <i>bon</i> lien</a> et <img> une image. </p>`);
    expect(asked).toEqual([`Voici <b i="0">un <b i="1">bon</b> lien</b> et <img i="2"> une image.`]);
    expect(html("p")).toBe(` VOICI <a href="#x">UN <i>BON</i> LIEN</a> ET <img> UNE IMAGE. `);
    own().stop();
    expect(html("p")).toBe(` Voici <a href="#x">un <i>bon</i> lien</a> et <img> une image. `);
  });

  it("follows the words into another order, a link in two places, and one left out", async () => {
    const before = `<a id="x" class="k">rouge</a> et <b id="y">bleu</b> ou <i id="z">vert</i> ici`;
    await begin(`<p id="p">${before}</p>`, () => `ici <b i="1">bleu</b>, <b i="0">rou</b> et <b i="0">ge</b>`);
    expect(html("p")).toBe(`ici <b id="y">bleu</b>, <a id="x" class="k">rou</a> et <a class="k">ge</a><i id="z"></i>`);
    own().stop();
    expect(html("p")).toBe(before);
  });

  it("never makes markup of a translation", async () => {
    await begin(`<p id="p">Un &lt;b&gt; deux</p>`, () => `<script>x</script><img src=x onerror=y> &lt;i&gt; &amp;lt; <b i="9">z</b>`);
    expect(asked).toEqual(["Un &lt;b&gt; deux"]);
    expect(document.querySelector("#p script, #p img, #p i, #p b")).toBeNull();
    expect(document.getElementById("p")!.textContent).toContain("<i> &lt; z");
  });

  it("leaves code, fields and what asks for it", async () => {
    await begin(`<pre>let a</pre><p><code>du code</code></p><p class="notranslate">garder</p><p translate="no">ceci</p><textarea>un texte</textarea><p lang="en">done</p><p>12 : 30</p><p id="q">oui <code>x = y</code> non</p>`);
    expect(asked).toEqual([`oui <img i="0"> non`]);
    expect(html("q")).toBe("OUI <code>x = y</code> NON");
  });

  it("gives what is near alone, then what the page adds or changes", async () => {
    await begin(`<div id="d"><p id="a">Un</p><p id="far" data-far>Loin</p></div>`);
    expect(asked).toEqual(["Un"]);
    const late = document.createElement("section");
    late.innerHTML = "<p id=l>Tard</p>";
    document.getElementById("d")!.append(late);
    document.getElementById("a")!.firstChild!.nodeValue = "Deux";
    await settle(1);
    expect([html("l"), html("a"), html("far")]).toEqual(["TARD", "DEUX", "Loin"]);
    // One it had before comes back at once.
    document.getElementById("a")!.firstChild!.nodeValue = "Un";
    asked.length = 0;
    await settle(1);
    expect([html("a"), asked]).toEqual(["UN", []]);
    own().stop();
    expect([html("a"), html("l")]).toEqual(["Un", "Tard"]);
  });

  it("takes words added beside a sentence that is translated", async () => {
    await begin(`<p id="p">Un <b>deux</b></p>`);
    document.getElementById("p")!.append(" trois");
    await settle(1);
    expect(html("p")).toBe("UN <b>DEUX</b> TROIS");
  });

  it("gives up on a page that puts its words back each time", async () => {
    await begin(`<p id="p">Un</p>`);
    let turns = 0;
    const node = document.getElementById("p")!.firstChild!;
    const watch = new MutationObserver(() => { if (node.nodeValue !== `n${turns}`) node.nodeValue = `n${++turns}`; });
    watch.observe(node, { characterData: true });
    node.nodeValue = "encore";
    for (let i = 0; i < 80; i++) await settle(1);
    watch.disconnect();
    expect(turns).toBeLessThan(80);
  });

  it("turns blocks round for a language read the other way, and back", async () => {
    document.documentElement.lang = "fr";
    await begin(`<p id="p">Un</p>`, undefined, "ar", true);
    expect([document.getElementById("p")!.dir, document.documentElement.lang]).toEqual(["rtl", "ar"]);
    own().stop();
    expect([document.getElementById("p")!.hasAttribute("dir"), document.documentElement.lang]).toEqual([false, "fr"]);
  });

  it("hears nothing of another translation, nor of what comes late", async () => {
    await begin(`<p id="p">  Deux  </p>`);
    expect(html("p")).toBe("  DEUX  ");
    await begin(`<p id="p">Un</p>`, () => null);
    expect(html("p")).toBe("Un");
    expect([own().take(2), own().put(2, [[1, "x"]])]).toEqual(["", 0]);
    own().stop();
    expect(own().take(1)).toBe("");
  });
});
