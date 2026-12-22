// Captures in the real browser: a click takes the element under the pointer, a drag a rectangle, the page scrolls under the mode, the whole page is one
// picture, and what is copied is the pixels that were lit.
import { go, inPlace, out, page, pages, picture, real, sleep, start, test, until } from "./browser.mjs";

pages["/pictures"] = `<title>Pictures</title><style>body{margin:0;height:3000px;background:#fff}div{position:absolute}</style>
  <div id=red style="left:100px;top:100px;width:200px;height:120px;background:#f00"></div><div id=blue style="left:0;top:2900px;width:100%;height:100px;background:#00f"></div>
  <textarea id=t style="position:absolute;left:100px;top:300px;width:300px;height:80px"></textarea>
  <script>t.onpaste = async (e) => { e.preventDefault(); const f = [...e.clipboardData.files][0]; if (!f) return; const b = await createImageBitmap(f), c = new OffscreenCanvas(b.width, b.height), x = c.getContext("2d");
    x.drawImage(b, 0, 0); const at = (px, py) => [...x.getImageData(px, py, 1, 1).data].slice(0, 3).join(); window.pasted = { w: b.width, h: b.height, middle: at(b.width >> 1, b.height >> 1), corner: at(0, 0), end: at(b.width >> 1, b.height - 5) }; }</script>`;

test("capture_test", async () => {
  const ui = await start("--window-size=1200,820");
  await real("tap Control_L+t");
  await go(ui, "/pictures");
  const shown = await page("/pictures");
  await inPlace(ui, shown);
  const at = (x, y) => ui.eval(`(({ x, y }) => [screenX + x + ${x}, screenY + y + ${y}].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`);
  const scale = await shown.eval("devicePixelRatio");
  /** Pastes in the page, and says what came. */
  const pasted = async () => {
    await until("the toast says it is copied", () => ui.eval(`document.querySelector("output")?.textContent.includes("Copied to Clipboard")`));
    await shown.eval("scrollTo(0, 0); window.pasted = undefined");
    await sleep(300);
    await real(`click ${await at(200, 340)}`);
    await real("tap Control_L+v");
    return until("the picture is pasted", () => shown.eval("window.pasted"));
  };
  /** The capture stays up after a copy, until Escape. */
  const copied = async () => {
    await until("no toast is left", () => ui.eval(`!document.querySelector("output")?.textContent`));
    await real("tap Control_L+c");
    await until("copied", () => ui.eval(`document.querySelector("output")?.textContent.includes("Copied to Clipboard")`));
    if (!(await ui.eval(`!!document.querySelector(".capture")`))) throw new Error("the capture went with the copy");
    await real("tap Escape");
    await until("Escape ends the mode", () => ui.eval(`!document.querySelector(".capture")`));
  };
  const near = (is, want, what) => { if (Math.abs(is - want) > 2) throw new Error(`${what}: ${is}, not ${want}`); };
  const site = async (label) => {
    await ui.eval(`document.querySelector(".sites").click()`);
    await until("the site's panel", () => ui.eval(`!!document.querySelector(".popover .actions")`));
    await ui.eval(`[...document.querySelectorAll(".popover .actions button")].find((b) => b.ariaLabel === "${label}").click()`);
  };
  const mode = () => until("the page's picture is up", () => ui.eval(`!!document.querySelector(".capture img")?.naturalWidth`));

  await site("Capture a portion of this page");
  await mode();
  await real(`move ${await at(190, 150)}`);
  await real(`move ${await at(200, 160)}`);
  await until("the element under the pointer is lit", () => ui.eval(`Math.abs((document.querySelector(".capture .ring")?.offsetWidth ?? 0) - 212) < 3`));
  picture("element");
  await real(`click ${await at(200, 160)}`);
  await until("its menu, with the keys", () => ui.eval(`document.activeElement === document.querySelector(".capture .actions input")`));
  await sleep(300);
  picture("menu");
  await copied();
  const element = await pasted();
  near(element.w, 200 * scale, "the element's width");
  near(element.h, 120 * scale, "its height");
  if (element.middle !== "255,0,0" || element.corner !== "255,0,0") throw new Error(`the element: ${JSON.stringify(element)}`);

  await site("Capture a portion of this page");
  await mode();
  await real(`drag ${await at(50, 60)} ${await at(250, 200)}`);
  await real(`release ${await at(250, 200)}`);
  await until("the rectangle's menu", () => ui.eval(`!!document.querySelector(".capture .actions")`));
  picture("rectangle");
  await copied();
  const rectangle = await pasted();
  near(rectangle.w, 200 * scale, "the rectangle's width");
  near(rectangle.h, 140 * scale, "its height");
  if (rectangle.corner !== "255,255,255" || rectangle.middle !== "255,0,0") throw new Error(`the rectangle: ${JSON.stringify(rectangle)}`);

  await site("Capture a portion of this page");
  await mode();
  await real(`scroll ${await at(400, 400)} 5`);
  await until("the page scrolls under the mode", async () => (await shown.eval("scrollY")) > 0);
  await real("tap Escape");
  await until("Escape ends it", () => ui.eval(`!document.querySelector(".capture")`));

  await site("Capture the full page");
  const whole = await pasted();
  near(whole.h, 3000 * scale, "the whole page's height");
  if (whole.end !== "0,0,255") throw new Error(`the whole page: ${JSON.stringify(whole)}`);
  console.log(`ok: pictures in ${out}`);
});
