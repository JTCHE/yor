// A page that comes slowly, as a search does: a redirect to another site, its title first and what it draws long after. It has
// to be on the screen without a reload: in a new tab, in the tab that is there, and with the window half covered meanwhile.
import { execFileSync } from "node:child_process";
import { createServer } from "node:http";
import { page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = "<title>First page</title><body style='background:#cde'><h1>One</h1>";
const colours = ["#d02060", "#20a040", "#2060d0", "#a0a020"];
const slow = createServer(async (q, r) => {
  const [, kind, n] = q.url.split("/");
  const port = slow.address().port;
  if (kind === "search") {
    await sleep(700);
    r.writeHead(302, { location: `http://localhost:${port}/results/${n}` });
    return r.end();
  }
  if (kind === "never") return;
  if (kind !== "results") { r.writeHead(404); return r.end(); }
  await sleep(500);
  r.writeHead(200, { "content-type": "text/html" });
  r.write(`<!doctype html><title>Results ${n}</title>${" ".repeat(4096)}`);
  await sleep(1200);
  r.end(`<body style="margin:0;background:${colours[n]}"><h1>Results ${n}</h1>`);
}).listen(0, "127.0.0.1");
await new Promise((done) => slow.once("listening", done));

/** The colour on the screen in the middle of the page's card. */
const onScreen = async (ui) => {
  const [x, y] = await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(), d = devicePixelRatio, w = (outerWidth - innerWidth) / 2;
    return [(screenX + w + r.x + r.width / 2) * d, (screenY + outerHeight - innerHeight - w + r.y + r.height * 0.7) * d].map(Math.round); })()`);
  return execFileSync("python3", ["-c", `
import sys
from Xlib import X, display
d = display.Display(); p = d.screen().root.get_image(int(sys.argv[1]), int(sys.argv[2]), 1, 1, X.ZPixmap, 0xffffffff).data
print("#%02x%02x%02x" % (p[2], p[1], p[0]))`, `${x}`, `${y}`]).toString().trim();
};
const near = (a, b) => [1, 3, 5].every((i) => Math.abs(parseInt(a.slice(i, i + 2), 16) - parseInt(b.slice(i, i + 2), 16)) < 8);

test("slow_page_test", async () => {
  const ui = await start("--window-size=780,500");
  await sleep(1000); // the keys are the window's by then
  await real("tap Control_L+t");
  const type = async (address) => {
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: address });
    await sleep(300);
    await real("tap Return");
  };
  await type(`${site}/one`);
  await page("/one");
  const shows = async (n) => {
    try { await until(`page ${n} is on the screen`, async () => { const got = await onScreen(ui); if (!near(got, colours[n])) throw new Error(`${got}, not ${colours[n]}`); return true; }, 9000); }
    finally { picture(`page-${n}`); }
  };
  const at = (n) => `http://127.0.0.1:${slow.address().port}/search/${n}`;
  await real("tap Control_L+t");
  await type(at(0));
  await shows(0);
  await real("tap Control_L+l");
  await type(at(1));
  await shows(1);
  // The pointer at rest where a click has just been, and other tabs gone to and back while it comes.
  await real("tap Control_L+t");
  await type(at(2));
  await sleep(900);
  await real("tap Control_L+2");
  await sleep(300);
  await real("tap Control_L+1");
  await shows(2);
  // The sidebar away and back as it comes.
  await real("tap Control_L+t");
  await type(at(3));
  await sleep(1000);
  await real("tap Control_L+s");
  await sleep(500);
  await real("tap Control_L+s");
  await shows(3);
  // Stopped before anything came: the loading bar goes with the load.
  await real("tap Control_L+t");
  await type(`http://127.0.0.1:${slow.address().port}/never`);
  await until("the loading bar runs", () => ui.eval(`!!document.querySelector(".loading:not([data-phase=hidden])")`));
  await sleep(1000);
  await real("tap Escape");
  await until("Escape ends it", () => ui.eval(`!!document.querySelector(".loading[data-phase=hidden]")`), 3000);
  slow.closeAllConnections();
  await quit();
});
