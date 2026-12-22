// The hidden sidebar over the page, its edge, and the keyboard on its rows, with a real pointer and real keys.
import { go, page, pages, picture, quit, real, sleep, start, test, titles, until } from "./browser.mjs";

pages["/one"] = `<title>One</title><body style="margin:0;background:#ffe9c4"><h1>One</h1><script>window.n=0;addEventListener("mousedown",()=>n++)</script>`;
pages["/two"] = "<title>Two</title><h1>Two</h1>";

test("floating_test", async () => {
  const ui = await start("--window-size=1000,700", "--window-position=100,50");
  for (const path of ["/one", "/two"]) { await ui.key("t", 84, { ctrl: true }); await go(ui, path); }
  const two = await page("/two");
  const [x, y] = await ui.eval("[screenX + (outerWidth - innerWidth) / 2, screenY + (outerHeight - innerHeight) / 2]");
  const to = (px, py = 300) => real(`move ${x + px} ${y + py}`);
  const press = (px, py) => real(`click ${Math.round(x + px)} ${Math.round(y + py)}`);
  const out = () => ui.eval(`!!document.querySelector("aside.floating")`);
  const box = (what) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(what)})?.getBoundingClientRect(); return r && [r.x, r.y, r.width, r.height]; })()`);
  const wide = () => two.eval("innerWidth");

  const beside = await wide();
  await to(600);
  await real("tap Control_L+s");
  await until("Ctrl+S hides the sidebar", async () => !(await box("aside")));
  await until("the page takes its room", async () => (await wide()) > beside + 250);
  const full = await wide();
  // Its buttons stay at the window's top, and take the pointer there.
  const reload = await box(".nav.top [aria-label=Reload]");
  if (!reload || reload[1] < 0 || reload[1] + reload[3] > 32) throw new Error(`in the strip above the page: ${reload}`);
  picture("buttons");
  await two.eval("window.before = true");
  await press(reload[0] + reload[2] / 2, reload[1] + reload[3] / 2);
  await until("Reload works with the sidebar hidden", () => two.eval("window.before !== true && document.readyState === 'complete'"));
  if (await out()) throw new Error("and the sidebar stays in");
  await to(3);
  await until("it comes out at the window's edge", out);
  await sleep(500);
  const at = await box("aside");
  if (at[0] !== 5 || at[1] !== 5 || at[2] !== 328) throw new Error(`5 px in, as wide as it was: ${at}`);
  if ((await wide()) !== full) throw new Error("the page keeps its room");
  picture("out");
  await to(330 + 60);
  await sleep(300);
  if (!(await out())) throw new Error("it stays until 76 px past it");
  await to(330 + 90);
  await until("it goes back", async () => !(await box("aside")));

  // Its rows take the clicks, the page those beside it.
  await to(3);
  await until("out again", out);
  await sleep(400);
  const row = await ui.eval(`(() => { const r = [...document.querySelectorAll("nav .title")].find((e) => e.textContent === "One").getBoundingClientRect(); return [r.x + 20, r.y + 5]; })()`);
  await press(...row);
  const one = await page("/one");
  await until("a tab is chosen in it", () => one.eval(`document.visibilityState === "visible"`));
  if (!(await out())) throw new Error("under the pointer it stays");
  await press(700, 400);
  await until("a click beside it is the page's", () => one.eval("n === 1"));
  await until("and it goes back", async () => !(await box("aside")));

  await real("tap Control_L+space");
  await until("Ctrl+Space brings it out", out);
  await sleep(1200);
  if (!(await out())) throw new Error("with the pointer elsewhere, for 3 s");
  await until("then the pointer decides", async () => !(await out()));
  await real("tap Control_L+space");
  await until("out by key", out);
  await real("tap Escape");
  await until("Esc sends it back", async () => !(await out()));

  // With the address above the page the sidebar has no row on top: that bar has its buttons.
  const set = (title, url) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify({ do: "setSetting", title, url }))})`);
  await set("addressBarPlacement", "toolbar");
  await to(3);
  await until("out, its spaces at its top", async () => (await out()) && (await box("aside header"))?.[3] === 8 && !(await box("aside header .toggle")));
  await sleep(400);
  picture("headless");
  await set("addressBarPlacement", "sidebar");
  await until("with the address in it, the row is there", async () => (await box("aside header"))?.[3] === 44);
  await to(600);
  await until("in again", async () => !(await out()));

  // Docked from over the page.
  await to(3);
  await until("out", out);
  await real("tap Control_L+s");
  await until("Ctrl+S docks it", async () => !(await out()) && (await box("aside"))?.[0] === 0);
  await until("the page makes room", async () => (await one.eval("innerWidth")) === beside);
  await sleep(200);
  picture("docked");
  if (await ui.eval(`!!document.querySelector(".out")`)) throw new Error("the page is in front again");

  await real(`drag ${x + 326} ${y + 300} ${x + 276} ${y + 300}`);
  await real(`release ${x + 276} ${y + 300}`);
  await until("its edge is dragged", async () => (await box("aside"))[2] === 278);
  await real(`click ${x + 276} ${y + 300}`);
  await real(`click ${x + 276} ${y + 300}`);
  await until("two clicks give it 228", async () => (await box("aside"))[2] === 228);

  await real("tap Control_L+space");
  await until("docked, Ctrl+Space rings the open tab", () => ui.eval(`document.querySelector("nav .ringed .title")?.textContent === "One"`));
  picture("ring");
  await real("tap Up");
  await until("and the arrows walk", () => ui.eval(`document.querySelector("nav .ringed .title")?.textContent === "Two"`));
  await real("tap Return");
  await until("Return opens the row", () => two.eval(`document.visibilityState === "visible"`));

  // A window with no tab.
  await real("tap Control_L+s");
  await until("hidden", async () => !(await box("aside")));
  for (const left of [1, 0]) {
    await real("tap Control_L+w");
    await until(`${left} left`, async () => (await titles(ui)).length === left || (await ui.eval(`!document.querySelector("aside")`)) && left === 1);
  }
  await until("the sidebar is held out over an empty window", out);
  await set("addressBarPlacement", "toolbar");
  await until("with the address above the page, no row on top: its foot has the button that shows it", async () => (await box("aside header"))?.[3] === 8 && !!(await box("aside footer [aria-label='Show Sidebar']")));
  await sleep(300);
  picture("empty");
  await quit();

  const again = await start("--window-size=1000,700");
  await until("its width is kept", async () => (await again.eval(`document.querySelector("aside").getBoundingClientRect().width`)) === 228);
  await quit();
});
