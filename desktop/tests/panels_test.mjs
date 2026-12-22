// Settings, the import and the first launch in windows of their own (Shell+Panel.swift), with a person's own keys and clicks.
import { execFileSync } from "node:child_process";
import { list, out, picture, quit, real, site, sleep, start, Target, test, until } from "./browser.mjs";

Object.assign(process.env, { CRA_PANELS: "1", CRA_IMPORT_HOME: `${out}/home`, CRA_IMPORT_KEYRING: "a secret in the keyring", XDG_CONFIG_HOME: `${out}/config` });
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));

test("panels_test", async () => {
  execFileSync("python3", [new URL("make_home.py", import.meta.url).pathname, `${out}/home`, new URL(site).port]);
  // The first launch: its window is the only one, and has no sidebar for start() to wait for.
  start().catch(() => {});
  const known = new Set();
  const another = (what, has) => until(what, async () => {
    for (const t of await interfaces()) {
      if (known.has(t.id)) continue;
      const ui = await Target.open(t.webSocketDebuggerUrl);
      if (await ui.eval(`!!document.querySelector(${JSON.stringify(has)})`)) { known.add(t.id); return ui; }
    }
    return false;
  });
  const windows = (n) => until(`${n} window${n > 1 ? "s" : ""}`, async () => (await interfaces()).length === n);
  const size = (ui) => ui.eval("[innerWidth, innerHeight].join()");
  const first = await another("the first launch has a window", ".panel [aria-label=Import]");
  await windows(1);
  // Windows keeps the edges a window is resized by out of its page; the import is drawn to fit what is left.
  const asBig = process.argv[2].endsWith("yor-in-wine") ? "920,540" : "928,544";
  await until("as big as the import", async () => { const has = await size(first); if (has !== asBig) throw new Error(has); return true; });
  if (await first.eval(`!!document.querySelector("aside, main")`)) throw new Error("no browser window under it");
  await until("the show ends by itself", () => first.eval(`!document.querySelector(".panel canvas")`));
  await sleep(400);
  picture("first-launch");
  await until("each step, to the end", async () => {
    await first.eval(`[...document.querySelectorAll(".panel section button")].filter((b) => /^(Get Started|Continue|Skip|Pin \\d+|Start browsing)$/.test(b.textContent.trim())).at(0)?.click()`).catch(() => {});
    await sleep(400);
    return (await interfaces()).length !== 1 || !(await first.eval("1").catch(() => 0));
  });
  const main = await another("then the browser's window", "aside");
  await windows(1);
  picture("browser");

  // Settings.
  await main.eval("focus()");
  await real("tap Control_L+comma");
  const settings = await another("Ctrl+, opens Settings in a window", ".panel [aria-label=Settings]");
  await windows(2);
  await until("of the Mac's size", async () => (await size(settings)) === "864,650");
  if (await main.eval(`!!document.querySelector("[aria-label=Settings][role=dialog]")`)) throw new Error("nothing over the page");
  // Its first tab has the person's name, or the browser's.
  if (await settings.eval(`[...document.querySelectorAll("[role=tab]")].some((e) => e.textContent.trim() === "Cra")`)) throw new Error("a tab is called Cra");
  await sleep(300);
  picture("settings");
  const [x, y] = await settings.eval("[screenX, screenY]");
  await settings.eval(`[...document.querySelectorAll(".tabs button")].find((b) => b.textContent.trim() === "Design").click()`);
  await until("a page of it", () => settings.eval(`!!document.querySelector("[data-row=translucentSidebar]") || !!document.body.textContent.includes("Space header")`));
  picture("design");
  // Its title bar moves it, and its size is its own.
  await real(`drag ${x + 430} ${y + 12} ${x + 530} ${y + 62}`);
  await real(`release ${x + 530} ${y + 62}`);
  await until("dragged by its top", async () => { const [a, b] = await settings.eval("[screenX, screenY]"); return Math.abs(a - x - 100) < 12 && Math.abs(b - y - 50) < 12; });
  if ((await size(settings)) !== "864,650") throw new Error("moved, not resized");
  await real("tap Control_L+w");
  await windows(1);
  await real("tap Control_L+comma");
  const again = await another("it opens again", ".panel [aria-label=Settings]");
  await again.eval(`document.querySelector("[data-caption=close]").click()`);
  await windows(1);

  // The import, whose window goes with the browser's.
  await main.eval(`craEngine.send('{"do":"perform","title":"importData"}')`);
  const imports = await another("the import has one too", ".panel [aria-label=Import]");
  await until("of its own size", async () => (await size(imports)) === "928,544");
  picture("import");
  await quit();
});
