// What moves, on a screen that composes its windows: a Little Window grows out of the pointer to its own place, a Peek's page
// goes with its card under two fingers, and the home page comes with its light.
import { spawn } from "node:child_process";
import { go, list, page, pages, picture, quit, real, sleep, start, Target, test, until } from "./browser.mjs";

Object.assign(pages, {
  "/source": `<title>Source</title><style>body{margin:0;background:#e8f0ff!important}</style><a id=link href="/peeked" style="position:absolute;left:40px;top:120px;font-size:30px">a link</a>`,
  "/peeked": `<title>Peeked</title><style>body{margin:0;background:#ff8000!important}</style><button style="width:300px;height:200px" onclick="window.hits=(window.hits??0)+1">Hit</button>`,
});

test("motion_test", async () => {
  const composer = spawn("xcompmgr", ["-n"], { stdio: "inherit" });
  try {
    await sleep(500);
    const ui = await start("--window-size=1000,700", "--window-position=100,50", "--enable-unsafe-swiftshader");
    await ui.key("t", 84, { ctrl: true });
    await go(ui, "/source");
    const source = await page("/source");
    const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);

    // A Little Window: once it has grown its page is where the pointer finds it.
    const spot = async () => {
      const [a, b] = await source.eval(`(() => { const r = link.getBoundingClientRect(); return [r.x + 10, r.y + 10]; })()`), [c, d] = await ui.eval(`(({ x, y }) => [screenX + x, screenY + y])(document.querySelector("main").getBoundingClientRect())`);
      return `${Math.round(a + c)} ${Math.round(b + d)}`;
    };
    for (const k of ["Control_L", "Alt_L"]) await real(`down ${k}`);
    await real(`click ${await spot()}`);
    for (const k of ["Control_L", "Alt_L"]) await real(`up ${k}`);
    const little = await until("a Little Window opens", async () => {
      for (const t of (await list()).filter((t) => t.url.startsWith("chrome://cra"))) { const it = await Target.open(t.webSocketDebuggerUrl); if (await it.eval(`!!document.querySelector("header .pill") && !document.querySelector("aside")`)) return it; }
      return false;
    });
    for (let i = 0; i < 4; i++) { picture(`grows-${i}`); }
    await sleep(600);
    picture("grown");
    const inner = await page("/peeked");
    const [x, y] = await little.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX + r.x + 100, screenY + r.y + 80]; })()`);
    await until("a click lands where it is drawn", async () => { await real(`click ${Math.round(x)} ${Math.round(y)}`); await sleep(200); return (await inner.eval("window.hits ?? 0")) > 0; });
    await little.eval(`craEngine.send('{"do":"closeWindow"}')`);

    // A Peek pulled aside: the engine's page and the interface's card are one.
    await sleep(500);
    await real("down Shift_L");
    await real(`click ${await spot()}`);
    await real("up Shift_L");
    await until("a Peek lands", () => ui.eval(`document.querySelector("[data-peek]")?.dataset.peek === "shown" && !document.querySelector("[data-peek] .page")`));
    await sleep(400);
    picture("peek");
    const card = await ui.eval(`(() => { const r = document.querySelector("[data-peek]").getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; })()`);
    await send({ do: "peekTug", x: 36, y: 0.964, at: [card] });
    await sleep(300);
    picture("peek-page-pulled-alone");
    await send({ do: "peekTug", x: 0, y: 1, at: [card] });
    await sleep(300);
    picture("peek-home");
    await real("tap Escape");

    // The home page's light.
    await send({ do: "setSetting", title: "newTabOpens", url: "homePage" });
    await ui.eval("window.failed = []; const error = console.error; console.error = (...a) => { window.failed.push(a.join(' ')); error(...a); }");
    await ui.key("t", 84, { ctrl: true });
    await until("the home page", () => ui.eval(`!!document.querySelector(".home")`));
    for (let i = 0; i < 5; i++) { await sleep(500); picture(`light-${i}`); }
    const failed = await ui.eval("window.failed.join()");
    if (failed) throw new Error(failed);
    await until("it ends", () => ui.eval(`!document.querySelector("canvas[data-light]")`));
    await quit();
  } finally {
    composer.kill();
  }
});
