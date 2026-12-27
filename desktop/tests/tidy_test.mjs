// The broom beside Clear: six Today tabs, sorted into groups by a click, and Ctrl+Z has them loose again.
import { go, page, pages, picture, quit, site, sleep, start, test, titles, until } from "./browser.mjs";

const names = ["Best 4-Slice Toasters", "Lisbon in three days", "Toasters compared", "Cheap flights to Lisbon", "The toaster we like most", "Something else"];
names.forEach((name, i) => (pages[`/${i}`] = `<title>${name}</title>${name}`));

await test("tidy_test", async () => {
  const ui = await start();
  const offered = () => ui.eval(`!!document.querySelector("section:not([inert]) .tidy")`);
  for (let i = 0; i < names.length; i++) {
    if (i === 4 && (await offered())) throw new Error("Tidy is offered with four tabs");
    await ui.key("t", 84, { ctrl: true });
    await go(ui, `/${i}`);
    const opened = await page(`/${i}`);
    // Two addresses of this computer: a subject is one that tabs of several sites share.
    if (i % 3) await opened.eval(`location.replace(${JSON.stringify(`${site.replace("127.0.0.1", "localhost")}/${i}`)})`);
    await until(`${names[i]} is in the sidebar`, async () => (await titles(ui)).includes(names[i]));
  }
  await until("Tidy is offered once Today has six", offered);
  const spot = await ui.eval(`(() => { const r = document.querySelector("section:not([inert]) .tidy svg").getBoundingClientRect(); return { x: r.x + 7, y: r.y + 7 }; })()`);
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", x: 60, y: spot.y + 60 });
  await until("it shows with the pointer in the sidebar", () => ui.eval(`getComputedStyle(document.querySelector("section:not([inert]) .tidy")).opacity === "1"`));
  picture("offered");
  const at = await ui.eval(`(() => { const r = document.querySelector("section:not([inert]) .tidy").getBoundingClientRect(); return { x: r.x + 20, y: r.y + r.height / 2 }; })()`);
  for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) await ui.send("Input.dispatchMouseEvent", { type, ...at, button: "left", clickCount: 1 });
  await until("the line waves while it sorts", () => ui.eval(`!!document.querySelector("section:not([inert]) .wave")`));
  await sleep(300);
  picture("sweeping");
  const inside = () => ui.eval(`[...document.querySelectorAll("section:not([inert]) nav .row .title")].map((e) => e.textContent).join("|")`);
  await until("the tabs are in two groups", async () => { const all = await inside(); return /Toaster\|/.test(all) && /Lisbon\|/.test(all); });
  await until("and the line is straight again", () => ui.eval(`!document.querySelector("section:not([inert]) .wave, section:not([inert]) .tidy")`));
  picture("sorted");
  await ui.eval("document.activeElement?.blur()");
  await ui.key("z", 90, { ctrl: true });
  await until("Ctrl+Z has them loose again", async () => !/(^|\|)(Toaster|Lisbon)(\||$)/.test(await inside()));
  await until("and Tidy is offered again", offered);
  await quit();
});
