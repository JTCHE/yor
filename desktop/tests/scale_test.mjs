// The sidebar's button and the Library's, clicked with the pointer over a page. Under CHROME_FLAGS="--no-sandbox
// --force-device-scale-factor=1.5" they are a laptop's: the page's card moves by parts of a pixel.
import { page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = "<title>First page</title><body style='background:#cde'><h1>One</h1>";

test("scale_test", async () => {
  const ui = await start("--window-size=780,500");
  await real("tap Control_L+t");
  await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: `${site}/one` });
  await sleep(300);
  await real("tap Return");
  await page("/one");
  await sleep(800);
  picture("before");
  const click = async (selector) => {
    const [x, y] = await ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(), d = devicePixelRatio, w = (outerWidth - innerWidth) / 2;
      return [(screenX + w + r.x + r.width / 2) * d, (screenY + outerHeight - innerHeight - w + r.y + r.height / 2) * d].map(Math.round); })()`);
    console.log(selector, x, y);
    await real(`move ${x - 2} ${y}`);
    await real(`click ${x} ${y}`);
  };
  console.log(await ui.eval(`[...document.querySelectorAll("button")].map((b) => b.getAttribute("aria-label") ?? b.title).join(" | ")`));
  await click(`[aria-label="Hide Sidebar"], [aria-label="Toggle Sidebar"], [aria-label*="idebar"]`);
  await until("a click hides the sidebar", () => ui.eval(`!document.querySelector("aside")`));
  await sleep(700);
  picture("hidden");
  // To the edge, where the sidebar floats out, down it with a rest on what has a tooltip, and off it again.
  for (const at of ["120 60", "21 200", "21 400", "60 300", "60 60", "120 45", "300 300", "700 300"]) { await real(`move ${at}`); await sleep(900); }
  await until("the page is still there", () => ui.eval("true"));
  await real("tap Control_L+s");
  await until("it comes back", () => ui.eval(`!!document.querySelector("aside")`));
  await sleep(1200);
  await click(`[aria-label="Library"]`);
  await until("a click opens the Library", () => ui.eval(`!!document.querySelector("aside[aria-label=Library]")`));
  await sleep(1500);
  picture("library");
  await quit();
});
