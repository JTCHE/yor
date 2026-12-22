// A window with no tab: its search takes the keys again after losing them, and the pinned extensions are at its top.
import { picture, real, sleep, start, target, test, until } from "./browser.mjs";

const folder = new URL("extension", import.meta.url).pathname;

test("empty_window_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const has = (selector) => ui.eval(`!!document.querySelector(${JSON.stringify(selector)})`);
  const at = (selector) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  const send = (command) => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  await until("the search of an empty window", () => has(".home .field"));
  await sleep(700);
  picture("empty");
  const field = async (why) => {
    await real(`click ${await at(".home .field")}`);
    await until(`a click in the search gives it the keys, ${why}`, () => has(".home .bar input:focus"));
    await sleep(300);
    if (!(await has(".home .bar input:focus"))) throw new Error(`and it keeps them, ${why}`);
    await real("tap a");
    await until(`what is typed goes there, ${why}`, () => ui.eval(`document.querySelector(".home .bar input")?.value.startsWith("a")`));
    await real("tap BackSpace");
  };
  await field("as it opens");
  await real("tap Escape");
  await sleep(300);
  await field("after Escape");
  for (const [why, beside] of [["the card", ".home"], ["the sidebar", "aside nav"], ["the window's top", ".strip"], ["the foot", "footer"]]) {
    if (!(await has(beside))) continue;
    const spot = beside === ".home" ? await ui.eval(`(() => { const r = document.querySelector(".home").getBoundingClientRect(); return [screenX + r.x + 60, screenY + r.y + 60].map(Math.round).join(" "); })()`) : await at(beside);
    await real(`click ${spot}`);
    await sleep(400);
    await field(`after a click on ${why}`);
  }
  // Hidden, the sidebar is held out over the window: it is a part of the interface over the page, which isn't there.
  await real("tap Control_L+s");
  await sleep(600);
  await until("the hidden sidebar is held out", () => has("aside.floating"));
  await real("tap Escape");
  await until("the search at rest", async () => (await has(".home .rest")) && !(await has(".home .bar input")));
  await sleep(300);
  await field("under a sidebar held out");
  await real("tap Escape");

  // With the address above the page, that bar's extensions are at the window's top.
  let id;
  await until("the extension", () => target((url) => { const found = /^chrome-extension:\/\/([a-p]{32})\/worker\.js$/.exec(url); id = found?.[1] ?? id; return !!found; }));
  await send({ do: "setSetting", title: "addressBarPlacement", url: "toolbar" });
  await until("the extension is known", () => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify({ do: "extensionAct", title: "pin", url: id }))})`));
  await until("pinned, it is there with its icon", () => ui.eval(`document.querySelector(".loose img")?.naturalWidth === 56`));
  await until("and the sidebar's button is at its foot", async () => (await has("aside footer [aria-label='Show Sidebar']")) && !(await has("aside header .toggle")));
  await sleep(500);
  picture("pinned");
  await real(`click ${await at(".loose button")}`);
  await until("a click opens its popup", () => target((url) => url.endsWith("/popup.html")));
  await sleep(700);
  picture("popup");
  await real("tap Escape");
  await until("Esc closes it", async () => !(await target((url) => url.endsWith("/popup.html"))));
  await field("after the popup");
});
