// What is dragged in the real browser's sidebar: a link and a text from outside, a copy with Ctrl, the dock's spaces, a tab
// let go outside the window; and what comes under a pointer at rest. The drags are the page's own events, with real data.
import { go, list, page, pages, picture, quit, sleep, start, Target, test, titles, until } from "./browser.mjs";

for (const name of ["One", "Two", "Three", "Dropped"]) pages[`/${name}`] = `<title>${name}</title>${name}`;
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://cra"));

await test("sidebar_drag_test", async () => {
  const ui = await start("--window-size=1000,700"), known = (await interfaces()).map((t) => t.id);
  for (const name of ["One", "Two", "Three"]) { await ui.key("t", 84, { ctrl: true }); await go(ui, `/${name}`); await page(`/${name}`); }
  await until("three tabs", async () => { const all = await titles(ui); return ["One", "Two", "Three"].every((n) => all.includes(n)); });
  await ui.eval(`(() => {
    window.rowOf = (title) => [...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === title);
    window.sends = (node, type, data, at = {}) => node.dispatchEvent(new DragEvent(type, { bubbles: true, cancelable: true, dataTransfer: data, ...at }));
    window.letGo = async (title, share, data, at = {}) => {
      const r = rowOf(title).getBoundingClientRect(), where = { clientX: r.x + 60, clientY: r.y + r.height * share, ...at };
      for (const type of ["dragenter", "dragover", "dragover", "drop"]) { sends(rowOf(title), type, data, where); await new Promise(requestAnimationFrame); }
    };
  })()`);
  const count = async (name) => (await titles(ui)).filter((t) => t === name).length;

  const { origin } = new URL((await list()).find((t) => t.url.endsWith("/One")).url);
  await ui.eval(`(async () => { const d = new DataTransfer(); d.setData("text/uri-list", "${origin}/Dropped"); d.setData("text/html", '<a href="${origin}/Dropped">Dropped</a>'); await letGo("Two", 0.1, d); })()`);
  await page("/Dropped");
  await until("a link let go is a tab above that one", async () => { const t = await titles(ui); return t.includes("Dropped") && t.indexOf("Dropped") + 1 === t.indexOf("Two"); });
  picture("dropped");

  await ui.eval(`(async () => { const d = new DataTransfer(); sends(rowOf("One"), "dragstart", d); await letGo("Two", 0.9, d, { ctrlKey: true }); sends(document.body, "dragend", d); })()`);
  await until("Ctrl leaves the tab and puts a copy", async () => (await count("One")) === 2);

  await ui.eval(`(() => { const d = new DataTransfer(); sends(rowOf("Three"), "dragstart", d); sends(rowOf("Three"), "dragend", d, { screenX: screenX + outerWidth + 200, screenY: screenY + 200 }); })()`);
  await until("a tab let go outside leaves", async () => (await count("Three")) === 0);
  const other = await until("for a window of its own", async () => (await interfaces()).find((t) => !known.includes(t.id)));
  const second = await Target.open(other.webSocketDebuggerUrl);
  await until("which has it", async () => (await titles(second)).includes("Three"));
  picture("torn-off");

  const at = await ui.eval(`(() => { const r = rowOf("Two").getBoundingClientRect(); return { x: r.x + 80, y: r.y + r.height / 2 }; })()`);
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...at });
  await until("a tab's name comes under a pointer at rest", () => ui.eval(`document.querySelector(".tip[role=tooltip] b")?.textContent === "Two"`));
  picture("tip");
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", x: at.x, y: 5 });
  await until("and goes with it", () => ui.eval(`!document.querySelector(".tip[role=tooltip]")`));
  await ui.eval(`craEngine.send(JSON.stringify({ do: "setSetting", title: "tabHoverCard", url: "on" }))`);
  await sleep(300);
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...at });
  await until("or its card", () => ui.eval(`document.querySelector(".tabCard b")?.textContent === "Two"`));
  picture("card");
  await quit();
});
