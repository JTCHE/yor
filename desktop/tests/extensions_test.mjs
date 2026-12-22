// A Chrome extension: its script in a page, its worker, and its popup over Cra's window.
import { go, page, pages, picture, quit, real, sleep, start, target, test, until } from "./browser.mjs";

pages["/one"] = `<title>Page One</title><h1>One</h1>`;
const folder = new URL("extension", import.meta.url).pathname;

test("extensions_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  await until("its script runs in the page", async () => (await one.eval("document.documentElement.dataset.extension")) === "here");
  const worker = await until("its worker runs", () => target((url) => url.endsWith("/worker.js")));
  await worker.eval("chrome.action.setBadgeText({ text: '7' })");
  await ui.eval("document.querySelector('.sites').click()");
  const tile = "document.querySelector('[aria-label=\"Cra test\"]')";
  await until("the Site Control Center lists it, with its icon", () => ui.eval(`${tile}?.querySelector("img")?.naturalWidth === 56`));
  await sleep(300);
  picture("controls");
  const at = await ui.eval(`(() => { const r = ${tile}.getBoundingClientRect(); return [r.x + r.width / 2 + screenX + (outerWidth - innerWidth) / 2, r.y + r.height / 2 + screenY + (outerHeight - innerHeight) / 2].map(Math.round); })()`);
  await real(`click ${at[0]} ${at[1]}`);
  const popup = await until("a click opens its popup", () => target((url) => url.endsWith("/popup.html")));
  await sleep(700);
  picture("popup");
  await until("and sees the tab Cra shows", async () => (await popup.eval("document.querySelector('#tab').textContent")) === "Page One");

  // Ctrl+E rings the first, and letting go of Ctrl opens it.
  await real("tap Escape");
  await until("Esc closes the popup", async () => !(await target((url) => url.endsWith("/popup.html"))));
  await real("down Control_L");
  await real("tap e");
  await until("Ctrl+E rings the first extension", () => ui.eval(`!!${tile}?.closest(".ringed")`));
  picture("picker");
  await real("up Control_L");
  await until("letting go opens it", () => target((url) => url.endsWith("/popup.html")));
  await real("tap Escape");

  await one.eval("document.cookie = 'crumb=1'; window.before = true");
  await ui.eval("document.querySelector('.sites').click()");
  await until("the site controls open again", () => ui.eval("!!document.querySelector('.popover .more')"));
  await ui.eval("document.querySelector('.popover .more').click()");
  await until("Clear Cookies is in its menu", () => ui.eval(`(() => { const row = [...document.querySelectorAll("[role=menuitem]")].find((r) => r.textContent === "Clear Cookies"); row?.click(); return !!row; })()`));
  const again = await until("the page reloads", async () => { const it = await page("/one"); return (await it.eval("!window.before && document.readyState === 'complete'")) && it; });
  await until("without its cookie", async () => (await again.eval("document.cookie")) === "");

  await ui.eval("document.querySelector('.sites').click()");
  await until("the site controls open once more", () => ui.eval(`!!${tile}`));
  await ui.eval(`${tile}.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, clientX: 100, clientY: 200 }))`);
  await until("Remove from Cra is in its menu", () => ui.eval(`(() => { const row = [...document.querySelectorAll("[role=menuitem]")].find((r) => r.textContent.includes("Remove from Cra")); row?.click(); return !!row; })()`));
  await until("Cra asks", () => ui.eval(`document.querySelector("[role=alertdialog] h2")?.textContent === "Remove “Cra test”?"`));
  await sleep(400);
  picture("remove");
  await real("tap Return");
  await until("and it is gone", async () => !(await target((url) => url.endsWith("/worker.js"))));
  await quit();
});
