// Settings ▸ Design on real pages: the page's margin and corners, the sidebar on the right, a full screen window, faded tabs.
import { go, page, pages, picture, real, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = `<title>One</title><body style="margin:0;background:#ffe9c4"><h1>One</h1>`;
pages["/two"] = "<title>Two</title><h1>Two</h1>";

test("look_test", async () => {
  const ui = await start("--window-size=1000,700", "--window-position=100,50");
  for (const path of ["/one", "/two"]) { await ui.key("t", 84, { ctrl: true }); await go(ui, path); }
  const two = await page("/two");
  const [x, y] = await ui.eval("[screenX + (outerWidth - innerWidth) / 2, screenY + (outerHeight - innerHeight) / 2]");
  const to = (px, py = 300) => real(`move ${x + px} ${y + py}`);
  const set = (title, url) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify({ do: "setSetting", title, url }))})`);
  const perform = (title) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify({ do: "perform", title }))})`);
  const box = (what) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(what)})?.getBoundingClientRect(); return r && [r.x, r.y, r.width, r.height]; })()`);
  const wide = () => two.eval("innerWidth"), around = await ui.eval("innerWidth");

  const beside = await wide();
  await set("pageEdges", "0");
  await until("the page reaches the window's edges", async () => (await wide()) === beside + 10);
  await set("pageEdges", "4");
  await until("or is as far in as asked", async () => (await wide()) === beside + 6);
  await set("pageEdges", "10");
  await until("Arc's again", async () => (await wide()) === beside);

  await set("sidebarSide", "on");
  await until("the sidebar goes to the right", async () => (await box("aside"))[0] === around - (await box("aside"))[2]);
  await until("the page keeps its width", async () => (await box("main"))[0] === 10 && (await wide()) === beside);
  await sleep(300);
  picture("right");
  await perform("toggleSidebar");
  await until("hidden", async () => !(await box("aside")));
  await to(3);
  await sleep(500);
  if (await box("aside")) throw new Error("the left edge has nothing");
  await to(around - 3);
  await until("it comes out at the right", async () => !!(await box("aside.floating")));
  await sleep(500);
  const at = await box("aside.floating");
  if (at[0] + at[2] !== around - 5) throw new Error(`5 px in: ${at}`);
  await to(300);
  await until("and goes back", async () => !(await box("aside")));
  await set("sidebarSide", "off");

  // The page's bar hides until it is needed.
  await perform("toggleSidebar");
  await set("addressBarPlacement", "toolbar");
  await until("a bar above the page", async () => !!(await box("[data-bar]")));
  await sleep(500); // the window's buttons are in it by then
  const tall = () => two.eval("innerHeight"), under = await tall();
  await set("autoHideToolbar", "on");
  await to(700, 400);
  await until("away, and the page has its room but for the window's buttons", async () => !(await box("[data-bar]")) && (await tall()) === under + 10);
  const top = (await box("main"))[1];
  await to(700, top + 2);
  await until("the page's top brings it out", async () => !!(await box(".hang [data-bar]")));
  await sleep(300);
  picture("bar");
  if ((await tall()) !== under + 10) throw new Error("the page keeps its room");
  await to(700, 400);
  await until("and it goes", async () => !(await box("[data-bar]")));
  await set("autoHideToolbar", "off");
  await set("addressBarPlacement", "sidebar");
  await perform("toggleSidebar");

  // Dark websites: Blink draws a light page dark, and leaves one that is dark of its own as it is.
  const colour = async (tab) => {
    const { data } = await tab.send("Page.captureScreenshot", { format: "png" });
    return ui.eval(`(async () => { const i = new Image(); i.src = "data:image/png;base64,${data}"; await i.decode(); const c = document.createElement("canvas"); c.width = i.width; c.height = i.height;
      const g = c.getContext("2d"); g.drawImage(i, 0, 0); return g.getImageData(i.width - 20, i.height - 20, 1, 1).data[0]; })()`);
  };
  await perform("appearanceDark");
  if ((await colour(two)) < 250) throw new Error("a light page is light in the dark");
  await set("darkenWebsites", "on");
  await until("Dark websites draws it dark", async () => (await colour(two)) < 60);
  picture("dark");
  await perform("toggleDarkWebsiteForSite");
  await until("the site is kept light", async () => (await colour(two)) > 250);
  await perform("toggleDarkWebsiteForSite");
  await until("and no more", async () => (await colour(two)) < 60);
  await two.eval(`document.body.style.background = "#101820"`);
  await until("its own dark is left alone", async () => (await colour(two)) === 0x10);
  await two.eval(`document.body.style.background = ""`);
  await set("darkenWebsites", "off");
  await until("light again", async () => (await colour(two)) > 250);
  await perform("appearanceAutomatic");

  await ui.eval(`craEngine.send(JSON.stringify({ do: "fullScreenWindow" }))`);
  await until("the page has the whole screen", () => two.eval("innerWidth === screen.width && innerHeight === screen.height"));
  await real("move 1 300");
  await until("the hidden sidebar comes out over it", async () => !!(await box("aside.floating")));
  await sleep(400);
  picture("full");
  await perform("toggleSidebar");
  await until("docked, the page makes room", async () => (await two.eval("innerWidth")) < (await ui.eval("innerWidth")) - 200);
  if (await ui.eval(`!!document.querySelector("[data-caption]")`)) throw new Error("a full screen window has no buttons");
  await ui.eval(`craEngine.send(JSON.stringify({ do: "fullScreenWindow" }))`);
  await until("and back", async () => (await ui.eval("innerWidth")) === around);
});
