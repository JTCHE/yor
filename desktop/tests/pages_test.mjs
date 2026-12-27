// Over a page: the link under the pointer, find in page, the zoom, Back's menu, pop-ups held back, and Arc's right-click menu (in the log: Chrome draws it).
import { readFileSync } from "node:fs";
import { go, list, out, page, pages, picture, real, site, sleep, start, test, until } from "./browser.mjs";

Object.assign(pages, {
  "/one": "<title>One</title><p>One</p>",
  "/two": `<title>Two</title><a id=l href=/link/ style="position:fixed;left:0;top:0;width:200px;height:200px">A link</a><p style="margin-top:300px">crab, crab and crab</p>
    <button id=b style="position:fixed;left:300px;top:0;width:200px;height:200px" onclick="window.open('/pop?1'); window.open('/pop?2'); window.open('/pop?3')">Pop</button>`,
  "/pop?1": "<title>Pop 1</title>", "/pop?2": "<title>Pop 2</title>", "/pop?3": "<title>Pop 3</title>",
});

let seen = [];
test("pages_test", async () => {
  const log = `${out}/page.log`;
  const ui = await start("--window-size=1200,820", "--enable-logging", `--log-file=${process.argv[2].endsWith("yor-in-wine") ? `Z:${log.replaceAll("/", "\\")}` : log}`, "--vmodule=page_menu=1");
  const at = async (x, y) => (await ui.eval(`(({ x, y }) => [screenX + x + ${x}, screenY + y + ${y}].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`));
  await real("tap Control_L+t");
  await go(ui, "/one");
  const first = await page("/one");
  await first.eval(`location.href = "/two"`);
  const two = await page("/two");
  await sleep(500);

  // Beside the sidebar, the page takes its own column for the window.
  await until("the window is as wide as the page", () => two.eval("Math.abs(outerWidth - innerWidth) < 40"));

  await real(`move ${await at(100, 100)}`);
  const words = () => ui.eval(`document.querySelector("[role=status].link")?.textContent ?? ""`);
  await until("the link under the pointer is named", async () => (await words()) === `${site.slice(7)}/link`);
  picture("link");
  await real("down Shift_L");
  await until("Shift says Peek", async () => (await words()).endsWith(" in Peek"));
  await real("up Shift_L");
  await real(`move ${await at(100, 500)}`);
  await until("and it goes", async () => (await words()) === "");

  await real(`click ${await at(400, 500)}`);
  await real("tap Control_L+f");
  await until("the find bar has the keys", () => ui.eval(`document.activeElement === document.querySelector("[role=search] input")`));
  await sleep(300);
  for (const c of "crab") await real(`tap ${c}`);
  await until("three matches", () => ui.eval(`document.querySelector("[role=search] .count")?.textContent === "1/3"`));
  await real("tap Return");
  await until("the next", () => ui.eval(`document.querySelector("[role=search] .count")?.textContent === "2/3"`));
  picture("find");
  await real("tap Escape");
  await until("Escape closes it", () => ui.eval(`!document.querySelector("[role=search]")`));

  await real("tap Control_L+plus");
  await until("the zoom is named", () => ui.eval(`document.querySelector("output")?.textContent === "110%"`));
  await real("tap Control_L+0");
  await until("back at its size, that is said", () => ui.eval(`document.querySelector("output")?.textContent === "100%"`));
  await real("tap Control_L+0");
  await sleep(300);
  await until("asked again, too", () => ui.eval(`document.querySelector("output")?.textContent === "100%"`));

  // Ctrl and the wheel.
  await until("the toast is gone", () => ui.eval(`!document.querySelector("output")`));
  await real("down Control_L");
  await real(`scroll ${await at(400, 500)} 1`);
  await until("the wheel's zoom is named", () => ui.eval(`/^\\d+%$/.test(document.querySelector("output")?.textContent ?? "") && document.querySelector("output").textContent !== "100%"`));
  picture("zoom");
  await real("up Control_L");
  await real("tap Control_L+0");
  await sleep(500);

  await ui.eval(`document.querySelector(".nav [aria-label=Back]").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }))`);
  await until("Back lists the page before", () => ui.eval(`document.querySelector(".history [role=menuitem]")?.textContent === "One"`));
  picture("history");
  await ui.eval(`document.querySelector(".history").dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }))`);
  await until("Escape closes it", () => ui.eval(`!document.querySelector(".history")`));

  // The menu on the link.
  await real(`menu ${await at(100, 100)}`);
  await until("Arc's menu on a link", () => { const said = readFileSync(log, "utf8").replaceAll("&", ""); return ["Open Link in Split View", "Open Link in Little Window", "page menu: Open Link in New Tab", "Copy Link Address", "page menu shown"].every((s) => said.includes(s)); });
  await sleep(500);  // it fades in
  picture("menu");
  await real("tap Escape");
  await sleep(300);

  // Rename from a row's menu: the page had the keys, and the name's field takes them with no other click.
  await two.click("body");
  await ui.eval(`document.querySelector("nav [aria-current=page]").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, clientX: 60, clientY: 300 }))`);
  await until("the row's menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => /^Rename/.test(e.textContent))`));
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].find((e) => /^Rename/.test(e.textContent)).click()`);
  await until("its name can be typed", () => ui.eval(`document.hasFocus() && document.activeElement.matches("nav input")`));
  await sleep(500);
  for (const key of ["n", "e", "w"]) await real(`tap ${key}`);
  await until("what is typed is the name", () => ui.eval(`document.activeElement.value === "new"`));
  await real("tap Escape");
  await until("Escape keeps the old one", () => ui.eval(`!document.querySelector("nav input")`));
  await until("the page has the keys again", () => two.eval(`document.hasFocus()`));

  await real(`click ${await at(400, 100)}`);
  await until("the click's own pop-up comes in front", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Pop 1")`));
  await ui.eval(`[...document.querySelectorAll("nav .title")].find((e) => e.textContent === "Two").click()`);
  await until("back on the page", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Two")`));
  await until("the pop-ups held back are offered", () => ui.eval(`!!document.querySelector(".popups")`));
  await ui.eval(`document.querySelector(".popups").click()`);
  await until("in a menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.includes("Open All"))`));
  picture("popups");
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.includes("Open All")).click()`);
  await until("which opens them", async () => ["/pop?1", "/pop?2", "/pop?3"].every((path) => seen.includes(site + path)) || ((seen = (await list()).map((t) => t.url)), false));

  // Its process ends by itself: Arc's card, whose link loads it again.
  await ui.eval(`[...document.querySelectorAll("nav .title")].find((e) => e.textContent === "Two").click()`);
  const dies = await page("/two");
  dies.send("Page.crash").catch(() => {});
  await until("the card of a crash", () => ui.eval(`document.querySelector(".crash")?.textContent.includes("Tab crashed.")`));
  await sleep(300);
  picture("crash");
  // A page without a process takes no key: the window's shortcuts work all the same, again once the bar over it is gone, and after.
  const bar = (there) => until(there ? "Ctrl+T opens the bar" : "Escape closes it", async () => (await ui.eval(`!!document.querySelector(".bar input")`)) === there, 3000);
  for (const _ of [1, 2]) {
    await real("tap Control_L+t");
    await bar(true);
    await real("tap Escape");
    await bar(false);
  }
  await ui.eval(`document.querySelector(".crash button").click()`);
  await until("the page is back", () => ui.eval(`!document.querySelector(".crash")`));
  await sleep(500);
  await real("tap Control_L+t");
  await bar(true);
  await real("tap Escape");
});
