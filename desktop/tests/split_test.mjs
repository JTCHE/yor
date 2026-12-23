// Split View in the real browser: two live pages beside each other, clicked, typed in, resized, dragged into and taken apart,
// with a person's own pointer.
import { go, list, page, pages, picture, quit, real, shown, site, sleep, start, target, test, until } from "./browser.mjs";

const filler = (name, colour, more = "") => `<title>${name}</title><style>body{margin:0}header{background:${colour};height:60px}</style><header></header><h1>${name}</h1>${more}`;
Object.assign(pages, {
  "/left": filler("Left", "#204060", `<button id=hit onclick="window.hits=(window.hits??0)+1" style="width:200px;height:60px">Hit</button><p><input id=field><p><select id=pick><option>a<option>b<option>c</select><p><a id=go href=/linked>link</a>`),
  "/right": filler("Right", "#a03020", `<input id=field><p><button id=full onclick="document.body.requestFullscreen()" style="width:200px;height:60px">Full</button>`),
  "/third": filler("Third", "#208040"),
  "/linked": filler("Linked", "#ffffff"),
});

test("split_test", async () => {
  let ui = await start();
  /** The middle of an element of `on`, on the screen. */
  const place = (on, selector, across = 0.5, down = 0.5) => on.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + r.width * ${across}, screenY + r.y + r.height * ${down}].map(Math.round).join(" "); })()`);
  // A page's own place on the screen is its pane's, whatever window.screenX says.
  const inPane = async (on, name, selector) => {
    const [x, y] = await on.eval(`(({ x, y, width, height }) => [x + width / 2, y + height / 2])(document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect())`);
    const pane = await ui.eval(`(() => { const p = [...document.querySelectorAll("[data-pane]")].find((e) => e.ariaLabel === ${JSON.stringify(name)}).getBoundingClientRect(); return [screenX + p.x, screenY + p.y + 32]; })()`);
    return `${Math.round(pane[0] + x)} ${Math.round(pane[1] + y)}`;
  };
  const focused = () => ui.eval(`document.querySelector("[data-pane][aria-current]")?.ariaLabel ?? ""`);
  const names = () => ui.eval(`[...document.querySelectorAll("[data-pane]")].map((e) => e.ariaLabel)`);
  const size = (on) => on.eval(`[innerWidth, innerHeight, document.visibilityState]`);
  /** Each page is as big as its pane under the bar, and seen. */
  const fits = (what, all) => until(what, async () => {
    for (const [name, on] of Object.entries(all)) {
      const pane = await ui.eval(`(() => { const r = [...document.querySelectorAll("[data-pane]")].find((e) => e.ariaLabel === ${JSON.stringify(name)}).getBoundingClientRect(); return [r.width, r.height - 32]; })()`);
      const [w, h, seen] = await size(on);
      if (seen !== "visible" || Math.abs(pane[0] - w) > 1 || Math.abs(pane[1] - h) > 1) throw new Error(`${name}: pane ${pane}, page ${w} ${h} ${seen}`);
    }
    return true;
  });

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/left");
  const left = await page("/left");
  await until("its tab is shown", async () => (await shown(ui)) === "Left");
  await real("tap Control_L+Alt_L+Shift_L+equal");
  await until("Add Split View from the page: an empty pane and the bar", () => ui.eval(`!!document.querySelector("[data-pane].empty") && !!document.querySelector(".bar input")`));
  picture("empty-pane");
  await ui.key("Escape", 27);
  await until("Escape takes it away", async () => (await names()).length === 0);

  await real("tap Control_L+Alt_L+Shift_L+equal");
  await go(ui, "/right");
  const right = await page("/right");
  await until("the page typed fills the pane", async () => (await names()).join() === "Left,Right" && (await focused()) === "Right");
  await fits("both pages are seen, each in its pane", { Left: left, Right: right });
  await until("the bars take the pages' colours", () => ui.eval(`[...document.querySelectorAll("[data-pane] header")].map((e) => getComputedStyle(e).backgroundColor).join() === "rgb(32, 64, 96),rgb(160, 48, 32)"`));
  await sleep(300);
  picture("two-panes");
  // The address's bar is over the pane it edits (#2320): to the right of the window's middle here.
  await real("tap Control_L+l");
  await until("Ctrl+L opens over the pane on the right", () => ui.eval(`(() => { const b = document.querySelector(".bar.paned")?.getBoundingClientRect(); return !!b && b.x + b.width / 2 > innerWidth / 2 + 20 && b.right <= innerWidth - 79; })()`));
  await sleep(300);
  picture("address-over-pane");
  await real("tap Escape");
  await until("Escape closes it", () => ui.eval(`!document.querySelector(".bar input")`));

  await real(`click ${await inPane(left, "Left", "#hit")}`);
  await until("one click in the other pane gives it the focus and presses its button", async () => (await focused()) === "Left" && (await left.eval("window.hits")) === 1);
  await until("the first stays on screen", async () => (await size(right))[2] === "visible");
  await real(`click ${await inPane(left, "Left", "#hit")}`);
  await until("the second too", async () => (await left.eval("window.hits")) === 2);
  await real(`click ${await inPane(right, "Right", "#field")}`);
  await until("the other pane's field", async () => (await focused()) === "Right");
  await real("tap a");
  await until("gets what is typed", async () => (await right.eval(`document.querySelector("#field").value`)) === "a");
  await real(`click ${await inPane(left, "Left", "#pick")}`);
  await until("a menu of a page that hadn't the focus opens", async () => (await focused()) === "Left");
  await sleep(300);
  picture("select");
  await real("tap Down");
  await real("tap Return");
  await until("and picks", async () => (await left.eval(`document.querySelector("#pick").value`)) === "b");

  await real(`click ${await inPane(right, "Right", "#full")}`);
  await until("a page goes fullscreen from the click that focuses it", async () => (await right.eval(`!!document.fullscreenElement && innerWidth === screen.width`)));
  picture("fullscreen");
  await real("tap Escape");
  await until("and back", async () => !(await right.eval(`!!document.fullscreenElement`)));
  await fits("in its pane", { Left: left, Right: right });

  const before = (await size(left))[0], [dx, dy] = (await place(ui, ".divider")).split(" ").map(Number);
  await real(`drag ${dx} ${dy} ${dx + 120} ${dy}`);
  picture("divider");
  await real(`release ${dx + 120} ${dy}`);
  await until("dragging the divider makes a pane wider", async () => Math.abs((await size(left))[0] - before - 120) <= 1);
  await fits("and the other narrower", { Left: left, Right: right });
  await real(`click ${dx + 120} ${dy}`);
  await real(`click ${dx + 120} ${dy}`);
  await until("two clicks even them", async () => Math.abs((await size(left))[0] - before) <= 1);

  // The tab of a third page, dragged from the sidebar to the panes' right edge.
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/third");
  const third = await page("/third");
  await until("a third tab, alone", async () => (await shown(ui)) === "Third" && (await names()).length === 0);
  await until("the panes left are hidden", async () => (await size(left))[2] === "hidden" && (await size(right))[2] === "hidden");
  await ui.click(".row.split .cell:nth-of-type(1) .open");
  await until("a click on a split's row shows it again", async () => (await names()).join() === "Left,Right");
  await fits("live", { Left: left, Right: right });
  const from = await place(ui, "nav .row:not(.split) .title"), edge = await place(ui, "main", 0.99, 0.5);
  await real(`drag ${from} ${edge}`);
  await until("a tab dragged over the edge opens a room", () => ui.eval(`!!document.querySelector(".region")`));
  await sleep(400);
  picture("drag");
  await real(`release ${edge}`);
  await until("and lands in it", async () => (await names()).join() === "Left,Right,Third");
  await fits("all three", { Left: left, Right: right, Third: third });
  await sleep(300);
  picture("three-panes");

  await real(`menu ${await inPane(left, "Left", "#go")}`);
  await sleep(500);
  picture("link-menu");
  for (const key of ["Down", "Down", "Down", "Return"]) await real(`tap ${key}`);
  await until("the menu's Open link in split view adds a pane", async () => (await names()).includes("Linked") && (await names()).length === 4);
  await real("tap Control_L+w");
  await until("which Ctrl+W closes", async () => (await names()).length === 3);

  // With its switch, a middle click does too.
  for (const command of [{ do: "openSettings", title: "views" }, { do: "setSetting", title: "splitMiddleClickAddsPane", url: "on" }, { do: "closeSettings" }]) await ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  await left.click("#go", "middle");
  await until("a middle click on a link adds a pane", async () => (await names()).includes("Linked") && (await names()).length === 4);
  await real("tap Control_L+w");
  await until("which closes the same way", async () => (await names()).length === 3);

  // Chrome's own keys for a split, Alt+Shift+N, are Cra's Blank Window (windows_test.mjs).
  await real("tap Control_L+Alt_L+Shift_L+equal");
  await until("Add Split View's keys add a pane", () => ui.eval(`!!document.querySelector("[data-pane].empty")`));
  await ui.key("Escape", 27);
  await until("which Escape takes", async () => (await names()).length === 3);

  // A pane whose page crashes leaves the others and the browser alone.
  await right.send("Page.crash").catch(() => {});
  await sleep(500);
  picture("crashed");
  await fits("a crash in a pane leaves the others", { Left: left, Third: third });
  await ui.click("[data-pane]:nth-of-type(2) header");
  await until("the crashed pane takes the focus", async () => (await focused()) === "Right");
  await ui.key("Escape", 27); // the click was on its address
  await until("and its bar closes", () => ui.eval(`!document.querySelector(".bar[role=dialog]")`));
  await sleep(300);
  picture("crashed-focused");

  await real(`click ${await inPane(third, "Third", "h1")}`);
  await until("the third has the focus", async () => (await focused()) === "Third");
  await real("tap Control_L+w");
  await until("Ctrl+W closes its pane", async () => (await names()).length === 2 && !(await list()).some((t) => t.url === `${site}/third`));
  picture("closed");
  await ui.eval("1");
  await quit();

  ui = await start();
  await until("the split is back after a restart", async () => (await ui.eval(`document.querySelectorAll("[data-pane]").length`)) === 2);
  await until("with its pages", async () => !!(await target((url) => url === `${site}/left`)) && !!(await target((url) => url === `${site}/right`)));
  await sleep(500);
  picture("restarted");

  // The focused page closes itself: Chrome goes to the other by its own choice, which was in a pane.
  await ui.click("[data-pane]:nth-of-type(1) header");
  await until("the first has the focus", async () => (await focused()) === "Left");
  await ui.key("Escape", 27); // the click was on its address
  const other = await page("/right"), first = await page("/left");
  await first.send("Page.close").catch(() => {});
  await until("the other is left", async () => (await names()).length === 0 && (await shown(ui)) === "Right");
  await until("over the whole page", async () => { const [w, , seen] = await size(other); return seen === "visible" && w > 600; });
  await sleep(300);
  picture("alone");
  await quit();
});
