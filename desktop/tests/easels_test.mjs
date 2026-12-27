// Easels: drawn on with a real pointer and keyboard in the page's place, kept in the Mac's files, shown in the Library and in a
// Peek; a picture and an address pasted on one, and a page shown live on it.
import { existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { deflateSync, crc32 } from "node:zlib";
import { out, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

/** A plain picture of `w` by `h`. */
function png(w, h, [r, g, b]) {
  const chunk = (type, data) => { const body = Buffer.concat([Buffer.from(type), data]), all = Buffer.alloc(body.length + 8); all.writeUInt32BE(data.length); body.copy(all, 4); all.writeUInt32BE(crc32(body), body.length + 4); return all; };
  const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head.set([8, 2, 0, 0, 0], 8);
  const row = Buffer.concat([Buffer.from([0]), Buffer.concat(Array(w).fill(Buffer.from([r, g, b])))]);
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", head), chunk("IDAT", deflateSync(Buffer.concat(Array(h).fill(row)))), chunk("IEND", Buffer.alloc(0))]);
}

const folder = `${out}/data/Easels`;
const files = () => readdirSync(folder).filter((f) => f.endsWith(".json"));
const saved = (id) => JSON.parse(readFileSync(`${folder}/${id}.json`, "utf8"));

test("easels_test", async () => {
  pages["/first"] = "<title>First</title>first";
  pages["/live"] = `<title>Live</title><style>body { margin: 0; background: #06c !important; } a { position: absolute; left: 100px; top: 100px; width: 200px; height: 80px; background: #fc0; }</style><a href="/opened">Go</a><p></p><script>setInterval(() => (document.querySelector("p").textContent = Date.now()), 200)</script>`;
  pages["/opened"] = "<title>Opened</title>opened";
  pages["/card"] = `<title>Its title</title><meta property="og:title" content="A card"><meta property="og:image" content="/card.png">`;
  pages["/card.png"] = { type: "image/png", body: png(300, 160, [200, 60, 60]) };

  // One the Mac made, with a capture shown live, as sync brings it.
  const kept = "11111111-2222-4333-8444-555555555555";
  mkdirSync(`${folder}/${kept}`, { recursive: true });
  writeFileSync(`${folder}/${kept}/shot.png`, png(400, 300, [90, 90, 90]));
  const capture = { frame: { x: 320, y: 180, width: 400, height: 300 }, id: "AAAAAAAA-2222-4333-8444-555555555555", kind: { capture: { _0: { image: "shot.png", url: `${site}/live`, title: "Live", live: true, viewport: { width: 800, height: 600 }, scroll: { x: 0, y: 0 }, area: { x: 0, y: 0, width: 800, height: 600 } } } }, z: 0 };
  writeFileSync(`${folder}/${kept}.json`, JSON.stringify({ id: kept, title: "From the Mac", items: [], cards: [capture, { ...capture, id: "BBBBBBBB-2222-4333-8444-555555555555", frame: { x: 320, y: 4000, width: 400, height: 300 }, kind: { capture: { _0: { ...capture.kind.capture._0, live: false } } } }] }));

  const ui = await start(`${site}/first`);
  await page("/first");
  const canvas = `document.querySelector("[data-easel] .box")`, state = `document.querySelector("[data-easel]")`;
  /** A point of the canvas, on the screen. */
  const at = async (x, y) => ui.eval(`(() => { const r = ${canvas}.getBoundingClientRect(); return [screenX + (outerWidth - innerWidth) / 2 + r.x + ${x}, screenY + (outerHeight - innerHeight) + r.y + ${y}].map(Math.round).join(" "); })()`);
  const drag = async (...points) => { await real(`press ${await at(...points[0])}`); for (const p of points.slice(1)) { await real(`move ${await at(...p)}`); await sleep(40); } await real(`release ${await at(...points.at(-1))}`); };
  const kinds = () => ui.eval(`[...${canvas}.querySelectorAll("[data-item]")].map((e) => e.classList[1])`);

  // The sidebar has come to rest: a press in between is another button's.
  const create = () => ui.eval(`document.querySelector("button[aria-label=Create]").getBoundingClientRect().x`);
  await until("the + is still", async () => { const x = await create(); await sleep(250); return x === await create(); });
  await ui.click(`button[aria-label=Create]`);
  await until("the + menu has New Easel", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((b) => b.textContent.trim().startsWith("New Easel"))`));
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].find((b) => b.textContent.trim().startsWith("New Easel")).click()`);
  await until("an easel opens in the page's place", () => ui.eval(`${canvas}?.getBoundingClientRect().width > 400`));
  await sleep(500);
  picture("new");
  await until("which has its file", () => files().length === 2);
  const id = files().find((f) => !f.startsWith(kept)).replace(".json", "");

  await real("tap r");
  await until("R takes the rectangle", () => ui.eval(`document.querySelector(".tools .on")?.getAttribute("aria-label") === "Rectangle"`));
  await drag([150, 200], [220, 260], [330, 320]);
  await until("a rectangle is drawn", async () => (await kinds()).join() === "rectangle");
  await real("tap p");
  await drag([400, 200], [440, 260], [480, 210], [520, 270], [560, 200]);
  await until("and a stroke", async () => (await kinds()).join() === "rectangle,freehand");
  await real("tap t");
  await real(`click ${await at(160, 400)}`);
  await until("T and a click start a text", () => ui.eval(`document.activeElement?.tagName === "TEXTAREA"`));
  for (const c of "hello easel") await real(`tap ${c === " " ? "space" : c}`);
  await until("typed in place", async () => (await ui.eval(`document.activeElement.value`)) === "hello easel");
  picture("drawn");
  await real("tap Escape");
  await until("and in the file", () => existsSync(`${folder}/${id}.json`) && saved(id).items.some((i) => i.kind.text?._0 === "hello easel"));
  await real("tap Control_L+a");
  await until("Ctrl+A picks all", () => ui.eval(`${canvas}.querySelectorAll(".pick").length === 3`));
  await real(`move ${await at(700, 500)}`);
  await real("tap Control_L+c");
  await sleep(200);
  await real("tap Control_L+v");
  await until("copied and pasted", async () => (await kinds()).length === 6);
  await real("tap Control_L+z");
  await until("undone", async () => (await kinds()).length === 3);

  // A picture on the clipboard, then an address.
  await ui.eval(`(async () => { const c = document.createElement("canvas"); [c.width, c.height] = [200, 100]; const pen = c.getContext("2d"); pen.fillStyle = "#28a05a"; pen.fillRect(0, 0, 200, 100);
    await navigator.clipboard.write([new ClipboardItem({ "image/png": new Promise((done) => c.toBlob(done)) })]); })()`);
  await ui.eval(`${canvas}.focus()`);
  await real("tap Control_L+v");
  await until("a picture pasted shows", () => ui.eval(`[...${canvas}.querySelectorAll(".image img")].some((i) => i.naturalWidth === 200)`));
  await until("its file is beside the easel's", () => readdirSync(`${folder}/${id}`).length === 1);
  picture("picture");

  await ui.eval(`${canvas}.dispatchEvent(new WheelEvent("wheel", { deltaY: 40, ctrlKey: true, bubbles: true, cancelable: true, clientX: 600, clientY: 300 }))`);
  await until("Ctrl and the wheel zoom the canvas, not the interface", () => ui.eval(`/scale\\(0\\.67/.test(${canvas}.querySelector(".sheet").style.transform) && devicePixelRatio === 1`));
  await real("tap Control_L+0");
  await until("Ctrl+0 is its own size", () => ui.eval(`${canvas}.querySelector(".sheet").style.transform.startsWith("scale(1)")`));

  await ui.eval(`window.chrome.send("cra", ['{"do":"perform","title":"viewEasels"}'])`);
  await until("Library ▸ Easels has both", () => ui.eval(`document.querySelectorAll("aside .grid .tile").length === 2`));
  await sleep(700);
  picture("library");
  await ui.eval(`[...document.querySelectorAll("nav .row .open")].find((e) => e.textContent.includes("First"))?.click()`);
  await ui.eval(`[...document.querySelectorAll("aside .grid .tile")].find((t) => t.title === "From the Mac").click()`);
  await until("one opens in a Peek", () => ui.eval(`!!document.querySelector("[data-peek] [data-easel]")`));
  await sleep(1200);
  picture("peek");
  await until("its capture is a live page", () => ui.eval(`[...document.querySelectorAll("[data-peek] .capture img")].some((i) => i.src.includes("/easel/") && i.naturalWidth > 0)`), 20000);
  await sleep(300);
  picture("live");
  // Scrolled out of view, it takes no pictures.
  const taken = () => ui.eval(`[...document.querySelectorAll("[data-peek] .capture img")].map((i) => /n=(\\d+)/.exec(i.src)?.[1]).find(Boolean)`);
  const goes = async () => { const n = await taken(); await sleep(1500); return Number(await taken()) > Number(n); };
  await until("which goes on", goes);
  await ui.eval(`document.querySelector("[data-peek] .box").scrollTop = 1e6`);
  await sleep(1500);
  if (await goes()) throw new Error("it goes on out of view");
  console.log("ok: but not out of view");
  await ui.eval(`document.querySelector("[data-peek] .box").scrollTop = 0`);
  await until("and again in it", goes);
  // A first click picks the card, a second one is the page's.
  await real(`click ${await at(420, 250)}`);
  await sleep(700);
  await real(`click ${await at(420, 250)}`);
  await until("a link clicked in it opens a tab", () => page("/opened"));
  await until("and the Mac's file is as it was", () => { const now = saved(kept); return now.cards?.[0].kind.capture._0.live === true && now.title === "From the Mac"; });
  await quit();
});
