// A page made of another site's frame and a script alone, as a game's or a sign-in's: the frame shows and scrolls at once.
import { go, inPlace, page, pages, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

// As it is written: browser.mjs puts a text page's title in its body.
pages["/framed"] = { type: "text/html", body: `<!doctype html><title>Framed</title><style>body{margin:0}iframe{width:700px;height:500px;border:0}</style><body><iframe id=f></iframe>
  <script>f.src = "http://localhost:" + location.port + "/tall"; onmessage = (e) => { window.said = { ...window.said, ...e.data }; };</script>` };
pages["/tall"] = `<div style="height:4000px;background:linear-gradient(#0f0,#00f)">Tall</div><script>
  const say = (what) => parent.postMessage(what, "*"), came = performance.now();
  requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(() => say({ drawn: performance.now() - came }))));
  onscroll = () => say({ at: scrollY });</script>`;

test("frames_test", async () => {
  const ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/framed");
  const framed = await page("/framed");
  await inPlace(ui, framed);
  const drawn = await until("the frame is drawn", () => framed.eval("window.said?.drawn"));
  if (drawn > 2000) throw new Error(`only after ${Math.round(drawn)} ms`);
  await sleep(300);
  const [x, y] = await ui.eval(`(({ x, y }) => [screenX + x + 300, screenY + y + 250].map(Math.round))(document.querySelector("main").getBoundingClientRect())`);
  await real(`scroll ${x} ${y} 5`);
  await until("the wheel scrolls it", () => framed.eval("window.said.at > 0"));
  picture("frame");
  await quit();
});
