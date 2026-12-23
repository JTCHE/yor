// The interface's own process ends by itself, as when memory runs out: it comes back with its tabs, and the keys work.
import { Target, go, list, pages, picture, quit, real, site, sleep, start, test, titles, until } from "./browser.mjs";

pages["/one"] = `<!doctype html><title>One</title><body style="background: #fff">One`;
test("interface_gone_test", async () => {
  let ui = await start("--window-size=1100,720");
  await real("tap Control_L+t");
  await go(ui, `${site}/one`);
  await until("the tab is there", async () => (await titles(ui)).includes("One"));
  // With the bar over the page, which goes too.
  await real("tap Control_L+t");
  await until("the bar is open", () => ui.eval(`!!document.querySelector(".bar input")`));
  const { url } = (await list()).find((t) => t.url.startsWith("chrome://yor"));
  ui.send("Page.crash").catch(() => {});
  await sleep(1000);
  ui.socket.close();
  await until("the interface is back with its tab", async () => {
    const found = (await list()).find((t) => t.url === url);
    ui = found && (await Target.open(found.webSocketDebuggerUrl));
    const has = await Promise.race([ui?.eval(`!!document.querySelector("nav .title")`).catch(() => false), sleep(1000)]);
    if (!has) ui?.socket.close();
    return has;
  });
  await sleep(500);
  picture("back");
  if (await ui.eval(`!!document.querySelector(".bar input")`)) await real("tap Escape");
  await until("no bar", () => ui.eval(`!document.querySelector(".bar input")`));
  await real("tap Control_L+t");
  await until("Ctrl+T opens the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await quit();
});
