// The bar above a page follows a page that changes its own colour, without a load; it stays as the page scrolls.
import { go, page, pages, picture, real, sleep, start, test, until } from "./browser.mjs";

pages["/follow"] = `<title>Follow</title><style>body{margin:0;background:#ffffff;height:4000px}header{background:#204060;height:60px}
  p{margin:0;height:3000px;background:#a03020}</style><header id=h></header>
  <button id=b style="position:fixed;left:0;top:100px;width:200px;height:200px" onclick="h.style.background='#108040'">Header</button><p></p>`;

test("follow_test", async () => {
  const ui = await start("--window-size=1100,760");
  const shown = () => ui.eval(`[...document.querySelectorAll("header[data-bar]")].map((e) => getComputedStyle(e).backgroundColor).join()`);
  const is = (what, colour) => until(what, async () => (await shown()).includes(colour));
  const set = (title, url) => ui.eval(`craEngine.send(JSON.stringify({ do: "setSetting", title: ${JSON.stringify(title)}, url: ${JSON.stringify(url)} }))`);
  await set("addressBarPlacement", "toolbar");
  await real("tap Control_L+t");
  await go(ui, "/follow");
  const site = await page("/follow");
  await is("the bar takes the page's colour", "rgb(32, 64, 96)");

  const at = await ui.eval(`(({ x, y }) => [screenX + x + 100, screenY + y + 200].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`);
  await real(`scroll ${at} 5`);
  await until("the page scrolled", () => site.eval("scrollY > 100"));
  await real(`click ${await ui.eval(`(({ x, y }) => [screenX + x + 400, screenY + y + 400].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`)}`);
  await sleep(1500);
  await is("scrolled and clicked, the bar keeps its colour", "rgb(32, 64, 96)");
  await site.eval("scrollTo(0, 0)");
  await sleep(300);

  await real(`click ${at}`);
  await is("a button changes the header, and the bar follows", "rgb(16, 128, 64)");
  await site.eval(`document.body.style.background = "#101010"; h.style.background = "#181818"`);
  await is("the site goes dark, and the bar follows", "rgb(24, 24, 24)");
  picture("dark");
  await site.eval(`history.pushState(null, "", "/next"); h.style.background = "#604080"`);
  await is("the site's next view has its own", "rgb(96, 64, 128)");
});
