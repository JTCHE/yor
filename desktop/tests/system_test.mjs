// The computer around Yor, in the real browser: New Little Window's shortcut with every window put away, the menu of the icon in
// another start's words, the count on the icon, "Open Link in New Tab" in front, Chromium's energy saver, and the performance page.
import { execFile, spawn } from "node:child_process";
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import { go, list, out, page, pages, picture, quit, real, shown, site, sleep, start, test, titles, until } from "./browser.mjs";

Object.assign(pages, {
  "/source": `<title>Source</title><style>body{margin:0}</style><a href=/linked style="display:block;width:600px;height:500px;background:#cde">a link</a>`,
  "/linked": "<title>Linked</title><h1>Linked</h1>",
});
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://cra")).length;
/** Yor started again, as its icon's menu does. */
const again = (...args) => execFile(process.argv[2], ["--no-first-run", ...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean), ...args], { env: { ...process.env, CRA_DATA_DIR: `${out}/data` } }, () => {});
const localState = () => JSON.parse(readFileSync(`${out}/data/Chromium/Local State`, "utf8"));

test("system_test", async () => {
  let heard = "";
  const bus = spawn("dbus-monitor", ["--session", "interface='com.canonical.Unity.LauncherEntry'"], { stdio: ["ignore", "pipe", "ignore"] });
  bus.stdout.on("data", (text) => { heard += text; });
  const ui = await start("--window-size=1000,700");
  const tell = (command) => ui.eval(`window.chrome.send("cra", [${JSON.stringify(JSON.stringify(command))}])`);
  const setting = async (page, title, url) => { await tell({ do: "openSettings", title: page }); await tell({ do: "setSetting", title, url }); await tell({ do: "closeSettings" }); };

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/source");
  await page("/source");
  await sleep(600);
  const link = async () => (await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX + r.x + 120, screenY + r.y + 120].map(Math.round); })()`)).join(" ");
  // The first of the menu is Open Link in New Tab.
  const opens = async () => { await real(`menu ${await link()}`); await sleep(500); await real("tap Down"); await real("tap Return"); };
  await opens();
  await until("Open Link in New Tab opens it behind", async () => (await titles(ui)).includes("Linked") && (await shown(ui)) === "Source");
  await setting("newTabs", "openLinksInForeground", "on");
  await sleep(300);
  await opens();
  await until("and in front once asked for", async () => (await titles(ui)).filter((t) => t === "Linked").length === 2 && (await shown(ui)) === "Linked");

  // Two spaces, and the menu of the icon.
  const space = await ui.eval(`document.querySelector("section:not([inert]) h1")?.textContent.trim() ?? ""`);
  await tell({ do: "createSpace", title: "Second", emoji: "" });
  const name = () => ui.eval(`document.querySelector("section:not([inert]) h1")?.textContent.trim() ?? ""`);
  await until("a second space", async () => (await name()).includes("Second"));
  const first = await until("the file of the spaces is saved", () => { const all = JSON.parse(readFileSync(`${out}/data/sidebar.json`, "utf8")).spaces; return all.length > 1 && all[0].id; });
  again(`--space=${first}`);
  await until("--space goes to one", async () => (await name()) === space);
  if ((await interfaces()) !== 1) throw new Error("it opened a window");
  again("--new-little-window");
  await until("--new-little-window opens one", async () => (await interfaces()) === 2);
  picture("little");
  await real("tap Escape");
  await real("tap Escape");
  await until("closed", async () => (await interfaces()) === 1);

  // With no window of Yor's in front, or anyone's.
  await tell({ do: "openSettings", title: "views" });
  await until("the system gave the keys", () => ui.eval(`document.body.textContent.includes("opens a Little Window from anywhere")`));
  picture("shortcut");
  await tell({ do: "closeSettings" });
  await tell({ do: "minimizeWindow" });
  await sleep(800);
  await real("tap Control_L+Alt_L+n");
  await until("Ctrl+Alt+N opens a Little Window from anywhere", async () => (await interfaces()) === 2);
  picture("everywhere");
  await real("tap Escape");
  await real("tap Escape");
  await until("closed", async () => (await interfaces()) === 1);
  again(`--space=${first}`);
  await sleep(1000);
  await setting("views", "littleWindowShortcutEverywhere", "off");
  await tell({ do: "minimizeWindow" });
  await sleep(800);
  await real("tap Control_L+Alt_L+n");
  await sleep(1500);
  if ((await interfaces()) !== 1) throw new Error("the keys were not given back");

  // Chromium's own saver.
  await setting("environment", "powerSavingMode", "always");
  await until("power is saved", () => localState().performance_tuning?.battery_saver_mode?.state === 3, 20000);

  // The performance page: the engine's numbers, twice.
  await tell({ do: "openSettings", title: "reports" });
  await until("each kind of process, with its memory", () => ui.eval(`/Pages ×\\d+/.test(document.body.textContent) && /\\d+ MB/.test(document.querySelector("[data-row=perf-browser]")?.textContent ?? "")`), 20000);
  await until("and the processor's", () => ui.eval(`/[1-9]\\d*\\.\\d|0\\.[1-9]/.test(document.querySelector("[data-row=perf-browser]").textContent)`), 20000);
  picture("performance");
  await tell({ do: "closeSettings" });

  // A file that never ends.
  const server = createServer((_, r) => { r.writeHead(200, { "content-type": "application/octet-stream", "content-disposition": "attachment; filename=long.bin", "content-length": 4e6 }); r.write(Buffer.alloc(1e6)); }).listen(0, "127.0.0.1");
  await new Promise((done) => server.once("listening", done));
  await tell({ do: "openTab", url: `http://127.0.0.1:${server.address().port}/long.bin` });
  await until("the icon counts a download", () => /application:\/\/[\w-]+\.desktop[\s\S]*"count"[\s\S]*int64 1[\s\S]*"count-visible"[\s\S]*boolean true/.test(heard));
  picture("download");
  server.closeAllConnections();
  server.close();
  bus.kill();
  await quit();
});
