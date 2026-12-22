// Arc's developer bar over a page of this computer: its height, its tools, its address edited in place, and the way its site refreshes.
import { asked, go, page, pages, picture, real, sleep, start, target, test, until } from "./browser.mjs";

Object.assign(pages, { "/work": "<title>Work</title><p>Work</p>" });

test("developer_test", async () => {
  const ui = await start("--window-size=1200,820");
  await real("tap Control_L+t");
  await go(ui, "/work");
  const work = await page("/work");
  await until("a page of this computer has the developer bar", () => ui.eval(`!!document.querySelector("[data-bar] [data-glyph=info]")`));
  await until("40 px of it", () => ui.eval(`document.querySelector("[data-bar]").getBoundingClientRect().height === 40`));
  await until("over the page, not on it", async () => (await ui.eval(`Math.round(document.querySelector("main").getBoundingClientRect().height)`)) - 40 === (await work.eval("innerHeight")));
  await until("in its own type", () => ui.eval(`document.fonts.check("500 13px Inconsolata") && [...document.fonts].some((f) => f.family === "Inconsolata" && f.status === "loaded")`));
  picture("bar");

  const at = (what) => ui.eval(`(({ x, y, width, height }) => [screenX + x + width / 2, screenY + y + height / 2].map(Math.round).join(" "))(document.querySelector('${what}').getBoundingClientRect())`);
  await real(`click ${await at('[aria-label="Extensions"]')}`);
  await until("the puzzle piece lists the extensions", () => ui.eval(`!!document.querySelector("[role=dialog][aria-label=Extensions] .act")`));
  await until("its arrow under the puzzle piece", () => ui.eval(`(() => { const mid = (s) => { const r = document.querySelector(s).getBoundingClientRect(); return r.x + r.width / 2; }; return Math.abs(mid("[role=dialog][aria-label=Extensions] .arrow") - mid("[data-bar-extensions]")) < 1; })()`));
  await sleep(200);
  picture("extensions");
  await real("tap Escape");
  await until("closed", () => ui.eval(`!document.querySelector("[role=dialog][aria-label=Extensions]")`));

  await real(`click ${await at('[data-bar] [aria-label="Address"]')}`);
  await until("a click edits the address", () => ui.eval(`document.activeElement?.matches("[data-bar] input")`));
  await real("tap End");
  await real("tap BackSpace");
  await until("its first change drops the suggestions, the keys going on there", () => ui.eval(`!!document.querySelector(".bar.toolbar input") && document.activeElement?.matches(".bar.toolbar input") && document.activeElement.value.endsWith("/wor")`));
  await sleep(200);
  picture("suggestions");
  await real("tap Escape");
  await until("Escape puts it back", () => ui.eval(`!document.querySelector(".bar.toolbar") && document.querySelector('[data-bar] [aria-label="Address"]').textContent.endsWith("/work")`));

  await real(`click ${await at('[aria-label="Refresh Options"]')}`);
  await until("the sidebar's refresh has a menu", () => ui.eval(`document.body.textContent.includes("Refresh (Ignore Cache)")`));
  const before = asked.length;
  await ui.eval(`[...document.querySelectorAll("[role^=menuitem]")].find((e) => e.textContent.includes("Refresh (Ignore Cache)")).click()`);
  await until("which refreshes without the cache", () => asked.slice(before).some((a) => JSON.stringify(a).includes("/work")));

  const tools = () => target((url) => url.startsWith("devtools://"));
  await real(`click ${await at('[aria-label="Toggle Network Panel"]')}`);
  const front = await until("Network opens the tools", tools);
  await until("on that panel", () => front.eval(`document.querySelector(".main-tabbed-pane")?.shadowRoot.querySelector(".tabbed-pane-header-tab.selected")?.id === "tab-network"`));
  await sleep(500);
  picture("network");
  await real(`click ${await at('[aria-label="Toggle Network Panel"]')}`);
  await until("and closes them", async () => !(await tools()));
});
