// A window with no tab: the search in its middle, ready to type in, and nothing else; over a page Ctrl+T is Arc's bar.
import { go, page, pages, picture, real, shown, start, test, until } from "./browser.mjs";

Object.assign(pages, { "/one": "<title>One</title><h1>One</h1>" });

test("empty_test", async () => {
  const ui = await start();
  const has = (selector) => ui.eval(`!!document.querySelector(${JSON.stringify(selector)})`);
  const alone = async () => (await has(".home .bar input:focus")) && (await ui.eval(`document.querySelectorAll(".bar").length`)) === 1
    && !(await has(".home .mark, .home .corner, .home .tip, .home .ask, .home .site"));
  await until("a new window has the search alone, ready to type in", alone);
  await until("in the middle of the card", () => ui.eval(`(() => { const c = document.querySelector("main").getBoundingClientRect(), b = document.querySelector(".home .bar").getBoundingClientRect();
    return Math.abs(b.x + b.width / 2 - c.x - c.width / 2) < 2 && Math.abs(b.y + b.height / 2 - c.y - c.height * 0.45) < 2; })()`));
  picture("empty");
  await go(ui, "/one");
  await page("/one");
  await until("the page takes its place", async () => (await shown(ui)) === "One" && !(await has(".home")));
  await real("tap Control_L+t");
  await until("over a page, Arc's bar", async () => (await has(".bar input:focus")) && !(await has(".home")));
  await real("tap Escape");
  await until("which goes", async () => !(await has(".bar")));
  await real("tap Control_L+w");
  await until("the last tab closed: the search again", alone);
  await real("tap Escape");
  await until("at rest after Escape", () => has(".home .rest"));
  await real("tap o");
  await until("a letter starts it", () => ui.eval(`document.querySelector(".home .bar input")?.value.startsWith("o")`));
});
