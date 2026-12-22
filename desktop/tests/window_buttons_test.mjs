// Windows' own buttons in the real browser (asked for by name on Linux), at 100 % and 150 %: at the top right, they act, and the
// strip beside them moves the window. Then the bar above the page, which they end, with the only address, and an address a page may not open.
import { go, page, pages, picture, quit, real, sleep, start, target, test, titles, until } from "./browser.mjs";

process.env.CRA_WINDOW_BUTTONS = "windows";
pages["/plain"] = `<title>Plain</title><p>Plain`;
pages["/opens"] = `<title>Opens</title><button style="width:300px;height:200px" onclick="window.open('about:blank#blocked')">Open</button>`;

const wine = process.argv[2].endsWith("cra-in-wine");

async function windowAt(scale) {
  const ui = await start(`--force-device-scale-factor=${scale}`, "--window-size=780,480", "--window-position=20,20");
  const eval1 = (code) => ui.eval(`(() => { const q = (s) => document.querySelector(s), box = (s) => q(s).getBoundingClientRect(); return ${code}; })()`);
  const count = (selector) => eval1(`document.querySelectorAll(${JSON.stringify(selector)}).length`);
  const frame = () => eval1(`[screenX, screenY, innerWidth, innerHeight]`);
  /** A point of an element on the screen, in its pixels. */
  const place = async (selector, across = 0.5, down = 0.5) => (await eval1(`(({ x, y, width, height }) => [screenX + x + width * ${across}, screenY + y + height * ${down}])(box(${JSON.stringify(selector)}))`)).map((v) => Math.round(v * scale));
  const button = (name) => `[data-caption=${name}]`;
  const click = async (selector) => real(`click ${(await place(selector)).join(" ")}`);
  /** From a point on the screen, 60 px to a side and 40 down: the window comes along, the same size. */
  const drags = async (what, [x, y], side = 1) => {
    const [left, top, width, height] = await frame();
    await real(`drag ${x} ${y} ${x + 60 * side} ${y + 40}`);
    await real(`release ${x + 60 * side} ${y + 40}`);
    // Under Wine the window manager can take the move over after so fast a release, and waits for the next.
    if (wine) { await sleep(300); await real(`click ${x + 60 * side} ${y + 40}`); await sleep(700); }
    await until(`${what} moves the window at ${scale}`, async () => { const now = await frame(); return (now[0] - left) * side > 10 && now[1] > top + 10 && now[2] === width && now[3] === height; });
  };

  if (scale === 1) { // the session of the one before has no tab
    await ui.key("t", 84, { ctrl: true });
    await go(ui, "/plain");
    await page("/plain");
  }
  await until(`three buttons at the top right and no circle, at ${scale}`, async () => (await count("[data-caption]")) === 3 && (await count(".lights")) === 0
    && eval1(`(({ right, top, width, height }) => Math.abs(right - innerWidth) < 1 && top === 0 && width === 46 && height === 32)(box("[data-caption=close]"))`));
  await until("the page starts under them", () => eval1(`Math.round(box("main").top) === 32`));
  picture(`buttons-${scale}`);

  await drags("the strip", await place(".strip", 0.3));
  await drags("the strip near its top", await place(".strip", 0.3, 0.2), -1);
  await drags("the sidebar's row", await place("aside header", 0.75));

  const before = await frame();
  await real(`move ${(await place(button("maximize"))).join(" ")}`);
  await until("the pointer on one shows", () => eval1(`q(".hovered")?.dataset.caption === "maximize"`));
  await click(button("maximize"));
  await until("the middle one maximises", async () => (await frame())[2] > before[2] && eval1(`q("[data-caption=maximize]").ariaLabel === "Restore"`));
  picture(`maximised-${scale}`);
  await click(button("maximize"));
  await until("and restores", async () => Math.abs((await frame())[2] - before[2]) < 2);
  await click(".strip");
  await click(".strip");
  await until("a double click on the strip maximises", async () => (await frame())[2] > before[2]);
  await click(button("maximize"));
  await until("and it is back", async () => Math.abs((await frame())[2] - before[2]) < 2);
  return { ui, eval1, count, drags, place };
}

test("window_buttons_test", async () => {
  await windowAt(1.5);
  await quit();
  const { ui, eval1, count, drags, place } = await windowAt(1);

  const toolbar = () => ui.eval(`craEngine.send(JSON.stringify({ do: "perform", title: "toggleToolbar" }))`);
  await until("the address is in the sidebar", async () => (await count("aside .address")) === 1 && (await count("main [role=toolbar]")) === 0);
  await toolbar();
  await until("with the bar above the page, it is only there", async () => (await count("aside .address")) === 0 && (await count("aside .nav")) === 0 && (await count("main [role=toolbar]")) === 1);
  await until("which the buttons end, and reach the window's corner", () => eval1(`(({ top, right, bottom }) => top === 0 && Math.abs(right - innerWidth) < 1 && Math.abs(bottom - box("main [role=toolbar]").bottom) < 1)(box("[data-caption=close]")) && box("[aria-label='Cra menu']").right <= box("[data-caption=minimize]").left`));
  picture("toolbar");
  await drags("the page's bar", await place("main [role=toolbar]", 0.2));
  await ui.eval(`craEngine.send(JSON.stringify({ do: "openSettings", title: "general" }))`);
  await until("Settings close at the right, as a window does, and search at the left", () => eval1(`(({ left, right, top }) => { const x = box("[role=dialog] .shut"), f = box("[role=dialog] .find");
    return right - x.right > 0 && right - x.right < 20 && x.top - top < 20 && f.left - left < 20; })(box("[role=dialog]"))`));
  picture("settings");
  await ui.eval(`document.querySelector("[role=dialog] .shut").click()`);
  await until("and they close", async () => (await count("[role=dialog]")) === 0);
  await toolbar();
  await until("and back in the sidebar", async () => (await count("aside .address")) === 1 && (await count("main [role=toolbar]")) === 0);

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/opens");
  await page("/opens");
  await until("the page is up", async () => (await eval1(`q("[aria-current=page]")?.textContent.trim()`)) === "Opens");
  const [x, y] = await place("main", 0, 0);
  await real(`click ${x + 100} ${y + 100}`);
  await until("a refused address is a tab with its name", async () => (await titles(ui)).includes("about:blank#blocked"));
  await until("and a page, not a New Tab", async () => !!(await target((url) => url === "about:blank#blocked")));
  picture("blocked");
  await quit();
});
