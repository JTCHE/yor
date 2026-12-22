// The first page of a launch is there before the block lists are read: it waits for them, so an ad's server isn't asked even then
// (parity "Blocage"). The last session's page comes back with nothing kept of the lists.
import { rmSync } from "node:fs";
import { asked, go, inPlace, out, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

const port = new URL(site).port;
const hosts = "--host-resolver-rules=MAP doubleclick.net 127.0.0.1";
pages["/news"] = `<title>News</title><h1>News</h1><script>window.ran = []; window.failed = 0;</script><script src="/own.js"></script>
  <script src="http://doubleclick.net:${port}/ad.js" onerror="failed++"></script>`;
Object.assign(pages, { "/own.js": `ran.push("own")`, "/ad.js": `ran.push("ad")` });

test("first_page_test", async () => {
  let ui = await start(hosts);
  await real("tap Control_L+t");
  await go(ui, "/news");
  await inPlace(ui, await page("/news"));
  await sleep(1500);
  await quit();
  for (let n = 0; n < 3; ++n) {
    rmSync(`${out}/data/NetworkFilters`, { recursive: true, force: true });
    rmSync(`${out}/data/Chromium/Default/DNR Extension Rules`, { recursive: true, force: true });
    asked.length = 0;
    const began = Date.now();
    ui = await start(hosts);
    const back = await page("/news");
    await until("the last session's page is back, whole", () => back.eval("document.readyState === 'complete' && ran.includes('own')"));
    console.log(`start ${n + 1}: shown after ${Date.now() - began} ms`);
    if (!(await back.eval("failed === 1 && !ran.includes('ad')")) || asked.some((a) => a.startsWith("doubleclick.net"))) throw new Error(`an ad's server was asked: ${asked}`);
    console.log("ok: and no ad of it was asked for");
    if (!n) picture("first");
    await quit();
  }
});
