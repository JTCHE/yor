// An extension's own windows and what it is told of ours: its popup in Arc's window under its button, dragged, closed by a press that
// does no more, or pointing at its button; its side panel as a card, beside a page of another profile too; its keys; the tabs it
// counts; and the programs it talks to, which know only Chrome.
import { createHash } from "node:crypto";
import { chmodSync, copyFileSync, mkdirSync, writeFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { changed, go, inPlace, page, pages, picture, quit, real, shown, sleep, start, Target, target, test, until } from "./browser.mjs";

for (const name of ["one", "two", "three"]) pages[`/${name}`] = `<title>Page ${name}</title><h1>${name}</h1>`;
const folder = new URL("extension-windows", import.meta.url).pathname;
// An unpacked extension's id is made of its folder, as the system writes its name.
const place = process.argv[2].endsWith("yor-in-wine") ? Buffer.from(`Z:${folder.replaceAll("/", "\\")}`, "utf16le") : folder;
const id = [...createHash("sha256").update(place).digest("hex").slice(0, 32)].map((c) => String.fromCharCode(97 + parseInt(c, 16))).join("");
const hosts = `${process.env.HOME}/.config/google-chrome/NativeMessagingHosts`, program = `${process.env.HOME}/native_host.py`;
mkdirSync(hosts, { recursive: true });
copyFileSync(new URL("native_host.py", import.meta.url).pathname, program);
chmodSync(program, 0o755);
for (const [name, extension] of [["com.test.echo", id], ["com.test.other", "a".repeat(32)]]) writeFileSync(`${hosts}/${name}.json`, JSON.stringify({ name, description: name, path: program, type: "stdio", allowed_origins: [`chrome-extension://${extension}/`] }));

/** The popup's window, with its shadow, as the X server has it: x, y, width, height. */
const windows = () => execFileSync("xwininfo", ["-root", "-tree"]).toString().split("\n").map((l) => /(\d+)x(\d+)\+-?\d+\+-?\d+\s+\+(-?\d+)\+(-?\d+)\s*$/.exec(l)).filter(Boolean).map(([, w, h, x, y]) => [x, y, w, h].map(Number));

test("extension_windows_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const open = async (path) => { await real("tap Control_L+t"); await go(ui, path); const p = await page(path); await inPlace(ui, p); return p; };
  const one = await open("/one");
  await open("/two");
  const worker = await until("its worker runs", () => target((url) => url.endsWith(`${id}/worker.js`)));

  // The tabs, as the person has them: the newest first, as in the sidebar (#2862).
  await until("it sees the two tabs and no page of the browser's own", async () => {
    const got = await worker.eval(`chrome.tabs.query({}).then((all) => all.map((t) => [t.index, t.title]).join("|"))`);
    if (got !== "0,Page two|1,Page one") throw new Error(got);
    return true;
  });
  await until("a page in sight isn't discarded", async () => (await worker.eval(`chrome.tabs.query({ title: "Page two" }).then(([t]) => chrome.tabs.discard(t.id)).then(() => "gone", (e) => e.message)`)).includes("Cannot discard"));
  await worker.eval(`chrome.tabs.query({ title: "Page one" }).then(([t]) => chrome.tabs.update(t.id, { active: true }))`);
  await until("and going to a tab goes there", async () => (await shown(ui)) === "Page one");

  // The programs.
  await until("a program that knows only Chrome answers", async () => (await worker.eval(`ask("com.test.echo").then(JSON.stringify)`)) === JSON.stringify({ heard: "hello", from: `chrome-extension://${id}/` }));
  await until("but not another extension's", async () => (await worker.eval(`ask("com.test.other")`)).includes("forbidden"));

  // Its keys.
  await real("tap Control_L+Shift_L+y");
  await until("a key of its own is its", () => worker.eval(`pressed.join() === "ours"`));

  // Its popup, from its pin in the site controls.
  const tile = "document.querySelector('.popover [aria-label=\"Cra windows\"]')";
  const popped = () => target((url) => url.endsWith(`${id}/popup.html`));
  const pop = async (attached = false) => {
    if (attached) await real("keep");
    await ui.eval("document.querySelector('.popover') || document.querySelector('.sites').click()");
    await until("the site controls list it", () => ui.eval(`!!${tile}`));
    await sleep(300);
    const at = await ui.eval(`(() => { const r = ${tile}.getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
    const before = windows();
    await real(`click ${at}`);
    const its = await until("its popup opens", popped);
    await sleep(700);
    if (attached) return { its };
    const was = new Set(before.map(String));
    const frame = windows().filter((w) => !was.has(String(w)) && w[2] >= 240 && w[2] < 500 && w[3] >= 120).sort((a, b) => a[2] - b[2])[0];
    if (!frame) throw new Error(`no window of it: ${JSON.stringify(windows())}`);
    return { its, frame };
  };
  const gone = (what) => until(what, async () => !(await popped()));
  let { its, frame } = await pop();
  picture("popup");
  const size = await its.eval("[innerWidth, innerHeight]");
  if (size.join() !== "240,120") throw new Error(`the page is ${size}`);
  // The title bar is above the page: the window is 34 + 1 taller than it, and 2 wider, the shadow aside.
  const shadow = frame[2] - 242;
  console.log(`ok: popup ${frame}, shadow ${shadow}`);
  if (shadow < 0 || frame[3] < 120 + 35) throw new Error(`no title bar: ${frame}`);
  // In the address field, 12 from the page's card; it is drawn while the pointer is there.
  const sites = await ui.eval(`screenX + document.querySelector("main").getBoundingClientRect().x - 12`);
  const rightEdge = frame[0] + frame[2] - shadow / 2;
  if (Math.abs(rightEdge - sites) > 3) throw new Error(`its right edge is at ${rightEdge}, its button's at ${sites}`);
  console.log("ok: it hangs from its button's right edge");

  const grip = [Math.round(frame[0] + frame[2] / 2), Math.round(frame[1] + (frame[3] - 155) / 2 + 17)];
  await real(`drag ${grip[0]} ${grip[1]} ${grip[0] + 150} ${grip[1] + 90}`);
  await sleep(200);
  await real(`release ${grip[0] + 150} ${grip[1] + 90}`);
  await sleep(300);
  picture("dragged");
  if (!(await popped())) throw new Error("the drag closed it");
  await until("its title bar drags it", () => windows().some((w) => Math.abs(w[0] - frame[0] - 150) < 3 && Math.abs(w[1] - frame[1] - 90) < 3 && w[2] === frame[2]));

  // A press elsewhere closes it and does nothing else.
  const row = await ui.eval(`(() => { const r = [...document.querySelectorAll("nav .row .open")].find((e) => e.textContent.includes("Page two")).getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  await real(`click ${row}`);
  await gone("a press on another tab closes it");
  await sleep(300);
  if ((await shown(ui)) !== "Page one") throw new Error("and went to that tab");
  console.log("ok: and goes no further");
  // Not the second click of a double one.
  await sleep(500);
  await real(`click ${row}`);
  await until("the next one does", async () => (await shown(ui)) === "Page two");

  ({ its, frame } = await pop());
  picture("kept");
  await real("tap Control_L+w");
  await gone("Ctrl+W closes the popup");
  if ((await shown(ui)) !== "Page two") throw new Error("and its tab");

  // Settings ▸ Extensions ▸ Popups.
  await send({ do: "setSetting", title: "extensionPopupsAttachedToIcon", url: "on" });
  ({ its } = await pop(true));
  picture("popover");
  if ((await its.eval("[innerWidth, innerHeight].join()")) !== "240,120") throw new Error("another size");
  // Over the page's card, which was white there: the bubble's right half, and its arrow is under the middle of the button.
  const button = sites - 14, card = await ui.eval(`screenY + document.querySelector("main").getBoundingClientRect().y`);
  const half = await changed([button + 40, card, 200, 300]);
  if (!half || Math.abs(half[0] + half[2] - button - 120) > 14) throw new Error(`the bubble's right edge is at ${half}, its button's middle at ${button}`);
  console.log("ok: it is centred under its button, with no title bar");
  // One too wide for that is whole all the same.
  await its.eval("document.body.style.width = '700px'");
  await until("a wide one is as wide as it asks", async () => (await its.eval("innerWidth")) >= 700);
  await sleep(500);
  picture("wide-popover");
  const [from, to] = await its.eval("[screenX, screenX + innerWidth]"), [left, right] = await ui.eval("[screenX, screenX + outerWidth]");
  if (from < left - 4 || to > right + 4) throw new Error(`it is from ${from} to ${to}, the window from ${left} to ${right}`);
  console.log("ok: and within the window, its frame counted");
  await real("tap Escape");
  await gone("Escape closes the one that points at its button");
  // promise: #2434
  await send({ do: "perform", title: "toggleSidebar" });
  await until("the sidebar goes, and the icon with it", () => ui.eval(`document.querySelector("main").getBoundingClientRect().x < 20`));
  await sleep(500);
  const alone = new Set(windows().map(String));
  await send({ do: "extensionAct", title: "run", url: id });
  ({ its } = { its: await until("its popup opens without one", popped) });
  await sleep(700);
  picture("no-icon");
  const corner = windows().filter((w) => !alone.has(String(w)) && w[2] >= 240 && w[2] < 500 && w[3] >= 120).sort((a, b) => a[2] - b[2])[0];
  const windowLeft = await ui.eval("screenX");
  if (!corner || corner[3] - (corner[2] - 242) < 154 || Math.abs(corner[0] + (corner[2] - 242) / 2 - windowLeft - 40) > 3) throw new Error(`a window at the window's top left: ${corner}, from ${windowLeft}`);
  console.log("ok: then it is a window at the top left of the browser's");
  await real("tap Escape");
  await gone("Escape closes that one too");
  await send({ do: "perform", title: "toggleSidebar" });
  await until("the sidebar is back", () => ui.eval(`document.querySelector("main").getBoundingClientRect().x > 100`));
  await sleep(500);
  await send({ do: "setSetting", title: "extensionPopupsAttachedToIcon", url: "off" });

  // Its side panel.
  const panel = () => target((url) => url.endsWith(`${id}/panel.html`));
  const width = () => ui.eval(`document.querySelector("main").getBoundingClientRect().width`);
  const wide = await width();
  await worker.eval("chrome.sidePanel.setPanelBehavior({ openPanelOnActionClick: true })");
  const press = async () => {
    await ui.eval("document.querySelector('.popover') || document.querySelector('.sites').click()");
    await until("the site controls again", () => ui.eval(`!!${tile}`));
    await ui.eval(`${tile}.click()`);
  };
  await press();
  let side = await until("its button opens its side panel", panel);
  await until("in a card with its name", () => ui.eval(`document.querySelector("aside.panel header")?.textContent.trim() === "Cra windows"`));
  await until("beside the page, which makes room", async () => (await width()) < wide - 320);
  const covers = () => until("its page fills the card under the header", async () => {
    const card = await ui.eval(`(({ width, height }) => [width, height].map(Math.round))(document.querySelector("aside.panel .page").getBoundingClientRect())`);
    const is = await side.eval("[innerWidth, innerHeight, document.visibilityState]");
    if (is[2] !== "visible" || Math.abs(is[0] - card[0]) > 1 || Math.abs(is[1] - card[1]) > 1) throw new Error(`card ${card}, page ${is}`);
    return true;
  });
  await covers();
  const two = await page("/two");
  await inPlace(ui, two);
  picture("panel");
  await until("it is no tab", async () => (await worker.eval("chrome.tabs.query({}).then((all) => all.length)")) === 2);
  const edge = await ui.eval(`(() => { const r = document.querySelector("aside.panel .edge").getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round); })()`);
  await real(`drag ${edge[0]} ${edge[1]} ${edge[0] - 60} ${edge[1]}`);
  await real(`release ${edge[0] - 60} ${edge[1]}`);
  await until("its edge drags", () => ui.eval(`Math.abs(document.querySelector("aside.panel").getBoundingClientRect().width - 420) < 4`));
  await covers();
  await send({ do: "setSetting", title: "sidePanelHeaderAbove", url: "on" });
  await until("its name goes above the card", () => ui.eval(`!!document.querySelector("aside.panel.above")`));
  await covers();
  picture("panel-above");
  await send({ do: "setSetting", title: "sidePanelHeaderAbove", url: "off" });
  await side.eval(`setTimeout(() => document.querySelector("#shut").click(), 0)`);
  await until("the page closes it itself", async () => !(await panel()) && ui.eval(`!document.querySelector("aside.panel")`));
  await until("and the page has its room back", async () => (await width()) === wide);

  // The same in a page of another profile, whose own window is out of sight.
  await send({ do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  const work = await ui.eval(`[...document.querySelectorAll("footer .space")].at(-1).dataset.icon.split(" ")[1]`);
  await send({ do: "newProfile", title: "Office", ids: [work] });
  await sleep(500);
  const three = await open("/three");
  const workers = async () => (await (await fetch("http://127.0.0.1:9333/json/list")).json()).filter((t) => t.url.endsWith(`${id}/worker.js`)).length;
  await until("the extension is in that profile too", async () => (await workers()) >= 1);
  await press();
  await until("its popup or its panel opens there", async () => (await panel()) || (await popped()));
  if (!(await panel())) {
    // That profile's own setting: a click still opens the popup.
    await sleep(700);   // its page is there before its window is
    await real("tap Escape");
    await gone("the popup is put away");
    for (const t of (await (await fetch("http://127.0.0.1:9333/json/list")).json()).filter((t) => t.url.endsWith(`${id}/worker.js`))) {
      const each = await Target.open(t.webSocketDebuggerUrl);
      await each.eval("chrome.sidePanel.setPanelBehavior({ openPanelOnActionClick: true })");
    }
    await press();
  }
  side = await until("the other profile's panel", panel);
  await until("is in the card", () => ui.eval(`!!document.querySelector("aside.panel")`));
  await covers();
  await inPlace(ui, three);
  picture("panel-profile");
  await ui.eval(`document.querySelector("aside.panel header button").click()`);
  await until("and its button closes it", async () => !(await panel()));
  await quit();
});
