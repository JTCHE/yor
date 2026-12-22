// Notify Me in the real browser: a page read with no window, with its profile's cookies, that opens nothing; compared here, and never sent to the
// local network by a redirect.
import { cookies, go, list, opened, pages, picture, site, start, test, until } from "./browser.mjs";

const port = new URL(site).port, home = `http://shop.example:${port}`;
const shoes = (price) => `<title>Shoes</title><script>document.cookie = "who=me; path=/"; open("/popup"); alert("Buy")</script>
  <main><h1>Red shoes</h1><p>For running on roads and on paths, with laces and a sole that lasts for years.</p><p>Price: <span id=p></span></p><script>setTimeout(() => { p.textContent = "${price}"; }, 50)</script></main>`;
Object.assign(pages, { "/start": `<title>Start</title><script>document.cookie = "who=me; path=/"</script><p>Start</p>`, "/shoes": shoes("$349.99"), "/popup": "<title>Popup</title>" });

test("watch_test", async () => {
  const ui = await start("--host-resolver-rules=MAP *.example 127.0.0.1");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const row = (name) => ui.eval(`[...document.querySelectorAll(".sheet .row")].find((r) => r.textContent.includes("${name}"))?.textContent ?? ""`);
  const press = (name) => ui.eval(`[...document.querySelectorAll(".sheet button")].find((b) => b.textContent.trim() === "${name}").click()`);
  await send({ do: "openSettings", title: "pages" });
  await send({ do: "setSetting", title: "notifyMe", url: "on" });
  await send({ do: "closeSettings" });
  await ui.key("t", 84, { ctrl: true });
  await go(ui, `${home}/start`);
  await until("a page of the shop is open", async () => (await list()).some((t) => t.url === `${home}/start` && t.title === "Start"));
  // The page that is watched is the tab's own: gone to the shoes only once the shop has its cookie.
  pages["/start"] = shoes("$349.99");
  await send({ do: "perform", title: "notifyMe" });
  await until("the popover asks", () => ui.eval(`!!document.querySelector("form input")`));
  picture("popover");
  const before = opened.length;
  await ui.send("Input.insertText", { text: "price below $300" });
  await ui.key("Enter", 13);
  await send({ do: "openSettings", title: "pages" });
  await send({ do: "setSetting", title: "watchedPages" });
  await until("the page is read, with no window", async () => (await row("Start")).includes("now watching"), 60000);
  if (cookies["shop.example/start"] !== "who=me") throw new Error(`cookies: ${cookies["shop.example/start"]}`);
  if (opened.slice(before).some((o) => o.endsWith("/popup"))) throw new Error("it opened a window");
  picture("watched");
  pages["/start"] = shoes("$279.99");
  await press("Check Now");
  await until("a lower price matches", async () => (await row("Start")).includes("$279.99, was $349.99"), 60000);
  picture("matched");
  pages["/start"] = { to: `http://127.0.0.1:${port}/shoes` };
  const asked = opened.length;
  await press("Check Now");
  await until("one that leads to this computer is not followed", async () => (await row("Start")).includes("led somewhere"), 60000);
  if (opened.slice(asked).some((o) => o === "127.0.0.1/shoes")) throw new Error("it was asked for");
  await press("Remove");
  await until("and it can be stopped", async () => !(await row("Start")));
});
