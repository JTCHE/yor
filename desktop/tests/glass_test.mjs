// The desktop through the window ("Translucent sidebar"), on a screen that composes its windows (xcompmgr) and says it blurs
// what is behind them, as KWin does; what is behind is one colour, then another.
import { execFileSync, spawn } from "node:child_process";
import { fileURLToPath } from "node:url";
import { go, page, pages, picture, quit, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = `<title>One</title><style>body{margin:0;background:#ffe9c4!important}</style><h1>One</h1>`;
const run = (program, ...args) => execFileSync(program, args, { encoding: "utf8" });
/** The desktop in one colour. */
const paint = (colour) => run("python3", fileURLToPath(new URL("ground.py", import.meta.url)), colour);
const BLUR = "_KDE_NET_WM_BLUR_BEHIND_REGION";
const near = (a, b, by) => a.every((v, i) => Math.abs(v - b[i]) <= by);

test("glass_test", async () => {
  const composer = spawn("xcompmgr", ["-n"], { stdio: "inherit" });
  try {
    paint("ff0000");
    await sleep(500);
    const ui = await start("--window-size=1000,700", "--window-position=100,50");
    await ui.key("t", 84, { ctrl: true });
    await go(ui, "/one");
    await page("/one");
    const [x, y] = await ui.eval("[screenX + (outerWidth - innerWidth) / 2, screenY + (outerHeight - innerHeight) / 2]");
    const set = (on) => ui.eval(`craEngine.send(JSON.stringify({ do: "setSetting", title: "translucentSidebar", url: "${on ? "on" : "off"}" }))`);
    // The theme's colours, and the glass under them.
    const layers = () => ui.eval(`getComputedStyle(document.querySelector(".grounds .ground")).backgroundImage.split("linear-gradient").length - 1`);
    // The empty end of the sidebar, the margin under the page, and the page.
    const [side, under, inside] = [[120, 560], [600, 695], [600, 400]].map(([a, b]) => [Math.round(x + a), Math.round(y + b)]);
    const see = () => JSON.parse(run("python3", fileURLToPath(new URL("pixels.py", import.meta.url)), ...[side, under, inside].flat().map(String)));
    /** What each shows over red, then over blue. */
    const over = async () => {
      const seen = [];
      for (const colour of ["ff0000", "0000ff"]) { paint(colour); await sleep(400); seen.push(see()); }
      return seen;
    };
    const window = () => run("xprop", "-root", "_NET_ACTIVE_WINDOW").match(/0x[0-9a-f]+/)[0];
    const region = () => run("xprop", "-id", window(), "-notype", BLUR);

    let [red, blue] = await over();
    if (!red.every((c, i) => near(c, blue[i], 0))) throw new Error(`a preset is opaque without the setting: ${JSON.stringify([red, blue])}`);
    picture("off");

    // Sharp: the desktop shows, but hardly.
    await set(true);
    await until("the ground is see-through", async () => (await layers()) === 2);
    await sleep(500);
    [red, blue] = await over();
    for (const i of [0, 1]) {
      const change = red[i][0] - blue[i][0];
      if (change < 10 || change > 36) throw new Error(`about 12 % of a sharp desktop shows (${i}): ${JSON.stringify([red, blue])}`);
    }
    if (!near(red[2], [0xff, 0xe9, 0xc4], 1) || !near(blue[2], red[2], 0)) throw new Error(`the page stays opaque: ${JSON.stringify([red[2], blue[2]])}`);
    picture("sharp");

    // Blurred: more of it, and the blur asked for where the window shows something of it.
    run("xprop", "-root", "-f", BLUR, "32c", "-set", BLUR, "0");
    await sleep(1100);
    await ui.eval(`craEngine.send('{"do":"zoomWindow"}')`);
    await sleep(600);
    await ui.eval(`craEngine.send('{"do":"zoomWindow"}')`);
    await until("the blur is asked for", () => /= \d/.test(region()));
    const rects = region().split("=")[1].split(",").map(Number);
    if (rects.length % 4) throw new Error(`rectangles: ${rects}`);
    await sleep(500);
    [red, blue] = await over();
    if (red[0][0] - blue[0][0] < 36) throw new Error(`more of it than when it is sharp: ${JSON.stringify([red, blue])}`);
    if (!near(blue[2], red[2], 0)) throw new Error("the page stays opaque under a blur");
    picture("blurred");

    // A window that isn't in front goes flat, and so does one without the setting.
    const first = window();
    const asks = () => / = \d/.test(run("xprop", "-id", first, "-notype", BLUR));
    await ui.key("n", 78, { ctrl: true });
    await until("behind another window it asks for no blur", () => window() !== first && !asks());
    await ui.eval(`craEngine.send('{"do":"closeWindow"}')`);
    await quit();
  } finally {
    composer.kill();
  }
});
