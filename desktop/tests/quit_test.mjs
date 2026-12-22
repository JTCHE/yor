// Ctrl+Q in the real browser: it asks, Cancel stays, twice quits, and both windows are there again.
import { ended, go, list, page, pages, picture, real, sleep, start, Target, test, until } from "./browser.mjs";

pages["/one"] = `<title>Page One</title><h1>One</h1>`;
const windows = async () => (await list()).filter((t) => t.url.startsWith("chrome://cra"));
test("quit_test", async () => {
  let ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  await page("/one");
  const asks = (it = ui) => it.eval(`document.querySelector("[role=alertdialog] h2")?.textContent ?? ""`);
  await sleep(500);
  await real("down Control_L"); await real("tap q"); await real("up Control_L");
  await until("Ctrl+Q asks over a page that has the keys", async () => (await asks()) === "Quit Cra?");
  await sleep(400);
  picture("quit");
  await until("Cra brings its own font", () => ui.eval(`document.fonts.ready.then(() => [...document.fonts].some((f) => f.family.includes("Inter Variable") && f.status === "loaded"))`));
  await until("in which every button's title is whole", () => ui.eval(`[...document.querySelectorAll("[role=alertdialog] footer button")].every((b) => b.scrollWidth <= b.clientWidth)`));
  // Arc's sheet as the Mac measured it: 450 px wide, one line of title, the last button 28 px from the edge.
  const laid = await ui.eval(`(() => { const box = (e) => e.getBoundingClientRect(), card = box(document.querySelector("[role=alertdialog]")), last = box(document.querySelector("[role=alertdialog] footer button:last-of-type")); return [card.width, box(document.querySelector("[role=alertdialog] h2")).height, card.right - last.right, last.height]; })()`);
  if (JSON.stringify(laid) !== "[450,21,28,37]") throw new Error(`the sheet is laid out ${laid}`);
  await real("tap Escape");
  await until("Esc stays", async () => (await asks()) === "");
  await ui.key("n", 78, { ctrl: true });
  await until("a second window", async () => (await windows()).length === 2);
  await sleep(1000);
  await real("down Control_L"); await real("tap q"); await sleep(400); await real("tap q"); await real("up Control_L");
  await ended();
  ui = await start();
  await until("both windows are back", async () => (await windows()).length === 2);
  await until("with the page", async () => { for (const w of await windows()) if (await (await Target.open(w.webSocketDebuggerUrl)).eval(`document.body.innerText.includes("Page One")`)) return true; return false; });
  await sleep(500);
  await real("down Control_L"); await real("tap q"); await sleep(400); await real("tap q"); await real("up Control_L");
  await ended();
});
