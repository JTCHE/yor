// Tabs, the command bar, pins, the switcher, a toast, the theme editor, and the session after a restart.
import { go, inPlace, list, page, pages, picture, quit, real, shown, site, sleep, start, test, titles, until } from "./browser.mjs";

Object.assign(pages, {
  "/one": `<title>Page One</title><h1>One</h1><a id=blank target=_blank href=/two>two</a><input id=field>`,
  "/two": `<title>Page Two</title><h1>Two</h1><script>addEventListener("keydown", (e) => { window.last = e.key; if (e.key === "k" && e.ctrlKey) e.preventDefault(); })</script>`,
  "/three": `<title>Page Three</title><h1 style="color:green">Three</h1>`,
});

// A page's window with no address yet, while the opener changes its own title: the shell tells the window its state in between.
pages["/slow"] = `<title>Slow</title><h1>Slow</h1><button id=open onclick="const w = window.open('about:blank'); setTimeout(() => { document.title = 'Changed' }, 300); setTimeout(() => { w.location = '/late' }, 900)">open</button>`;
pages["/late"] = "<title>Late</title><h1>Late</h1>";

test("browser_test", async () => {
  let ui = await start();
  picture("start");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  await until("its title is in the sidebar", async () => (await shown(ui)) === "Page One");
  await inPlace(ui, one);
  picture("page");

  await one.click("#blank");
  const two = await page("/two");
  await until("a link's new tab is shown", async () => (await shown(ui)) === "Page Two");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/slow");
  await (await page("/slow")).click("#open");
  await until("one that gets its address later too", async () => (await shown(ui)) === "Late");
  for (const left of ["Changed", "Page Two"]) {
    await ui.key("w", 87, { ctrl: true });
    await until(`and leaves ${left}`, async () => (await shown(ui)) === left);
  }
  await real("tap Control_L+k");
  await until("the page gets the keys Cra doesn't use", async () => (await two.eval("window.last")) === "k");
  await real("tap Control_L+t");
  await until("Ctrl+T in the page opens the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  picture("bar");
  await ui.key("Escape", 27);
  await until("Escape closes it", () => ui.eval(`!document.querySelector(".bar")`));

  await ui.click(`nav .row:not(.selected) .open`);
  await until("a click shows the other tab", async () => (await shown(ui)) === "Page One" && (await one.eval("document.visibilityState")) === "visible");
  await until("and hides the first", async () => (await two.eval("document.visibilityState")) === "hidden");
  await real("tap Control_L+w");
  await until("Ctrl+W closes it", async () => !(await titles(ui)).includes("Page One") && !(await list()).some((t) => t.url === `${site}/one`));
  await ui.key("T", 84, { ctrl: true, shift: true });
  await until("Ctrl+Shift+T brings it back", async () => (await shown(ui)) === "Page One");

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/three");
  await page("/three");
  await ui.key("d", 68, { ctrl: true });
  await until("Ctrl+D pins", () => ui.eval(`(() => { const line = document.querySelector("nav .line"); return [...document.querySelectorAll("nav .row .title")].some((e) => e.textContent === "Page Three" && line.compareDocumentPosition(e) & Node.DOCUMENT_POSITION_PRECEDING); })()`));
  await ui.key("t", 84, { ctrl: true });
  await until("the bar opens again", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "page tw" });
  await until("the bar finds an open tab", () => ui.eval(`[...document.querySelectorAll(".bar .row")].some((e) => e.textContent.includes("Page Two"))`));
  picture("search");
  await ui.key("Escape", 27);
  await ui.key("s", 83, { ctrl: true });
  await until("Ctrl+S hides the sidebar", () => ui.eval(`!document.querySelector("aside")`));
  picture("no-sidebar");
  await ui.key("s", 83, { ctrl: true });

  await until("the sidebar comes back", () => ui.eval(`!!document.querySelector("aside")`));

  // Ctrl+Tab from the page, which loses the keyboard to the switcher; letting go of Ctrl picks.
  await page("/three");
  await real("down Control_L");
  await real("tap Tab");
  await until("Ctrl+Tab held shows the switcher", () => ui.eval(`document.querySelectorAll("[role=option]").length >= 2`));
  await until("with the pages' pictures", () => ui.eval(`[...document.querySelectorAll("[role=option] img")].some((i) => i.naturalWidth > 100 && !i.hidden)`));
  await sleep(200);
  picture("switcher");
  await real("up Control_L");
  await until("letting go shows the tab before", async () => !(await ui.eval(`!!document.querySelector("[role=option]")`)) && (await shown(ui)) === "Page One");

  const again = await page("/one");
  await real("tap Control_L+Shift_L+c");
  await until("a toast says the address was copied", () => ui.eval(`document.querySelector("output")?.textContent.includes("Copied")`));
  await sleep(300);
  picture("toast");
  const field = await again.eval(`(({ x, y, width, height }) => ({ x: x + width / 2, y: y + height / 2 }))(document.querySelector("#field").getBoundingClientRect())`);
  const card = await ui.eval(`(({ x, y }) => ({ x: x + screenX + (outerWidth - innerWidth) / 2, y: y + screenY + (outerHeight - innerHeight) / 2 }))(document.querySelector("main").getBoundingClientRect())`);
  await real(`click ${Math.round(card.x + field.x)} ${Math.round(card.y + field.y)}`);
  await until("the page still takes a click under it", () => again.eval(`document.activeElement.id === "field"`));

  await ui.click("nav h1, h1", "right");
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.includes("Edit Theme Color")).click()`);
  await until("the theme editor opens", () => ui.eval(`!!document.querySelector("[aria-label='Edit Theme Color'] .swatch")`));
  const plain = await ui.eval(`document.querySelector(".ground").style.background`);
  await sleep(700); // it grows in
  await ui.click("[aria-label='Edit Theme Color'] .swatch:nth-child(8)");
  await until("the swatch is the colour", () => ui.eval(`document.querySelector("[aria-label='Hex color']").value === "#6CBAD9"`));
  await until("a swatch colours the window", async () => (await ui.eval(`document.querySelector(".ground:last-child").style.background`)) !== plain);
  await sleep(700);
  picture("theme");
  const dark = () => again.eval(`matchMedia("(prefers-color-scheme: dark)").matches`);
  const appearance = (n) => ui.eval(`document.querySelectorAll(".appearance button")[${n}].click()`);
  const system = await dark();
  await appearance(system ? 1 : 2);
  await until("the sun and the moon are the pages' too", async () => (await dark()) !== system);
  await appearance(0);
  await until("Auto gives them the system's back", async () => (await dark()) === system);
  await ui.key("Escape", 27);
  await until("Escape closes the editor", () => ui.eval(`!document.querySelector("[aria-label='Edit Theme Color']")`));

  const before = await until("the sidebar is back", () => titles(ui));
  await quit();
  ui = await start();
  await until("the session is back", async () => JSON.stringify(await titles(ui)) === JSON.stringify(before));
  await inPlace(ui, await page("/one"));
  picture("restored");
  await quit();
});
