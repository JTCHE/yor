// What Chrome shows of its own over Cra's window: its toolbar, which most of it hangs from, is hidden.
import { existsSync } from "node:fs";
import { go, inPlace, out, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/ask"] = `<title>Ask</title><h1>needle</h1><p>needle</p><a id=file href="data:application/octet-stream,cra" download="cra-test.bin">file</a>
  <button id=full onclick="document.documentElement.requestFullscreen()">full</button><script>
  const where = () => { navigator.geolocation.getCurrentPosition(() => {}, () => {}); return true; };
  const state = async () => (await navigator.permissions.query({ name: "geolocation" })).state;
</script>`;

test("chrome_ui_test", async () => {
  const ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/ask");
  const ask = await page("/ask");
  await inPlace(ui, ask);

  await ask.eval("where()");
  await until("Cra asks for the page", () => ui.eval(`document.querySelector("[role=dialog] p")?.textContent === "Allow " + ${JSON.stringify(new URL(site).host)} + " to access your location?"`));
  await sleep(300);
  picture("permission");
  await ui.click("[role=dialog] .allow");
  await until("Allow allows", async () => (await ask.eval("state()")) === "granted");
  await until("and the question goes", () => ui.eval(`!document.querySelector("[role=dialog]")`));
  await ui.key("s", 83, { ctrl: true });
  await ask.eval("Notification.requestPermission(), true");
  await until("without the sidebar, a card", () => ui.eval(`!!document.querySelector(".card")`));
  await sleep(500);
  picture("card");
  await ui.click(".card button");
  await until("Not Now blocks", async () => (await ask.eval("Notification.permission")) === "denied");
  await ui.key("s", 83, { ctrl: true });
  await inPlace(ui, ask);

  await real("tap Control_L+f");
  await sleep(1000);
  for (const key of "needle") await real(`tap ${key}`);
  await sleep(1000);
  picture("find");
  await real("tap Escape");

  await ask.click("#file");
  const button = await ui.eval(`(({ x, y }) => ({ x: x + 16 + screenX + (outerWidth - innerWidth) / 2, y: y + 16 + screenY + (outerHeight - innerHeight) / 2 }))(document.querySelector("[aria-label=Library]").getBoundingClientRect())`);
  await real(`move ${button.x} ${button.y - 60}`);
  await real(`move ${button.x} ${button.y}`);
  await until("the Library button lists the download", () => ui.eval(`document.querySelector("ul.shown .row")?.textContent.includes("cra-test.bin")`));
  await until("the file is there", () => existsSync(`${process.env.HOME}/Downloads/cra-test.bin`));
  await until("with its picture", () => ui.eval(`document.querySelector("ul.shown img")?.naturalWidth > 0 || !!document.querySelector("ul.shown i")`));
  await sleep(300);
  picture("download");
  const menu = (row) => ui.eval(`(({ x, y }) => document.querySelector("ul.shown .row").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, clientX: x + 40, clientY: y + 10 })))(document.querySelector("ul.shown .row").getBoundingClientRect())`);
  await menu();
  await until("its menu renames it", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.startsWith("Rename"))`));

  ask.eval(`alert("Hello from the page")`).catch(() => {});
  await sleep(1000);
  picture("alert");
  await real("tap Return");
  await sleep(500);

  await ask.click("#full");
  await until("full screen is the page's alone", async () => (await ask.eval("innerWidth")) === 1240 && (await ask.eval("innerHeight")) === 800);
  await sleep(500);
  picture("full");
  await real("tap Escape");
  await inPlace(ui, ask);

  await ask.click("h1", "right");
  await sleep(1000);
  picture("menu");
  await real("tap Escape");
  await quit();
});
