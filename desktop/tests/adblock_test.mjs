// Ad blocking in the real browser: listed domains, My filters' rules, hidden elements and scriptlets, pop-ups, a site's own
// switch, incognito, and what holds from the first page of the next start.
import { existsSync } from "node:fs";
import { asked, go, list, out, pages, picture, quit, real, shown, site, sleep, start, Target, test, until } from "./browser.mjs";

const port = new URL(site).port, on = (host, path) => `http://${host}:${port}${path}`;
const news = (n) => `<title>News ${n}</title><h1>News</h1>
  <script>window.ran = []; window.first = String(window.adsOff); window.failed = [];</script>
  <script src="${on("cdn.example", "/own.js")}"></script>
  <script src="${on("doubleclick.net", "/ad.js")}" onerror="failed.push('listed')"></script>
  <script src="${on("mine.example", "/ad.js")}" onerror="failed.push('mine')"></script>
  <script src="${on("cdn.example", "/banner/x.js")}" onerror="failed.push('path')"></script>
  <div class="ad-container" id=built>built in</div><div class=promo id=mine>mine</div><div id=onetrust-banner-sdk>cookies</div><p id=text>text</p>
  <div class=post id=said>an Annonce here</div><iframe id=frame src="${on("doubleclick.net", "/frame")}" width=200 height=50></iframe><iframe id=inner src="/inner"></iframe>
  <a id=pop target=_blank href="${on("pop.example", "/popped")}" style="position:absolute;left:40px;top:420px">open</a>`;
Object.assign(pages, { "/a": news("a"), "/b": news("b"), "/c": news("c"), "/d": news("d"), "/own.js": `window.ran?.push("own")`, "/ad.js": `window.ran?.push("ad")`, "/banner/x.js": `window.ran?.push("banner")`,
  "/frame": "<title>Frame</title>an ad's frame", "/inner": `<script>parent.innerFirst = String(window.adsOff)</script>`, "/popped": "<title>Popped</title><h1>Popped</h1>" });
const MINE = ["||mine.example^", "||cdn.example^*/banner/$script", "news.example##.promo", "news.example##.post:has-text(Annonce)", "news.example##+js(set-constant, adsOff, true)", "||pop.example^$popup"].join("\n");
const hosts = `--host-resolver-rules=MAP *.example 127.0.0.1, MAP doubleclick.net 127.0.0.1`;

test("adblock_test", async () => {
  let ui = await start(hosts);
  const at = async (host, path) => until(`${host}${path} is loaded`, async () => {
    const found = (await list()).find((t) => t.type === "page" && t.url === on(host, path));
    const p = found && await Target.open(found.webSocketDebuggerUrl);
    return p && await p.eval(`document.readyState === "complete"`) && p;
  });
  const visit = async (host, path) => { await ui.key("t", 84, { ctrl: true }); await go(ui, on(host, path)); return at(host, path); };
  const seen = (p, id) => p.eval(`document.getElementById("${id}")?.getClientRects().length > 0`);
  const look = async (p) => ({ ran: await p.eval("ran.join()"), failed: await p.eval("failed.join()"), first: await p.eval("first"), inner: await p.eval("innerFirst"),
    built: await seen(p, "built"), mine: await seen(p, "mine"), said: await seen(p, "said"), cookies: await seen(p, "onetrust-banner-sdk"), text: await seen(p, "text"), frame: await seen(p, "frame") });
  const is = (what, p, wanted) => until(what, async () => {
    const now = await look(p);
    if (Object.entries(wanted).some(([k, v]) => now[k] !== v)) throw new Error(JSON.stringify(now));
    return true;
  });
  const press = (label) => until(`presses ${label}`, () => ui.eval(`(() => { const b = document.querySelector(${JSON.stringify(`[aria-label=${JSON.stringify(label)}]`)}); b?.click(); return !!b; })()`));
  const named = (text) => until(`presses ${text}`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=dialog] button")].find((e) => e.textContent.trim() === ${JSON.stringify(text)} && !e.disabled); b?.click(); return !!b; })()`));

  // The built-in lists, out of the box: read once, in the first second of the first run.
  await until("the lists are in", () => existsSync(`${out}/data/NetworkFilters/applied`));
  let p = await visit("news.example", "/a");
  await is("a listed domain's script and frame are stopped, and the page's own aren't", p,
    { ran: "own,ad,banner", failed: "listed", built: false, mine: true, said: true, cookies: true, text: true, frame: false, first: "undefined" });
  if (asked.some((a) => a.startsWith("doubleclick.net"))) throw new Error("asked an ad server");
  console.log("ok: whose server is never asked");

  // My filters, in Settings.
  await ui.key(",", 188, { ctrl: true });
  await named("Privacy");
  await until("the lists in use are counted", () => ui.eval(`document.querySelector("[role=dialog]").textContent.includes("In use: ")`));
  picture("privacy");
  await press("Block lists: Advanced…");
  await until("the lists open", () => ui.eval(`document.querySelector("[aria-label='Block lists']")?.textContent.includes("AdAway")`));
  picture("lists");
  await named("Edit…");
  await until("the field takes them", async () => {
    await ui.eval(`(() => { const f = document.querySelector("[aria-label='Custom filters']"); f.value = ${JSON.stringify(MINE)}; f.dispatchEvent(new Event("input", { bubbles: true })); })()`);
    return ui.eval(`document.querySelector("[aria-label='Custom filters']").value.length > 100`);
  });
  await named("Save Changes");
  await until("they are counted", () => ui.eval(`document.querySelector("[aria-label='Block lists']").textContent.includes("6 rules")`));
  picture("filters");
  await named("Done");
  await is("an open page hides the elements at once", p, { mine: false, said: false });
  await ui.eval(`document.querySelector("[aria-label='Close Settings']").click()`);
  await until("the rules are in", async () => { await p.send("Page.reload"); await sleep(900); p = await at("news.example", "/a"); const now = await look(p); if (now.ran !== "own") throw new Error(JSON.stringify(now)); return true; });
  await is("rules by domain and by path, before the page's own scripts, in its frames too", p, { failed: "listed,mine,path", built: false, mine: false, said: false, text: true, frame: false, first: "true", inner: "true" });
  p = await visit("other.example", "/b");
  await is("on another site only what is for all", p, { ran: "own", mine: true, said: true, first: "undefined", inner: "undefined" });

  // Pop-ups.
  p = await visit("news.example", "/b");
  const click = async (q) => {
    const [x, y] = await q.eval(`(() => { const r = document.querySelector("#pop").getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    await real(`click ${await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX + r.x + ${x}, screenY + r.y + ${y}].map(Math.round).join(" "); })()`)}`);
  };
  const popped = async () => (await list()).filter((t) => t.url.endsWith("/popped")).length;
  await sleep(500);
  await click(p);
  await sleep(1200);
  if (await popped()) throw new Error("the pop-up opened");
  console.log("ok: a listed pop-up doesn't open");

  // The site's own switch.
  await press("Site Control Center");
  await until("the panel has it", () => ui.eval(`!!document.querySelector(".switch[aria-checked=true][aria-label^='Ad Blocking']")`));
  await until("under the address", () => ui.eval(`document.querySelector(".popover").getBoundingClientRect().top > document.querySelector("[aria-label='Site Control Center']").getBoundingClientRect().bottom`));
  await sleep(300);
  picture("switch");
  await press("Ad Blocking, On");
  const off = Date.now();
  await until("which is off now", () => ui.eval(`document.querySelector(".switch[aria-label^='Ad Blocking']").textContent.includes("Off · Reload page")`));
  picture("switch-off");
  await is("the page has its elements back", p, { built: true, mine: true, said: true });
  await ui.key("Escape", 27);
  await until("and after a reload everything", async () => { await p.send("Page.reload"); await sleep(900); p = await at("news.example", "/b"); const now = await look(p); console.log(`${Date.now() - off} ms after the switch: ${now.ran} ${now.first}`); return now.ran === "own,ad,ad,banner" && now.first === "undefined"; });
  await is("frames and scripts", p, { failed: "", frame: true, first: "undefined", inner: "undefined" });
  // Its first scripts may be asked for before the browser knows of the new page: once isn't enough to tell.
  for (let n = 0; n < 8; n++) {
    await p.send("Page.reload");
    await sleep(700);
    p = await at("news.example", "/b");
    const { ran, failed } = await look(p);
    if (failed || !ran.includes("banner")) throw new Error(`reload ${n + 1}: ran ${ran}, failed ${failed}`);
  }
  console.log("ok: and at each of eight reloads");
  await click(p);
  await until("its pop-ups open", async () => (await popped()) === 1 && (await shown(ui)) === "Popped");   // Shown, its tab closes a bar.
  p = await visit("www.news.example", "/c");
  await is("a neighbour of the same site stays clean", p, { ran: "own", mine: false, first: "true" });

  // The next start.
  await until("a tab is shown", async () => (await shown(ui)) === "News c");
  await sleep(800);
  await quit();
  asked.length = 0;
  ui = await start(hosts);
  p = await visit("www.news.example", "/d");
  await is("blocks from the first page", p, { ran: "own", failed: "listed,mine,path", mine: false, said: false, first: "true", inner: "true" });

  // Incognito.
  const known = (await list()).filter((t) => t.url.startsWith("chrome://yor")).map((t) => t.id);
  await real("tap Control_L+Shift_L+n");
  const main = ui;
  ui = await until("an incognito window opens", async () => {
    const found = (await list()).find((t) => t.url.startsWith("chrome://yor") && !known.includes(t.id));
    const other = found && await Target.open(found.webSocketDebuggerUrl);
    return other && await other.eval(`!!document.querySelector(".bar input")`) && other;
  });
  await go(ui, on("www.news.example", "/a"));
  p = await at("www.news.example", "/a");
  await is("which blocks as well", p, { ran: "own", failed: "listed,mine,path", mine: false, first: "true" });

  // Cookie banners, once asked for.
  await main.key(",", 188, { ctrl: true });
  await until("Block cookie banners", () => main.eval(`(() => { const tab = [...document.querySelectorAll("[role=tab]")].find((e) => e.textContent === "Privacy"); tab?.click();
    const s = [...document.querySelectorAll(".setting")].find((e) => e.textContent.includes("Block cookie banners"))?.querySelector("input"); if (s && !s.checked) s.click(); return !!s?.checked; })()`));
  await p.send("Page.reload");
  await sleep(900);
  p = await at("www.news.example", "/a");
  await is("hides them", p, { cookies: false, text: true });
  await quit();
});
