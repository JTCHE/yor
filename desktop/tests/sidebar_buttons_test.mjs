// Settings ▸ "Window buttons" ▸ In the sidebar, in the real browser: Windows' drawings on a desktop with none of its own, then a
// GNOME's, which GTK draws, in the order it says and only those it has.
import { spawn } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { go, page, pages, picture as shot, quit, real, sleep, start, test, until } from "./browser.mjs";

pages["/plain"] = `<title>Plain</title><p>Plain`;
/** What the screen shows is a little behind what the page has. */
const picture = async (name) => { await sleep(400); shot(name); };
const wine = process.argv[2].endsWith("yor-in-wine");

async function windowOf(first) {
  const ui = await start("--window-size=1000,560", "--window-position=60,60");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const eval1 = (code) => ui.eval(`(() => { const q = (s) => document.querySelector(s), box = (s) => q(s).getBoundingClientRect(); return ${code}; })()`);
  const names = () => eval1(`[...document.querySelectorAll("[data-caption]")].map((e) => e.dataset.caption).join()`);
  const frame = () => eval1("[screenX, screenY, innerWidth, innerHeight]");
  const place = (selector, across = 0.5, down = 0.5) => eval1(`(({ x, y, width, height }) => [screenX + x + width * ${across}, screenY + y + height * ${down}])(box(${JSON.stringify(selector)}))`);
  const click = async (selector) => real(`click ${(await place(selector)).map(Math.round).join(" ")}`);
  const drags = async (what, at) => {
    const [x, y] = at.map(Math.round);
    const [left, top, width] = await frame();
    await real(`drag ${x} ${y} ${x + 60} ${y + 40}`);
    await real(`release ${x + 60} ${y + 40}`);
    if (wine) { await sleep(300); await real(`click ${x + 60} ${y + 40}`); await sleep(700); }
    await until(`${what} moves the window`, async () => { const now = await frame(); return now[0] - left > 10 && now[1] > top + 10 && now[2] === width; });
  };
  if (first) { await ui.key("t", 84, { ctrl: true }); await go(ui, "/plain"); await page("/plain"); }
  return { ui, send, eval1, names, frame, place, click, drags };
}
/** Beside the page, then out over it: they act in both. */
async function acts({ send, eval1, names, frame, place, click, drags }, expected, at) {
  await until("they are at the sidebar's top, in its corner", async () => (await names()) === expected && eval1(`(({ left, top }) => left === 0 && top === 0)(box("aside header [data-caption]")) && !q("main [data-caption]")`));
  await until("and the page at the window's", () => eval1(`Math.round(box("main").top) === 10`));
  await picture(`${at}-beside`);
  if (expected.includes("maximize")) {
    const before = await frame();
    await real(`move ${(await place("[data-caption=maximize]")).map(Math.round).join(" ")}`);
    await until("the pointer on one shows", () => eval1(`q(".hovered")?.dataset.caption === "maximize"`));
    await picture(`${at}-hovered`);
    await click("[data-caption=maximize]");
    await until("it maximises", async () => (await frame())[2] > before[2]);
    await picture(`${at}-maximised`);
    await click("[data-caption=maximize]");
    await until("and restores", async () => Math.abs((await frame())[2] - before[2]) < 2);
  }
  await drags("the sidebar's top", await place("aside header", 0.98, 0.3));
  await drags("the row under them", await place("aside header", 0.98, 0.9));
  const [x, y] = await frame();
  await real(`move ${x + 600} ${y + 300}`);
  await send({ do: "perform", title: "toggleSidebar" });
  await until("they go with the sidebar", async () => (await names()) === "" && eval1(`!q("aside") && Math.round(box("main").top) === 10 && Math.round(box("main").left) === 10`));
  await picture(`${at}-hidden`);
  await real(`move ${x + 2} ${y + 300}`);
  await until("and come back with it over the page", async () => (await names()) === expected && eval1(`!!q("aside.floating header [data-caption]")`));
  await sleep(600);
  await picture(`${at}-over`);
  if (expected.includes("maximize")) {
    const before = await frame();
    await click("[data-caption=maximize]");
    await until("where they act as well", async () => (await frame())[2] > before[2]);
    await send({ do: "zoomWindow" });
    await until("and back", async () => Math.abs((await frame())[2] - before[2]) < 2);
  }
  await send({ do: "perform", title: "toggleSidebar" });
  await until("docked", () => eval1(`!!q("aside:not(.floating)")`));
}

test("sidebar_buttons_test", async () => {
  const bare = await windowOf(true);
  await until("at the top right by default", async () => (await bare.names()) === "minimize,maximize,close" && bare.eval1(`Math.round(box("main").top) === 32 && !q("aside [data-caption]")`));
  await bare.send({ do: "setSetting", title: "windowButtons", url: "sidebar" });
  await until("Windows' drawings, where the desktop has none", () => bare.eval1(`document.querySelectorAll("header [data-caption] svg").length === 3`));
  await acts(bare, "minimize,maximize,close", "windows");
  // Chosen while the hidden ones are out: they don't stay as well.
  await bare.send({ do: "setSetting", title: "windowButtons", url: "hidden" });
  await until("hidden", async () => (await bare.names()) === "");
  const [left, top] = await bare.frame();
  await real(`move ${left + 640} ${top + 1}`);
  await until("out at the top", async () => (await bare.names()) === "minimize,maximize,close" && bare.eval1(`!!q(".titleBar [data-caption]")`));
  await bare.send({ do: "setSetting", title: "windowButtons", url: "sidebar" });
  await until("only the sidebar's are left", async () => (await bare.names()) === "minimize,maximize,close" && bare.eval1(`!!q("aside [data-caption]") && !q(".titleBar")`));
  await bare.send({ do: "perform", title: "toggleToolbar" });
  await until("a toolbar has them at its end", async () => bare.eval1(`!q("aside [data-caption]") && Math.abs(box("[data-caption=close]").right - innerWidth) < 1`));
  await bare.send({ do: "perform", title: "toggleToolbar" });
  await until("without it they are the sidebar's again", () => bare.eval1(`!!q("aside [data-caption]")`));
  await bare.send({ do: "setSetting", title: "sidebarSide", url: "on" });
  await until("a sidebar at the right has them at the right", () => bare.eval1(`Math.abs(box("aside [data-caption=close]").right - innerWidth) < 1`));
  await picture("right");
  await bare.send({ do: "setSetting", title: "sidebarSide", url: "off" });
  await until("at the left again", () => bare.eval1(`box("aside").left === 0`));
  if (wine) return void await quit();
  await quit();

  mkdirSync(`${process.env.HOME}/.config/gtk-3.0`, { recursive: true });
  writeFileSync(`${process.env.HOME}/.config/gtk-3.0/settings.ini`, "[Settings]\ngtk-theme-name=Adwaita\ngtk-decoration-layout=close,maximize:menu\n");
  process.env.XDG_CURRENT_DESKTOP = "GNOME";
  const portal = spawn("python3", [new URL("portal.py", import.meta.url).pathname], { stdio: ["pipe", "pipe", "inherit"] });
  await new Promise((ready) => portal.stdout.once("data", ready));
  const gnome = await windowOf(false);
  await until("the desktop's own, drawn by its theme", () => gnome.eval1(`(() => { const all = [...document.querySelectorAll("aside [data-caption] img")]; return all.length === 2 && all.every((i) => i.complete && i.naturalWidth > 0); })()`));
  await sleep(500);
  await acts(gnome, "close,maximize", "gnome");
  // The person goes dark: the theme draws them light, and Yor, dark as well, leaves them so.
  const drawn = () => gnome.eval1(`(() => { const i = q("aside [data-caption] img"); return i && [i.src.length, i.src.slice(-60), i.classList.contains("over"), matchMedia("(prefers-color-scheme: dark)").matches].join(); })()`);
  const light = await drawn();
  if (!light.endsWith("false,false")) throw new Error(`dark glyphs over a light sidebar, as they are: ${light}`);
  portal.stdin.write("dark\n");
  await until("the theme's change is followed", async () => { const now = await drawn(); return now.endsWith("false,true") && now.split(",")[1] !== light.split(",")[1]; });
  await picture("gnome-dark");
  portal.stdin.write("light\n");
  await until("and back", async () => (await drawn()) === light);
  await gnome.send({ do: "setSetting", title: "windowButtons", url: "top" });
  await until("and at the top right, in the same order", () => gnome.eval1(`(({ right, top }) => Math.abs(right - innerWidth) < 1 && top === 0)(box("[data-caption=maximize]")) && box("[data-caption=close]").left < box("[data-caption=maximize]").left && Math.round(box("main").top) === 32`));
  await picture("gnome-top");
  await gnome.send({ do: "setSetting", title: "windowButtons", url: "sidebar" });
  await until("back", () => gnome.eval1(`!!q("aside [data-caption=close]")`));
  await gnome.click("[data-caption=close]");
  await until("close closes the window", () => gnome.ui.eval("1").then(() => false, () => true));
  portal.stdin.end();
});
