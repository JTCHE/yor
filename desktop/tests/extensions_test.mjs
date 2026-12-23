// A Chrome extension: its script in a page, its worker, and its popup over Cra's window.
import { go, list, page, pages, picture, quit, real, sleep, start, target, test, until } from "./browser.mjs";

pages["/one"] = `<title>Page One</title><h1>One</h1>`;
pages["/two"] = `<title>Page Two</title><h1>Two</h1>`;
const folder = new URL("extension", import.meta.url).pathname;

test("extensions_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  await until("its script runs in the page", async () => (await one.eval("document.documentElement.dataset.extension")) === "here");
  // Google's extensions for its AI aren't there (component_loader.cc): Gemini's worker runs from the start in plain Chromium.
  await sleep(1500);
  const others = (await list()).map((t) => t.url).filter((u) => /^chrome-extension:/.test(u) && !/\/worker\.js$/.test(u));
  if (others.some((u) => u.includes("admccjkmockfdflocgggjfgdacdodkdf"))) throw new Error(`Google's extension runs: ${others}`);
  console.log("ok: no extension of Google's AI runs");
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

  // One wider than the sidebar is whole, and still under its button.
  await popup.eval("document.body.style.width = '460px'");
  await until("a wide popup is as wide as it asks", async () => (await popup.eval("innerWidth")) >= 460);
  await sleep(500);
  const edge = await popup.eval("screenX"), within = await ui.eval("[screenX, screenX + outerWidth]");
  if (edge < within[0] || edge + 460 > within[1]) throw new Error(`a wide popup leaves the window: ${edge}, ${within}`);
  picture("wide-popup");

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
  await until("Remove from Cra is in its menu", () => ui.eval(`(() => { const row = [...document.querySelectorAll("[role=menuitem]")].find((r) => r.textContent.includes("Remove from Yor")); row?.click(); return !!row; })()`));
  await until("Cra asks", () => ui.eval(`document.querySelector("[role=alertdialog] h2")?.textContent === "Remove “Cra test”?"`));
  await sleep(400);
  picture("remove");
  await real("tap Return");
  await until("and it is gone", async () => !(await target((url) => url.endsWith("/worker.js"))));

  // Another profile has its own: the one removed here is still there, and its popup sees that profile's page.
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const lists = (there) => ui.eval(`(() => { if (!document.querySelector(".popover .more")) { document.querySelector(".sites")?.click(); return false; } return !!${tile} === ${there}; })()`);
  await send({ do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  const work = await ui.eval(`[...document.querySelectorAll("footer .space")].at(-1).dataset.icon.split(" ")[1]`);
  await send({ do: "newProfile", title: "Office", ids: [work] });
  await sleep(500);
  await real("tap Control_L+t");
  await go(ui, "/two");
  await page("/two");
  await until("the second profile lists its own", () => lists(true));
  await sleep(300);
  picture("second-profile");
  const there = await ui.eval(`(() => { const r = ${tile}.getBoundingClientRect(); return [r.x + r.width / 2 + screenX + (outerWidth - innerWidth) / 2, r.y + r.height / 2 + screenY + (outerHeight - innerHeight) / 2].map(Math.round); })()`);
  await real(`click ${there[0]} ${there[1]}`);
  const second = await until("its popup opens too", () => target((url) => url.endsWith("/popup.html")));
  await sleep(700);
  picture("second-popup");
  await until("on the second profile's tab", async () => (await second.eval("document.querySelector('#tab').textContent")) === "Page Two");
  await real("tap Escape");
  const first = await ui.eval(`document.querySelector("footer .space").dataset.icon.split(" ")[1]`);
  await send({ do: "focusSpace", id: first });
  await page("/one");
  await sleep(500);
  await until("the first still has none", () => lists(false));
  await quit();
});
