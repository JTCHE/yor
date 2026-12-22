// Live folders in the real browser: a feed made a folder from the space's menu, its story opened, refreshed, still there after a
// restart, and deleted. The feed is this test's own, asked for with the person's cookies.
import { createServer } from "node:http";
import { picture, quit, sleep, start, test, until } from "./browser.mjs";

let stories = 1, cookie = "";
const server = createServer((request, response) => {
  const at = `http://127.0.0.1:${server.address().port}`;
  if (request.url === "/feed.xml") cookie = request.headers.cookie ?? "";
  if (request.url === "/feed.xml") return response.end(`<?xml version="1.0"?><rss version="2.0"><channel><title>The News</title>${Array.from({ length: stories }, (_, n) =>
    `<item><title>Story ${n + 1}</title><link>${at}/story/${n + 1}</link><pubDate>Mon, 0${n + 1} Jun 2026 10:00:00 GMT</pubDate></item>`).join("")}</channel></rss>`);
  response.setHeader("Content-Type", "text/html");
  response.setHeader("Set-Cookie", "who=me; SameSite=Strict; HttpOnly; Max-Age=3600");
  response.end(`<title>Page of ${request.url}</title>`);
});

test("livefolders_test", async () => {
  await new Promise((ready) => server.listen(0, "127.0.0.1", ready));
  const feed = `http://127.0.0.1:${server.address().port}/feed.xml`;
  let ui = await start();
  const choose = (title) => until(`the menu has ${title}`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === ${JSON.stringify(title)}); b?.click(); return !!b; })()`));
  const rows = () => ui.eval(`JSON.stringify([...document.querySelectorAll("nav .row .title")].map((e) => e.textContent))`).then(JSON.parse);
  const has = (title) => until(`${title} is in the sidebar`, async () => (await rows()).includes(title));

  await until("the plugins are read", async () => {
    await ui.click("h1", "right");
    if (await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.trim() === "Live Folders")`)) return true;
    await ui.key("Escape", 27);
    return false;
  });
  await choose("Live Folders");
  await sleep(200);
  picture("kinds");
  await choose("RSS Feed…");
  await until("the sheet asks for the feed", () => ui.eval(`document.querySelector("[role=alertdialog] input")?.placeholder === "https://example.com/feed.xml"`));
  await sleep(300);
  picture("sheet");
  await ui.send("Input.insertText", { text: feed });
  await ui.key("Enter", 13);
  await has("The News");
  await has("Story 1");
  await until("both with the plugin's icon", () => ui.eval(`!!document.querySelector("nav .folder .front [data-plugin='cra.rss']") && !!document.querySelector("nav .row:not(.folder) [data-plugin='cra.rss']")`));
  // Drawn, not only there: the mask is let through by the page's own policy.
  picture("folder");
  await ui.eval(`[...document.querySelectorAll("nav .row .open")].find((e) => e.textContent.includes("Story 1")).click()`);
  await until("its page opens and it keeps the story's name", () => ui.eval(`document.querySelector("nav .row.selected .title")?.textContent === "Story 1"`));

  stories = 2;
  await ui.click("nav .row.folder", "right");
  await choose("RSS Feed");
  await choose("Item Limit");
  await sleep(200);
  picture("menu");
  await choose("10 items");
  await has("Story 2");
  if (cookie !== "who=me") throw new Error(`asked as the person, whose cookie the story's page left: ${cookie}`);
  await sleep(700);
  await quit();

  ui = await start();
  await has("Story 2");
  await ui.click("nav .row.folder", "right");
  await choose("Delete Live Folder");
  await until("it asks first", () => ui.eval(`document.querySelector("[role=alertdialog] h2")?.textContent === "Delete your The News Live Folder?"`));
  await ui.key("Enter", 13);
  await until("then it is gone", async () => !(await rows()).includes("The News"));
  await quit();
  server.close();
});
