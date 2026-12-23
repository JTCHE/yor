// Several windows, incognito and Blank Windows, with real keys and a real pointer.
import { writeFileSync } from "node:fs";
import { go, list, out, page, pages, picture, quit, real, site, sleep, start, Target, test, titles, until } from "./browser.mjs";

Object.assign(pages, {
  "/one": `<title>One</title><body style="margin:0"><h1 style="background:#ffd9a0">One</h1><input autofocus><a href="/linked" style="position:fixed;left:20px;top:160px;font-size:30px">link</a>`,
  "/two": "<title>Two</title><h1>Two</h1>",
  "/linked": "<title>Linked</title><h1>Linked</h1>",
  "/secret": "<title>Secret</title><script>document.cookie='a=1'</script><h1>Secret</h1>",
});
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));
/** The interface that wasn't among `known`. */
const another = (known) => until("a new window's interface", async () => {
  const found = (await interfaces()).find((t) => !known.includes(t.id));
  if (!found) return false;
  const ui = await Target.open(found.webSocketDebuggerUrl);
  ui.id = found.id;
  return (await ui.eval(`!!document.querySelector("aside")`)) && ui;
});
const elsewhere = (ui) => ui.eval(`!!document.querySelector(".elsewhere")`);
const barUp = (ui) => ui.eval(`!!document.querySelector(".bar input")`);
const place = (ui) => ui.eval(`[screenX, screenY, innerWidth, innerHeight]`);
const count = async (path) => (await list()).filter((t) => t.url === site + path).length;
const small = ["--window-size=800,600"];

test("windows_test", async () => {
  const first = await start(...small);
  first.id = (await interfaces())[0].id;
  await first.key("t", 84, { ctrl: true });
  await go(first, "/one");
  const one = await page("/one");
  await one.eval(`document.querySelector("input").value = "kept", window.mine = 7`);
  await sleep(700);

  await real("tap Control_L+n");
  const second = await another([first.id]);
  await until("it opens with its bar up", () => barUp(second));
  const [x, y] = await place(first), [x2, y2] = await place(second);
  if (x2 - x !== 22 || y2 - y !== 22) throw new Error(`22 px down and right: ${x} ${y} ${x2} ${y2}`);
  await until("and lists the same tabs", async () => (await titles(second)).join() === "One");
  await go(second, "/two");
  await page("/two");
  await until("a tab opened there is in both lists", async () => (await titles(first)).join() === (await titles(second)).join() && (await titles(first)).length === 2);
  if (await elsewhere(first)) throw new Error("the first window keeps its own page");
  await sleep(500);
  picture("two-windows");

  // One page, one window.
  const row = await second.eval(`(() => { const r = [...document.querySelectorAll("nav .title")].find((e) => e.textContent === "One").getBoundingClientRect(); return [screenX + r.x + 20, screenY + r.y + 5].map(Math.round).join(" "); })()`);
  await real(`click ${row}`);
  await until("the page goes to the window in use", () => elsewhere(first));
  await until("as it was", async () => (await one.eval(`window.mine === 7 && document.querySelector("input").value === "kept" && document.visibilityState === "visible"`)) && (await count("/one")) === 1);
  await until("the other shows its picture", () => first.eval(`(document.querySelector(".elsewhere img")?.naturalWidth ?? 0) > 300`));
  await sleep(400);
  picture("elsewhere");
  writeFileSync(`${out}/elsewhere-card.png`, Buffer.from((await first.send("Page.captureScreenshot")).data, "base64")); // it is behind the other
  await real(`click ${x + 8} ${y + 480}`);  // under the rows
  await until("a click in the first brings it back", async () => !(await elsewhere(first)) && (await elsewhere(second)));
  await until("live", async () => (await one.eval(`window.mine === 7 && document.visibilityState === "visible"`)));
  await sleep(400);
  picture("back");
  await real("tap Control_L+t");
  await until("the keys are the first's", async () => (await barUp(first)) && !(await barUp(second)));
  await real("tap Escape");
  await until("its bar closes", async () => !(await barUp(first)));

  // Its last page goes on in the other window.
  await real("tap Control_L+Shift_L+w");
  await until("a window closes", async () => (await interfaces()).length === 1);
  await until("its page goes on in the other", async () => !(await elsewhere(second)) && (await one.eval(`window.mine === 7 && document.visibilityState === "visible"`)));

  await real("tap Control_L+Shift_L+n");
  const hidden = await another([second.id]);
  await until("an incognito window opens with its bar up", () => barUp(hidden));
  await go(hidden, "/secret");
  const secret = await page("/secret");
  await until("its tab is its own", async () => (await titles(hidden)).join() === "Secret" && !(await titles(second)).includes("Secret"));
  await until("the others keep their colours", () => second.eval(`getComputedStyle(document.querySelector("nav .title")).color !== "rgba(255, 255, 255, 0.92)"`));
  await until("off the record", async () => (await secret.eval("document.cookie")) === "a=1" && !(await one.eval("document.cookie")));
  await sleep(500);
  picture("incognito");
  await real("tap Control_L+comma");
  await until("settings open there", () => hidden.eval(`!!document.querySelector("dialog, [role=dialog]")`));
  await real("tap Escape");
  await sleep(300);
  await real("tap Control_L+Shift_L+w");
  await until("it closes, and its page with it", async () => (await interfaces()).length === 1 && (await count("/secret")) === 0);

  await real("tap Alt_L+Shift_L+n");
  const blank = await another([second.id]);
  await until("a Blank Window has a list of its own", async () => (await barUp(blank)) && (await titles(blank)).length === 0);
  await go(blank, "/linked");
  await until("which its tabs are in", async () => (await titles(blank)).join() === "Linked" && !(await titles(second)).includes("Linked"));
  await sleep(500);
  picture("blank");
  await sleep(600);
  await quit();

  // Both are back.
  const again = await start(...small);
  await until("two windows are back", async () => (await interfaces()).length === 2);
  const all = [];
  for (const t of await interfaces()) all.push(await Target.open(t.webSocketDebuggerUrl));
  await until("each with its tabs", async () => {
    const lists = [];
    for (const ui of all) lists.push((await titles(ui)).join());
    return lists.sort().join(" / ") === "Linked / One,Two" || lists.sort().join(" / ") === "Linked / Two,One";
  });
  await sleep(800);
  picture("restored");
  void again;
  await quit();
});
