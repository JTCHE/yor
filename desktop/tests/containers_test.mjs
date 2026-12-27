// Tab containers in the real browser: a tab moved to one by its menu has cookies of its own, beside the space's, after a restart too,
// and out of it the space's again; Clear Data… opens Chromium's page there.
import { go, inPlace, page, pages, picture, quit, real, sleep, start, test, until, visits } from "./browser.mjs";

const signs = (as) => `<title>In</title><h1>signed in</h1><script>document.cookie = "who=${as}; max-age=9999"</script>`;
pages["/first"] = signs("personal");
pages["/second"] = signs("work");
for (const name of ["one", "two", "three", "four"]) pages[`/${name}`] = `<title>${name}</title><p>${name}</p>`;
const came = (path) => visits[`127.0.0.1${path}`];
const send = (ui, command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
const choose = (ui, title) => until(`${title} is in the menu`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.replace("✓", "").trim() === ${JSON.stringify(title)}); b?.click(); return !!b; })()`));
const follow = (from, path) => from.eval(`setTimeout(() => { location.href = ${JSON.stringify(path)}; }, 0); 1`);

test("containers_test", async () => {
  let ui = await start();
  await sleep(500);
  await real("tap Control_L+t");
  await go(ui, "/first");
  await inPlace(ui, await page("/first"));
  delete visits["127.0.0.1/first"];

  await ui.click("nav .row .open[aria-current=page]", "right");
  await choose(ui, "Move to Container");
  await sleep(400);
  picture("menu");
  await choose(ui, "Work");
  await until("the tab loads again, signed out", () => came("/first") === "");
  await until("its row has the container's colour", () => ui.eval(`document.querySelectorAll("nav .row > .container").length === 1`));
  let within = await page("/first");
  await follow(within, "/second");
  within = await page("/second");
  await follow(within, "/one");
  within = await page("/one");
  await until("its sign-in is its own", () => came("/one") === "who=work");
  await inPlace(ui, within);
  picture("contained");

  await real("tap Control_L+t");
  await go(ui, "/two");
  const beside = await page("/two");
  if (came("/two") !== "who=personal") throw new Error(`a new tab has "${came("/two")}"`);
  console.log("ok: a new tab has the space's");
  await inPlace(ui, beside);

  await send(ui, { do: "openSettings", title: "containers" });
  await until("Settings lists them", () => ui.eval(`document.querySelectorAll("[role=dialog] .line input").length === 4`));
  await sleep(400);
  picture("settings");
  await ui.eval(`document.querySelector('[role=dialog] [aria-label="Clear Data… Work"]').click()`);
  await until("Clear Data… opens Chromium's page, in the container", () => ui.eval(`!document.querySelector("[role=dialog]") && document.querySelectorAll("nav .row > .container").length === 2`));
  await sleep(1500);
  picture("clear-data");
  await real("tap Control_L+w");

  await until("its tab is gone", () => ui.eval(`document.querySelectorAll("nav .row > .container").length === 1`));
  await ui.eval(`[...document.querySelectorAll("nav .row")].find((r) => r.querySelector(".container")).querySelector(".open").click()`);
  await until("the contained tab is chosen", () => ui.eval(`!!document.querySelector("nav .row:has(> .container) .open[aria-current=page]")`));
  await inPlace(ui, await page("/one"));
  await quit();

  ui = await start();
  delete visits["127.0.0.1/one"];
  const back = await page("/one");
  await follow(back, "/three");
  await until("after a restart it is still signed in there", () => came("/three") === "who=work");
  await inPlace(ui, await page("/three"));
  await ui.click("nav .row .open[aria-current=page]", "right");
  await choose(ui, "Move to Container");
  await choose(ui, "No Container");
  await until("out of it, it has the space's sign-in", () => came("/three") === "who=personal");
  await until("and no colour", () => ui.eval(`!document.querySelector("nav .row > .container")`));
  // A Little Window opened from a container's tab has its sign-in, and keeps it as a tab.
  await ui.click("nav .row .open[aria-current=page]", "right");
  await choose(ui, "Move to Container");
  await choose(ui, "Work");
  await until("back in the container", () => ui.eval(`!!document.querySelector("nav .row > .container")`));
  await until("signed in there", async () => (await (await page("/three")).eval("document.cookie")) === "who=work");
  delete visits["127.0.0.1/four"];
  const from = await page("/three");
  await from.eval(`document.body.insertAdjacentHTML("beforeend", "<a id=four href=/four style='position:fixed;left:40px;top:120px;font-size:30px'>four</a>")`);
  const at = await from.eval(`(() => { const r = document.querySelector("#four").getBoundingClientRect(); return [r.x + 10, r.y + 10]; })()`).then(async ([x, y]) => (await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX + r.x + ${x}, screenY + r.y + ${y}]; })()`)).map(Math.round).join(" "));
  await real("down Control_L");
  await real("down Alt_L");
  await real(`click ${at}`);
  await real("up Alt_L");
  await real("up Control_L");
  await until("Ctrl+Alt+click opens a Little Window, signed in as the container", () => came("/four") === "who=work");
  await quit();
});
