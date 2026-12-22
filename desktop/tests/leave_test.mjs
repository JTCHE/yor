// "Leave site?": a tab's and a Peek's page with something unsaved is asked before it goes, Cancel keeps it as it was, Leave closes it. A page that hangs
// doesn't hold its tab.
import { go, list, page, pages, picture, real, site, sleep, start, test, until } from "./browser.mjs";

// With words: a page that has drawn nothing yet takes no clicks nor keys for 4 s (patches/cra-paint-holding.patch).
const form = `<p>Form</p><style>textarea{position:fixed;inset:0;width:100%;height:100%}</style><textarea id=t></textarea><script>onbeforeunload = (e) => { if (t.value) e.preventDefault(); }</script>`;
Object.assign(pages, {
  "/form": `<title>Form</title>${form}`, "/peeked": `<title>Peeked</title>${form}`,
  "/plain": "<title>Plain</title><a id=l href=/peeked style='position:fixed;inset:0;font-size:40px'>A link</a>",
  "/hangs": "<title>Hangs</title><p>Hangs</p><script>onbeforeunload = () => { for (;;); }</script>",
});

test("leave_test", async () => {
  const ui = await start("--window-size=1200,820");
  const has = (title) => ui.eval(`[...document.querySelectorAll("nav .title")].some((e) => e.textContent === ${JSON.stringify(title)})`);
  const open = async (path) => (await list()).some((t) => t.url === site + path);
  const middle = async (box) => { const [x, y] = await ui.eval(`(({ x, y, width, height }) => [screenX + x + width / 2, screenY + y + height / 2].map(Math.round))(document.querySelector(${JSON.stringify(box)}).getBoundingClientRect())`); return `${x} ${y}`; };
  const load = async (path) => { await real("tap Control_L+t"); await go(ui, path); const loaded = await page(path); await sleep(500); return loaded; };
  // Chrome asks only a page the person has done something on.
  const type = async (on, box) => { await real(`click ${await middle(box)}`); await real("tap x"); await until("something is typed", () => on.eval("!!t.value")); };

  await real("tap Control_L+t");
  await go(ui, "/plain");
  const plain = await page("/plain");
  let asks = await load("/form");
  await type(asks, "main");
  await real("tap Control_L+w");
  await sleep(1200);
  picture("asked");
  if (!(await has("Form")) || !(await open("/form"))) throw new Error("Ctrl+W took the tab before its page had answered");
  await real("tap Escape");
  await sleep(500);
  if (!(await has("Form")) || !(await asks.eval("!!t.value"))) throw new Error("Cancel didn't keep the page as it was");
  await real("tap Control_L+w");
  await sleep(1200);
  await real("tap Return");
  await until("Leave closes the tab", async () => !(await has("Form")) && !(await open("/form")));

  // A Peek is out of sight as its page is asked, and Cancel brings it back.
  const phase = () => ui.eval(`document.querySelector("[data-peek]")?.dataset.peek ?? ""`);
  await until("the first tab is back", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Plain")`));
  await sleep(500);
  await real("down Shift_L");
  await real(`click ${await middle("main")}`);
  await real("up Shift_L");
  asks = await page("/peeked");
  await until("the Peek stands", async () => (await phase()) === "shown");
  await sleep(500);
  await type(asks, "[data-peek]");
  await real("tap Control_L+w");
  await until("the Peek is out of sight", async () => (await phase()) === "");
  await sleep(800);
  picture("peek-asked");
  if (!(await open("/peeked"))) throw new Error("the Peek's page went before it had answered");
  await real("tap Escape");
  await until("Cancel brings the Peek back", async () => (await phase()) === "shown" && (await asks.eval("!!t.value")));
  await sleep(800);
  picture("peek-back");
  await real("tap Control_L+w");
  await until("it goes again", async () => (await phase()) === "");
  await sleep(800);
  await real("tap Return");
  await until("Leave lets it go", async () => !(await open("/peeked")));
  if (!(await has("Plain")) || !(await plain.eval("true"))) throw new Error("the tab under the Peek went with it");

  // Chrome waits for ever on a page a debugger is on, as the test is.
  (await load("/hangs")).socket.close();
  await sleep(300);
  await real(`click ${await middle("main")}`);
  await real("tap Control_L+w");
  await until("a page that hangs goes too", async () => !(await has("Hangs")), 30000);
});
