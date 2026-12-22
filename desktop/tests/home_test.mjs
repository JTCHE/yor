// New tab opens > Home Page, with real keys and a real pointer.
import { writeFileSync } from "node:fs";
import { go, out, page, pages, picture, real, shown, site, sleep, start, test, titles, until } from "./browser.mjs";

Object.assign(pages, { "/one": "<title>One</title><h1>One</h1>", "/two": "<title>Two</title><h1>Two</h1>" });

test("home_test", async () => {
  const ui = await start();
  const has = (selector) => ui.eval(`!!document.querySelector(${JSON.stringify(selector)})`);
  const at = (selector) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  const send = (command) => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  await page("/one");
  for (const command of [{ do: "openSettings", title: "general" }, { do: "setSetting", title: "newTabOpens", url: "homePage" }, { do: "closeSettings" }]) await send(command);
  await sleep(500);

  await real("tap Control_L+t");
  await until("a New Tab shows the page, its search open", () => has("main .home .bar input:focus"));
  if ((await titles(ui)).length !== 2) throw new Error("one tab more");
  await sleep(1000); // it plays in
  picture("home");
  await real("tap Escape");
  await until("Escape closes it", async () => !(await has(".home")) && (await shown(ui)) === "One");

  await real("tap Control_L+t");
  await until("again", () => has(".home .bar input:focus"));
  await send({ do: "home", title: "act", url: "addWebsite" });
  await until("the sheet", () => has("[role=alertdialog] input:focus"));
  await ui.eval(`(() => { const [name, url] = document.querySelectorAll("[role=alertdialog] input"); for (const [f, v] of [[name, "Two"], [url, ${JSON.stringify(site + "/two")}]]) { f.value = v; f.dispatchEvent(new InputEvent("input", { bubbles: true })); } })()`);
  await real("tap Return");
  await until("its card", () => has(".home .site"));
  await until("with no icon of its own, its letter", () => ui.eval(`document.querySelector(".home .site .square b")?.textContent === "T"`));
  await sleep(700);
  await send({ do: "home", title: "act", url: "background.dusk" });
  await until("a background, and the page dark on it", async () => (await has("[data-background=dusk] canvas")) && !(await has(".home.light")));
  await sleep(700); // and drawn
  picture("home-dusk");
  await real(`click ${await at(".home .site .card")}`);
  await page("/two");
  await until("the card opens in the New Tab", async () => !(await has(".home")) && (await shown(ui)) === "Two" && (await titles(ui)).length === 2);

  // The page's keys: a click beside closes the search, a letter opens it.
  await real("tap Control_L+t");
  await until("a third", () => has(".home .bar input:focus"));
  await sleep(700);
  await real(`click ${await at(".home .corner")}`);
  await until("the corner's menu", () => has("[role=menu]"));
  await real("tap Escape");
  await until("the page at rest", async () => (await has(".home .rest")) && !(await has("[role=menu]")));
  await real("tap o");
  await until("a letter starts the search", () => ui.eval(`document.querySelector(".home .bar input")?.value.startsWith("o")`));
  await until("and lists", () => has(".home .row"));
  await sleep(700);
  picture("home-search");

  // Open File…: what the system's panel gives.
  writeFileSync(`${out}/a page#1.html`, "<title>From a file</title>");
  await ui.eval(`document.querySelector(".home .chip").click()`);
  await until("its row", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].at(-1)?.textContent === "Open File…"`));
  await real("tap Escape");
  await send({ do: "filePicked", path: process.env.WINEPREFIX ? `Z:${`${out}/a page#1.html`.replaceAll("/", "\\")}` : `${out}/a page#1.html` });
  await until("the file opens in the New Tab", async () => (await shown(ui)) === "From a file" && !(await has(".home")));
});
