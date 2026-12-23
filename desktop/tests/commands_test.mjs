// Commands and the address in the real browser: the "⋯" menu's own menus, Copy URL as Quote and Paste and Go through the real clipboard, the
// address's panel, edited in place, and suggestions under the toolbar's; Refresh's menu; the loading bar; Stay On Top and the window's full screen.
import { createServer } from "node:http";
import { execFileSync } from "node:child_process";
import { go, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

for (const name of ["One", "Two", "Three", "Four"]) pages[`/${name}`] = `<title>${name}</title><p id=words>${name} has words to quote</p>`;
pages["/app"] = `<title>App</title><script>const draw = () => { document.body.innerHTML = "<h1>Here</h1>"; };</script>`;
// It answers only when told.
let answer = () => {};
const slow = createServer((q, r) => { answer = () => { r.writeHead(200, { "content-type": "text/html" }); r.end("<title>Slow</title>slow"); }; }).listen(0, "127.0.0.1");
await new Promise((done) => slow.once("listening", done));

test("commands_test", async () => {
  const ui = await start("--window-size=1000,700");
  const has = (selector) => ui.eval(`!!document.querySelector(${JSON.stringify(selector)})`);
  const at = (selector) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + Math.min(r.width / 2, 60), screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  const perform = (title) => ui.eval(`craEngine.send(JSON.stringify({ do: "perform", title: ${JSON.stringify(title)} }))`);
  const set = (title, url) => ui.eval(`craEngine.send(JSON.stringify({ do: "setSetting", title: ${JSON.stringify(title)}, url: ${JSON.stringify(url)} }))`);
  const row = (title) => `[...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.startsWith(${JSON.stringify(title)}))`;
  const state = () => execFileSync("sh", ["-c", `xprop -id $(xprop -root _NET_ACTIVE_WINDOW | sed "s/.*# //") _NET_WM_STATE`]).toString();

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/One");
  const one = await page("/One");

  // The real pointer rests where the menu opens, and would choose another row.
  await real("move 700 60");
  await ui.eval(`document.querySelector("[aria-label='Yor menu']").click()`);
  await until("the menus are under it", () => ui.eval(`["File", "Edit", "View", "Spaces", "Tabs", "Archive", "Window", "Help"].every((t) => !!${row("File")} && [...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.trim() === t))`));
  await real(`move ${await ui.eval(`(() => { const r = ${row("Help")}.getBoundingClientRect(); return [screenX + (outerWidth - innerWidth) / 2 + r.x + 30, screenY + (outerHeight - innerHeight) / 2 + r.y + r.height / 2].map(Math.round).join(" "); })()`)}`);
  await until("one opens beside", () => ui.eval(`!!${row("Essential Keyboard Shortcuts")}`));
  picture("menu");
  await ui.eval(`${row("Essential Keyboard Shortcuts")}.click()`);
  await until("Essential Keyboard Shortcuts", () => has("[aria-label='Essential Keyboard Shortcuts']"));
  await until("with the keyboard", () => ui.eval("document.hasFocus()"));
  await sleep(400);
  picture("essentials");
  await real("tap Escape");
  await until("Escape closes it", async () => !(await has("[aria-label='Essential Keyboard Shortcuts']")));

  await one.eval(`getSelection().selectAllChildren(words)`);
  await perform("copyURLQuote");
  await sleep(500);
  await one.eval(`document.body.append(Object.assign(document.createElement("textarea"), { id: "field" })); field.focus()`);
  await real(`click ${await at("main")}`);
  await one.eval(`field.focus()`);
  await real("tap Control_L+v");
  await until("the words and where they are from are on the clipboard", () => one.eval(`field.value.includes("One has words to quote") && field.value.includes("/One")`));
  await one.eval(`field.value = new URL("/Two", location).href; field.select()`);
  await real("tap Control_L+c");
  await sleep(300);
  // The "⋯" menu's Edit: the page keeps what is chosen while the menu has the keyboard.
  const edit = (title) => ui.eval(`craEngine.send(JSON.stringify({ do: "menuAct", title: ${JSON.stringify(title)} }))`);
  await edit("delete");
  await until("Edit ▸ Delete", () => one.eval(`field.value === ""`));
  await edit("undo");
  await until("Edit ▸ Undo", () => one.eval(`field.value.endsWith("/Two")`));
  await edit("selectAll");
  await until("Edit ▸ Select All", () => one.eval(`field.selectionEnd - field.selectionStart === field.value.length`));
  await perform("pasteAndGo");
  await page("/Two");
  // Ctrl held over the New Tab row says what a click opens.
  await real("move 700 400");
  await real("down Control_L");
  await real(`move ${await at("section:not([inert]) .new")}`);
  await until("Paste and Go on the New Tab row", () => ui.eval(`document.querySelector("section:not([inert]) .new")?.textContent.startsWith("Paste and Go")`));
  picture("paste");
  await real("up Control_L");
  await real("move 700 400");
  await until("until Ctrl is let go", () => ui.eval(`document.querySelector("section:not([inert]) .new")?.textContent.trim() === "New Tab"`));

  await real(`click ${await at("[data-address]")}`);
  await until("the address's panel is over it", () => ui.eval(`(() => { const p = document.querySelector(".bar.sidebar")?.getBoundingClientRect(), a = document.querySelector("[data-address]").getBoundingClientRect(); return !!p && Math.abs(p.x - a.x) < 1 && Math.abs(p.y - a.y) < 1 && p.width >= 350; })()`));
  await sleep(300);
  picture("panel");
  await real("tap Escape");
  await until("Escape closes that", async () => !(await has(".bar")));

  await set("editAddressInPlace", "on");
  await sleep(300);
  await real(`click ${await at("[data-address]")}`);
  await until("the address is edited in place", () => ui.eval(`(() => { const f = document.querySelector("[aria-label='Edit address']"); return f && f === document.activeElement && document.hasFocus() && f.selectionEnd === f.value.length && f.value.endsWith("/Two"); })()`));
  picture("in-place");
  await ui.send("Input.insertText", { text: await ui.eval(`document.querySelector("[aria-label='Edit address']").value.replace("Two", "Three")`) });
  await real("tap Return");
  const three = await page("/Three");
  await until("the keys are the page's again", () => three.eval("document.hasFocus()"));
  if (await has("[aria-label='Edit address']")) throw new Error("the field stayed");

  await set("addressBarPlacement", "toolbar");
  await set("suggestionsUnderToolbarAddress", "on");
  await until("the address is in the toolbar", () => has("header[data-bar] [aria-label=Address]"));
  await sleep(400);
  await real("tap Control_L+l");
  await until("Ctrl+L types in the toolbar, as wide as the page", () => ui.eval(`(() => { const p = document.querySelector(".bar.toolbar")?.getBoundingClientRect(), a = document.querySelector("[data-bar]").getBoundingClientRect(); return !!p && Math.abs(p.x - a.x) < 1 && Math.abs(p.y - a.y) < 1 && Math.abs(p.width - a.width) < 1; })()`));
  await ui.send("Input.insertText", { text: "O" });
  await until("suggestions are under it", () => ui.eval(`document.querySelectorAll(".bar.toolbar .row").length > 0`));
  await sleep(300);
  picture("toolbar");
  await real("tap Escape");
  await until("Escape closes that too", async () => !(await has(".bar.toolbar")));

  await ui.click("header[data-bar] [aria-label=Reload]", "right");
  await until("Refresh has its menu", () => ui.eval(`!!${row("Refresh (Ignore Cache)")} && !!${row("Clear Cookies and Refresh")}`));
  picture("refresh");
  await real("tap Escape");

  await ui.eval(`craEngine.send(JSON.stringify({ do: "openTab", url: "http://127.0.0.1:${slow.address().port}/" }))`);
  const phase = () => ui.eval(`document.querySelector("[role=progressbar][aria-label=Loading]")?.dataset.phase`);
  await until("the loading bar waits", async () => (await phase()) === "waiting");
  await until("then sweeps", async () => (await phase()) === "loading");
  picture("loading");
  answer();
  await until("and goes with the load", async () => (await phase()) === "hidden");

  // An app that draws itself a while after its load ended: the bar stays over the white page.
  await ui.eval(`craEngine.send(JSON.stringify({ do: "openTab", url: ${JSON.stringify(site + "/app")} }))`);
  const app = await page("/app");
  await until("an app's load ends", () => app.eval(`document.readyState === "complete"`));
  await sleep(700);
  if ((await phase()) === "hidden") throw new Error("the bar left a page that is still white");
  picture("white");
  await app.eval(`draw()`);
  await until("and goes once it draws", async () => (await phase()) === "hidden");

  await perform("stayOnTop");
  await until("Stay On Top", () => state().includes("_NET_WM_STATE_ABOVE"));
  await perform("stayOnTop");
  await until("and no longer", () => !state().includes("_NET_WM_STATE_ABOVE"));
  await ui.eval(`craEngine.send(JSON.stringify({ do: "fullScreenWindow" }))`);
  await until("the window's full screen", () => state().includes("_NET_WM_STATE_FULLSCREEN"));
  await sleep(800);
  await quit();
  await start("--window-size=1000,700");
  await until("and fills the screen again at the next start", () => state().includes("_NET_WM_STATE_FULLSCREEN"));
  await quit();
});
