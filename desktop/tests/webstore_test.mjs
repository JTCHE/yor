// An extension from the real Chrome Web Store (NETWORK=1): the page's own button, Chrome's question, and the extension at work after.
import { go, list, picture, quit, real, sleep, start, Target, test, until } from "./browser.mjs";

const ID = "ddkjiahejlhfcafbddmgiahcphecmpfh";  // uBlock Origin Lite
test("webstore_test", async () => {
  let ui = await start("--lang=en-US");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, `https://chromewebstore.google.com/detail/${ID}?hl=en`);
  // Google asks about cookies first in Europe: none.
  const store = await until("the store's page is loaded", async () => {
    const found = (await list()).find((t) => t.type === "page" && /chromewebstore|consent\.google/.test(t.url));
    const p = found && await Target.open(found.webSocketDebuggerUrl);
    if (!p || !(await p.eval(`document.readyState === "complete" && document.body.innerText.length > 200`))) return false;
    if (!found.url.includes("consent.google")) return p;
    await p.eval(`[...document.querySelectorAll("button")].find((b) => /^Reject all$/i.test(b.innerText.trim()))?.click()`);
    return false;
  }, 30000);
  await sleep(2500);
  picture("store");
  console.log("buttons:", await store.eval(`location.href + " | " + [...document.querySelectorAll("button")].map((b) => b.innerText.trim() + (b.disabled ? " (off)" : "")).filter(Boolean).slice(0, 25).join(" | ")`));
  const place = await until("offers to add it", () => store.eval(`(() => { const b = [...document.querySelectorAll("button")].find((e) => /^Add to /.test(e.innerText.trim()) && !e.disabled); if (!b) return null; const r = b.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`));
  const at = await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX + r.x + ${place[0]}, screenY + r.y + ${place[1]}].map(Math.round).join(" "); })()`);
  await real(`click ${at}`);
  await sleep(4000);
  picture("question");
  await until("Cra asks, not Chrome", () => ui.eval(`document.querySelector("[role=alertdialog] h2")?.textContent === "Add the “uBlock Origin Lite” extension to Yor?"`));
  await until("with the extension's icon and what it can do", () => ui.eval(`document.querySelector("[role=alertdialog] img.extension")?.naturalWidth > 0 && document.querySelectorAll("[role=alertdialog] li").length > 0`));
  await real("tap Return");
  await until("the store says it is there", () => store.eval(`[...document.querySelectorAll("button")].some((b) => /^Remove from /.test(b.innerText.trim()))`), 40000);
  await until("and its own worker or page runs", async () => (await list()).some((t) => t.url.startsWith(`chrome-extension://${ID}/`)), 15000);
  await sleep(1000);
  picture("installed");
  await quit();
  ui = await start("--lang=en-US");
  // Its worker sleeps until something wakes it, so the store is asked, and its own page opened.
  await until("it is still there after a restart", async () => {
    const found = (await list()).find((t) => t.type === "page" && t.url.includes("chromewebstore"));
    const p = found && await Target.open(found.webSocketDebuggerUrl);
    return p && p.eval(`[...document.querySelectorAll("button")].some((b) => /^Remove from /.test(b.innerText.trim()))`);
  }, 30000);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, `chrome-extension://${ID}/dashboard.html`);
  await until("and its own page opens", async () => (await list()).some((t) => t.url.startsWith(`chrome-extension://${ID}/dashboard.html`)), 15000);
  await quit();
});
