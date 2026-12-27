// A space locked on a Mac: its page and tabs are out of sight, the lock and its button in their place, and the password brings the
// page back as it was.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { out, page, pages, picture, quit, real, site, sleep, start, target, test, until } from "./browser.mjs";

pages["/plans"] = `<title>Secret plans</title><h1>Secret plans</h1><script>window.kept = Math.random()</script>`;

test("locked_space_test", async () => {
  process.env.CRA_TEST_UNLOCK = "no";
  let ui = await start("--window-size=1000,800");
  await real("tap Control_L+t");
  await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: `${site}/plans` });
  await sleep(500);
  await real("tap Return");
  (await page("/plans")).socket.close();
  await sleep(1000);
  await quit();

  const file = `${out}/data/sidebar.json`, sidebar = JSON.parse(readFileSync(file, "utf8"));
  for (const space of sidebar.spaces) space.locked = true;
  writeFileSync(file, JSON.stringify(sidebar));
  const locked = () => ui.eval(`[...document.querySelectorAll("[data-locked]")].filter((e) => e.getBoundingClientRect().height > 100).length`);
  const button = `main [data-locked] button`;

  ui = await start("--window-size=1000,800");
  await until("a lock for the tabs and one for the page", async () => (await locked()) === 2);
  if ((await ui.eval(`document.body.textContent`)).includes("Secret")) throw new Error("its tab shows");
  if (await target((url) => url.endsWith("/plans"))) throw new Error("its page is loaded");
  await sleep(500);
  picture("locked");
  await ui.click(button);
  await sleep(700);
  if ((await locked()) !== 2) throw new Error("a wrong password opened it");
  // A released shell takes no answer from here: it asks the computer, which has nothing to ask with.
  const released = (await ui.eval(`document.body.textContent`)).includes("can’t ask for your password");
  await quit();

  process.env.CRA_TEST_UNLOCK = "yes";
  ui = await start("--window-size=1000,800");
  await until("the lock again", async () => (await locked()) === 2);
  await ui.click(button);
  if (released) {
    await until("it asks the computer all the same", async () => (await ui.eval(`document.body.textContent`)).includes("can’t ask for your password"));
    if ((await locked()) !== 2 || (await target((url) => url.endsWith("/plans")))) throw new Error("the environment opened a released Yor");
    console.log("a released shell: SHELL_CONFIG=debug scripts/assemble-desktop-linux.sh for the rest");
    return quit();
  }
  let plans = await page("/plans");
  const kept = await plans.eval("kept");
  plans.socket.close();
  await until("the tabs are back", async () => !(await locked()) && (await ui.eval(`document.querySelector("nav").textContent`)).includes("Secret plans"));
  await sleep(500);
  picture("open");
  await ui.eval(`document.querySelector("header .name, .name").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, clientX: 80, clientY: 60 }))`);
  await until("Lock Space Now", () => ui.eval(`(() => { const row = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.includes("Lock Space Now")); row?.click(); return !!row; })()`));
  await until("it is locked", async () => (await locked()) === 2);
  await sleep(700);
  picture("locked-again");
  await ui.click(button);
  plans = await page("/plans");
  if ((await plans.eval("kept")) !== kept) throw new Error("the page was loaded again");
  await quit();
});
