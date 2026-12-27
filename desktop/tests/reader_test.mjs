// Reader over a page: its article alone, on its own ground, with none of the site's styles or scripts; find, links and Escape as on the page.
import { go, page, pages, picture, real, sleep, start, test, until } from "./browser.mjs";

const text = "The lamp turned all night over the rocks, and the keeper wrote down each ship that passed. ".repeat(4);
Object.assign(pages, {
  "/article": `<title>Lighthouses</title><style>* { color: lime !important; font-size: 40px !important } </style><nav>Menu Home About</nav>
    <article><h1>The last keepers</h1><p><a id=l href="/next">${text.slice(0, 40)}</a></p>${`<p onclick="window.hits=1">${text}</p>`.repeat(20)}</article>
    <script>onkeydown = (e) => { window.last = e.key; };</script>`,
  "/next": "<title>Next</title><p>Next</p>", "/empty": "<title>Empty</title>",
});

test("reader_test", async () => {
  const ui = await start("--window-size=1200,820");
  const at = async (x, y) => (await ui.eval(`(({ x, y }) => [screenX + x + ${x}, screenY + y + ${y}].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`));
  const middle = async () => (await ui.eval(`(({ x, y, width }) => [screenX + x + width / 2, screenY + y + 300].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`));
  await real("tap Control_L+t");
  await go(ui, "/article");
  const article = await page("/article");
  const over = () => article.eval(`document.documentElement.lastElementChild.matches("div[role=article]:popover-open")`);
  await sleep(500);
  await real(`click ${await middle()}`);
  await real("tap Control_L+Alt_L+r");
  await until("Ctrl+Alt+R lays the article over its page", over);
  await until("with its two buttons", () => ui.eval(`!!document.querySelector('[aria-label="Reader Settings"]')`));
  await until("on Reader's ground, to the edges", () => article.eval(`(() => { const e = document.documentElement.lastElementChild, r = e.getBoundingClientRect(); return r.x === 0 && r.y === 0 && r.height === innerHeight && ["rgb(251, 250, 248)", "rgb(28, 28, 30)"].includes(getComputedStyle(e).backgroundColor); })()`));
  await sleep(400);
  picture("reader");

  await ui.click('[aria-label="Reader Settings"]');
  await until("Aa opens", () => ui.eval(`!!document.querySelector("[role=dialog] [role=radio]")`));
  await sleep(300);
  picture("settings");
  // Another size keeps the line one was reading at the top.
  const scrolled = () => article.eval("document.documentElement.lastElementChild.scrollTop");
  await article.eval("document.documentElement.lastElementChild.scrollTop = 900");
  await ui.click('[aria-label="Larger Text"]');
  await until("larger text goes on from the same line, further down", async () => (await scrolled()) > 910);
  const larger = await scrolled();
  await ui.click('[aria-label="Smaller Text"]');
  await until("and back", async () => Math.abs((await scrolled()) - 900) < 40 && larger < 2000);
  await article.eval("document.documentElement.lastElementChild.scrollTop = 0");
  await ui.eval(`[...document.querySelectorAll("[role=radio]")].find((e) => e.textContent.trim() === "Sepia").click()`);
  await until("Sepia colours the page", () => article.eval(`getComputedStyle(document.documentElement.lastElementChild).backgroundColor === "rgb(245, 236, 217)"`));
  await ui.eval(`document.querySelector("[role=dialog]").dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }))`);
  await until("Escape closes Aa alone", async () => await ui.eval(`!document.querySelector("[role=dialog]")`) && await over());
  picture("sepia");

  await article.eval(`document.documentElement.lastElementChild.remove()`);
  await until("a page that takes it away gets it again", over);

  await until("without the page's scroll bar", () => article.eval(`document.documentElement.clientWidth === innerWidth`));
  await article.eval("window.hits = 0");
  await real(`click ${await at(200, 450)}`);
  await sleep(200);
  if (await article.eval("window.hits")) throw new Error("a click on the article ran the site's script");
  await real("tap Escape");
  await until("Escape shows the page again", async () => !(await article.eval(`!!document.querySelector("div[role=article]")`)));
  if (await article.eval(`window.last === "Escape"`)) throw new Error("the page heard the Escape that closed Reader");

  await real("tap Control_L+Alt_L+r");
  await until("again", over);
  await real(`click ${await at(200, 172)}`);
  await page("/next");
  await until("another page ends it", () => ui.eval(`!document.querySelector('[aria-label="Reader Settings"]')`));

  await real("tap Control_L+t");
  await go(ui, "/empty");
  await page("/empty");
  await sleep(500);
  await real("tap Control_L+Alt_L+r");
  await until("a page with no article says so", () => ui.eval(`document.querySelector("output")?.textContent === "No article to read on this page"`));
});
