// Little Windows in the real browser: Ctrl+Alt+N's card grown into a window, a link's own, one another program opens, their
// pages sent to a space alive, and what closes by itself.
import { execFile } from "node:child_process";
import { go, list, out, page, pages, picture, quit, real, shown, site, sleep, start, Target, test, titles, until } from "./browser.mjs";

const place = "position:absolute;left:40px;top:";
Object.assign(pages, {
  "/source": `<title>Source</title><style>body{margin:0;background:#e8f0ff!important}</style><h1>Source</h1><a id=link href=/little style="${place}120px">a link</a>`,
  "/little": `<title>Little</title><style>body{margin:0;background:#ffe9d0!important}</style><h1>Little</h1><a id=here href=/here style="${place}120px">a link</a>
    <a id=blank target=_blank href=/here style="${place}170px">its own tab</a><a id=file download=file.txt href=/little style="${place}220px">a file</a>`,
  "/here": `<title>Here</title><h1>Here</h1>`, "/card": `<title>Card</title><h1>Card</h1>`, "/outside": `<title>Outside</title><h1>Outside</h1>`,
});
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));
const open = async (path) => (await list()).filter((t) => t.type === "page" && t.url === site + path).length;

test("little_test", async () => {
  const main = await start("--window-size=900,620");
  const known = [(await interfaces())[0].id];
  /** The next window's interface. */
  const another = () => until("a Little Window opens", async () => {
    const found = (await interfaces()).find((t) => !known.includes(t.id));
    if (!found) return false;
    const ui = await Target.open(found.webSocketDebuggerUrl);
    if (!(await ui.eval(`!!document.querySelector(".little")`))) return false;
    known.push(found.id);
    return ui;
  });
  const windows = (n) => until(`${n} window${n > 1 ? "s" : ""}`, async () => (await interfaces()).length === n);
  const at = (ui, selector) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  /** An element of the page, from where its interface has it. */
  const inside = async (ui, on, selector) => {
    const [x, y] = await on.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    return ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX + r.x + ${x}, screenY + r.y + ${y}].map(Math.round).join(" "); })()`);
  };
  const held = async (keys, spot) => { for (const k of keys) await real(`down ${k}`); await real(`click ${spot}`); for (const k of keys) await real(`up ${k}`); };
  const frame = (ui) => ui.eval("[screenX, screenY, innerWidth, innerHeight]");
  const room = await main.eval("[screen.availLeft, screen.availTop, screen.availWidth, screen.availHeight]");

  await main.key("t", 84, { ctrl: true });
  await go(main, "/source");
  const source = await page("/source");
  await until("a tab is shown", async () => (await shown(main)) === "Source");
  await sleep(700);

  // Wine's frame has 4 px of it, and a page there hears late where its window went. On Linux the frame's 4 px are around it.
  const wine = process.argv[2].endsWith("cra-in-wine"), rim = wine ? 4 : 0;

  // The card.
  await real("tap Control_L+Alt_L+n");
  let little = await another();
  await until("it is the card, 20 px into the top right corner", async () => {
    const [x, y, w, h] = await frame(little);
    if (w !== 490 - 2 * rim || h !== 329 - rim || x + w !== room[0] + room[2] - 20 + (wine ? -4 : 4) || y !== room[1] + 20) throw new Error(`${[x, y, w, h]} in ${room}`);
    return little.eval(`!!document.querySelector(".bar.card") && !document.querySelector("header, aside")`);
  });
  await sleep(500);
  picture("card");
  await until("with the keyboard", () => little.eval("document.hasFocus()"));
  await real("tap Escape");
  await windows(1);
  await real("tap Control_L+Alt_L+n");
  little = await another();
  await until("another", () => little.eval("document.hasFocus()"));
  await sleep(300);
  const [cx, cy, cw] = await frame(little);
  await go(little, "/card");
  const inCard = await page("/card");
  await until("it grows into its window from the same corner", async () => {
    const [x, y, w, h] = await frame(little);
    if (w <= 490 || h <= 329 || (!rim && Math.abs(x + w - cx - cw) > 1) || Math.abs(y - cy) > 1) throw new Error(`${[x, y, w, h]} from ${[cx, cy, cw]}`);
    return true;
  });
  const fits = (ui, on) => until("the page is under the strip, 1 px in", async () => {
    const [w, h] = (await frame(ui)).slice(2), size = await on.eval("[innerWidth, innerHeight, document.visibilityState]");
    if (size[0] !== w - 2 || size[1] !== h - 47 || size[2] !== "visible") throw new Error(`${size} in ${w} x ${h}`);
    return true;
  });
  await fits(little, inCard);
  await sleep(400);
  picture("window");
  if (rim) return quit(); // the rest is clicks by where the page says its window is
  await real(`click ${await at(little, "[aria-label='Copy URL']")}`);
  await until("Copy URL says so", () => little.eval(`document.querySelector("output")?.textContent === "Copied Current URL"`));
  picture("copied");
  await real("tap Control_L+w");
  await windows(1);
  await until("its tab never was in the sidebar", async () => (await titles(main)).join() === "Source" && (await open("/card")) === 0);

  // A link's.
  await held(["Control_L", "Alt_L"], await inside(main, source, "#link"));
  little = await another();
  let on = await page("/little");
  await fits(little, on);
  await until("a Ctrl+Alt-click opens one, and leaves the page", async () => (await open("/source")) === 1 && (await titles(main)).join() === "Source");
  await sleep(300);
  await held(["Control_L"], await inside(little, on, "#here"));
  await until("a Ctrl-click loads in it", async () => (await open("/here")) === 1 && (await open("/little")) === 0 && (await interfaces()).length === 2);
  await until("which brings Back", () => little.eval(`!!document.querySelector("[aria-label='Go Back']")`));
  await sleep(300);
  picture("back");
  await real(`click ${await at(little, "[aria-label='Go Back']")}`);
  on = await page("/little");
  await until("gone on the first page", () => little.eval(`!document.querySelector("[aria-label='Go Back']")`));
  await held(["Alt_L"], await inside(little, on, "#here"));
  await until("an Alt-click loads too, and downloads nothing", async () => (await open("/here")) === 1);
  await real("tap Alt_L+Left");
  on = await page("/little");
  await sleep(300);
  await real(`click ${await inside(little, on, "#blank")}`);
  await until("and a link that asks for a tab", async () => (await open("/here")) === 1 && (await interfaces()).length === 2);
  await real("tap Alt_L+Left");
  on = await page("/little");

  // Its page becomes a tab, as it is.
  await on.eval("window.mark = 7");
  await sleep(300);
  await real(`click ${await at(little, ".in")}`);
  await windows(1);
  await until("Open in makes it a tab", async () => (await shown(main)) === "Little" && (await titles(main)).length === 2);
  await until("the very same page", async () => (await on.eval("[window.mark, document.visibilityState].join()")) === "7,visible" && (await open("/little")) === 1);
  await sleep(300);
  picture("tab");

  // The menu, with two spaces.
  await main.eval(`craEngine.send(JSON.stringify({ do: "createSpace", title: "Work", emoji: "💼" }))`);
  await sleep(500);
  await main.eval(`craEngine.send(JSON.stringify({ do: "perform", title: "previousSpace" }))`);
  await until("back in the first", async () => (await shown(main)) === "Little");
  // Another program's link: the browser started again hands it over.
  execFile(process.argv[2], ["--no-first-run", site + "/outside"], { env: { ...process.env, CRA_DATA_DIR: `${out}/data` } }, () => {});
  little = await another();
  on = await page("/outside");
  await fits(little, on);
  await sleep(400);
  await real(`click ${await at(little, "[aria-label='More Spaces']")}`);
  await until("the menu lists the spaces, with its field ready", () => little.eval(`document.querySelectorAll("[role=option]").length === 2 && document.activeElement.ariaLabel === "Search Spaces" && document.hasFocus()`));
  await sleep(300);
  picture("menu");
  for (const key of ["w", "o", "r"]) await real(`tap ${key}`);
  await until("found by name", () => little.eval(`[...document.querySelectorAll("[role=option] .name")].map((e) => e.textContent).join() === "Work"`));
  await real("tap Return");
  await windows(1);
  await until("sent to that space", async () => (await shown(main)) === "Outside" && (await open("/outside")) === 1);
  await sleep(300);
  picture("sent");
  await quit();
});
