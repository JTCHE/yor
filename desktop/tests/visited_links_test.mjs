// A link opened over its page, in a Peek, a Little Window or Split View, turns the visited colour on the page it was clicked on, as one
// opened in a tab does: Chromium keeps visited links apart by the page they are on.
import { inflateSync } from "node:zlib";
import { go, page, pages, picture, quit, real, shown, sleep, start, test, until } from "./browser.mjs";

const names = ["tab", "peek", "split", "little", "never"];
pages["/links"] = `<title>Links</title><style>body{margin:0;background:#fff!important}a{position:absolute;left:40px;width:200px;height:60px;font-size:0;background:#f00!important}a:visited{background:#0f0!important}</style>
  ${names.map((name, i) => `<a id=${name} href="/seen?n=${name}" style="top:${40 + i * 90}px">${name}</a>`).join("")}`;
for (const name of names) pages[`/seen?n=${name}`] = `<title>Seen ${name}</title><h1>${name}</h1>`;

// promise: #2609
test("visited_links_test", async () => {
  const ui = await start("about:blank");
  await go(ui, "/links");
  const links = await page("/links");
  await until("its tab is shown", async () => (await shown(ui)) === "Links");
  await sleep(300);
  /** What the page draws, which its own scripts can't read: one pixel of it. */
  const colour = async (name) => {
    const y = 40 + names.indexOf(name) * 90 + 30;
    const { data } = await links.send("Page.captureScreenshot", { format: "png", clip: { x: 140, y, width: 1, height: 1, scale: 1 } });
    const png = Buffer.from(data, "base64"), parts = [];
    for (let at = 8; at < png.length; at += 12 + png.readUInt32BE(at)) if (png.toString("latin1", at + 4, at + 8) === "IDAT") parts.push(png.subarray(at + 8, at + 8 + png.readUInt32BE(at)));
    const [, r, g] = inflateSync(Buffer.concat(parts));
    return g > 200 && r < 60 ? "green" : r > 200 && g < 60 ? "red" : `${r},${g}`;
  };
  let bar = 0;
  const at = async (name) => {
    const [left, top] = await ui.eval(`(({ x, y }) => [screenX + x, screenY + y])(document.querySelector("main").getBoundingClientRect())`);
    return `${Math.round(left + 140)} ${Math.round(top + bar + 40 + names.indexOf(name) * 90 + 30)}`;
  };
  const with_ = async (key, name) => { const to = await at(name); await real(`down ${key}`); await real(`click ${to}`); await real(`up ${key}`); };
  for (const name of names) if ((await colour(name)) !== "red") throw new Error(`${name} is ${await colour(name)} already`);

  await with_("Control_L", "tab");
  await page("/seen?n=tab");
  await until("one opened in a tab turns, as Chromium has it", async () => (await colour("tab")) === "green");

  await with_("Shift_L", "peek");
  await page("/seen?n=peek");
  await until("one opened in a Peek turns too", async () => (await colour("peek")) === "green");
  await real("tap Escape");
  await until("the Peek closes", () => ui.eval(`!document.querySelector("[data-peek]")`));
  await sleep(400);

  // The page menu's own rows, after "Open Link in New Tab" and "Open Link in New Window".
  const menu = async (name, down) => { await real(`menu ${await at(name)}`); await sleep(500); for (let i = 0; i < down; i++) await real("tap Down"); await real("tap Return"); await page(`/seen?n=${name}`); };
  await menu("split", 3);
  await until("and one in Split View", async () => (await colour("split")) === "green");
  bar = 32;   // The pane's own, now that there are two.
  await menu("little", 4);
  await until("and one in a Little Window", async () => (await colour("little")) === "green");
  if ((await colour("never")) !== "red") throw new Error("one nobody opened turned");
  picture("visited");
  await quit();
});
