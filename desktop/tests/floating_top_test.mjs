// The hidden sidebar held out over a page's bar, which moves the window: not where the sidebar's favorites are above it.
import { go, page, pages, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = "<title>One</title><h1>One</h1>";
pages["/two"] = "<title>Two</title><h1>Two</h1>";

test("floating_top_test", async () => {
  const ui = await start("--window-size=1000,700", "--window-position=100,50");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const box = (what) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(what)})?.getBoundingClientRect(); return r && [r.x, r.y, r.width, r.height]; })()`);
  const [x, y] = await ui.eval("[screenX + (outerWidth - innerWidth) / 2, screenY + (outerHeight - innerHeight) / 2]");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  await send({ do: "perform", title: "favoriteTab" });
  await until("a favorite", () => box("aside .favorites [data-tile]"));
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/two");
  const two = await page("/two");
  await until("another tab is open", () => two.eval(`document.visibilityState === "visible"`));
  await send({ do: "setSetting", title: "addressBarPlacement", url: "toolbar" });
  await real(`move ${x + 600} ${y + 300}`);
  await send({ do: "perform", title: "toggleSidebar" });
  await until("the sidebar is away", async () => !(await box("aside")));
  await real(`move ${x + 3} ${y + 300}`);
  await until("out over the page's bar, with no row on top", async () => !!(await box("aside.floating")) && (await box("aside header"))?.[3] === 8);
  await sleep(600);
  picture("out");
  const [left, top, width, height] = await box("aside .favorites [data-tile]");
  for (const down of [4, height / 2 - 2]) {
    await real(`click ${Math.round(x + left + width / 2)} ${Math.round(y + top + down)}`);
    await until(`a click ${Math.round(down)} px down the favorite opens it`, () => one.eval(`document.visibilityState === "visible"`));
    await ui.eval(`[...document.querySelectorAll("nav .title")].find((e) => e.textContent === "Two").click()`);
    await until("back to the other", () => two.eval(`document.visibilityState === "visible"`));
  }
  // The bar beside it still moves the window.
  const before = await ui.eval("[screenX, screenY]");
  await real(`drag ${x + 700} ${y + 14} ${x + 740} ${y + 44}`);
  await real(`release ${x + 740} ${y + 44}`);
  await until("the window's top beside it moves the window", async () => { const now = await ui.eval("[screenX, screenY]"); return now[0] > before[0] + 10 && now[1] > before[1] + 10; });
  await quit();
});
