// Peek in the real browser: links opened over their page with a person's own clicks, closed back into it, kept with their tab,
// and made a tab or a pane, their pages alive all along.
import { go, list, page, pages, picture, quit, real, shown, site, sleep, start, target, test, until } from "./browser.mjs";

const other = site.replace("127.0.0.1", "localhost");
const place = "position:absolute;left:";
Object.assign(pages, {
  "/source": `<title>Source</title><style>body{margin:0;background:#e8f0ff!important}</style><h1>Source</h1>
    <a id=same href=/peeked style="${place}40px;top:120px">a page of this site</a><a id=other href="${other}/away" style="${place}40px;top:170px">another site</a>
    <a id=blank target=_blank href=/peeked style="${place}40px;top:220px">its own tab</a><a id=esc href=/keeps style="${place}40px;top:270px">keeps Escape</a>
    <a id=call href=/call style="${place}40px;top:320px">a call</a><p id=n style="${place}40px;top:370px">0</p><script>setInterval(() => n.textContent++, 100)</script>`,
  "/peeked": `<title>Peeked</title><style>body{margin:0;background:#ffe9d0!important}</style><h1>Peeked</h1><button id=hit onclick="window.hits=(window.hits??0)+1" style="width:200px;height:60px">Hit</button><p><input id=field><p>
    <a id=next href=/next>next</a><p><a id=out target=_blank href=/out>out</a><p><button id=full onclick="document.body.requestFullscreen()" style="width:200px;height:60px">Full</button>`,
  "/next": `<title>Next</title><h1>Next</h1>`, "/out": `<title>Out</title><h1>Out</h1>`, "/away": `<title>Away</title><style>body{background:#d0ffe0!important}</style><h1>Away</h1>`,
  "/keeps": `<title>Keeps</title><h1>Keeps</h1><script>addEventListener("keydown", (e) => { if (e.key === "Escape") e.preventDefault(); })</script>`,
  "/call": `<title>Call</title><h1>Call</h1><script>navigator.mediaDevices.getUserMedia({ audio: true }).then((s) => { window.stream = s; document.title = "On a call"; }, (e) => document.title = e.name)</script>`,
});

test("peek_test", async () => {
  const ui = await start("--use-fake-device-for-media-stream");
  const phase = () => ui.eval(`document.querySelector("[data-peek]")?.dataset.peek ?? ""`);
  const landed = () => until("the Peek lands", async () => (await phase()) === "shown" && !(await ui.eval(`!!document.querySelector("[data-peek] .page")`)));
  const gone = () => until("the Peek is gone and the page whole again", () => ui.eval(`!document.querySelector("[data-peek], .veil, .dismiss") && !document.querySelector("main").style.transform`));
  const middle = `(e) => { const r = e.getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; }`;
  /** The middle of an element, on the screen: a page's own is from where the interface has it. */
  const inside = async (on, selector, box) => {
    const [x, y] = await on.eval(`(${middle})(document.querySelector(${JSON.stringify(selector)}))`);
    const [left, top] = box ? await ui.eval(`(({ x, y }) => [screenX + x, screenY + y])(document.querySelector(${JSON.stringify(box)}).getBoundingClientRect())`) : await ui.eval("[screenX, screenY]");
    return `${Math.round(left + x)} ${Math.round(top + y)}`;
  };
  const row = async (title) => real(`click ${await ui.eval(`(([x, y]) => [screenX + x, screenY + y].map(Math.round).join(" "))((${middle})([...document.querySelectorAll("nav .title")].find((e) => e.textContent === ${JSON.stringify(title)})))`)}`);
  const press = async (label) => { await real(`click ${await inside(ui, `.buttons [aria-label="${label}"]`)}`); };
  const shift = async (selector) => { const at = await inside(source, selector, "main"); await real("down Shift_L"); await real(`click ${at}`); await real("up Shift_L"); };
  const seen = (on) => on.eval(`[innerWidth, innerHeight, document.visibilityState]`);
  const open = async (path) => (await list()).filter((t) => t.type === "page" && t.url.endsWith(path)).length;

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/source");
  const source = await page("/source");
  await until("its tab is shown", async () => (await shown(ui)) === "Source");
  const size = await seen(source);
  await sleep(300);

  // Every frame the interface draws of the card, and how the page behind stands.
  await ui.eval(`(() => { window.frames_ = []; const look = () => { const c = document.querySelector("[data-peek]")?.getBoundingClientRect(); if (c) frames_.push([c.x, c.y, c.width, c.height, Number(getComputedStyle(document.querySelector("[data-peek]")).opacity), document.querySelector("main").getBoundingClientRect().width]); requestAnimationFrame(look); }; look(); })()`);
  const frames = () => ui.eval("frames_.splice(0)");
  const link = await source.eval(`(({ x, y, width, height }) => [x, y, width, height])(document.querySelector("#same").getBoundingClientRect())`);
  const card = await ui.eval(`(({ x, y, width }) => [x, y, width])(document.querySelector("main").getBoundingClientRect())`);
  /** How far from the link's middle a frame's is. */
  const off = ([x, y, w, h]) => Math.hypot(x + w / 2 - card[0] - link[0] - link[2] / 2, y + h / 2 - card[1] - link[1] - link[3] / 2);
  await shift("#same");
  await landed();
  await sleep(500);
  await until("it grows out of its link, step by step, as the page stands back", async () => {
    // Arc's spring goes a little past the card's place, and back.
    const seen = await frames(), widths = seen.map((f) => f[2]), moving = new Set(widths.map(Math.round)).size;
    if (off(seen[0]) > 60 || seen[0][4] > 0.3 || moving < 6 || widths.some((w, i) => (i && w < widths[i - 1] - 0.01 && w < widths.at(-1) - 0.01) || w > widths.at(-1) * 1.03) || Math.abs(seen.at(-1)[5] - card[2] + 18) > 0.5) throw new Error(JSON.stringify(seen.filter((_, i) => i < 20)));
    return true;
  });
  const peeked = await page("/peeked");
  await until("its page fills the card", async () => {
    const card = await ui.eval(`(({ width, height }) => [width, height])(document.querySelector("[data-peek]").getBoundingClientRect())`), [w, h, sight] = await seen(peeked);
    if (Math.abs(card[0] - w) > 1 || Math.abs(card[1] - h) > 1 || sight !== "visible") throw new Error(`${card} ${w} ${h} ${sight}`);
    return true;
  });
  await sleep(500);
  picture("peek");
  await until("the page under it is as it was, still running", async () => {
    const n = Number(await source.eval("n.textContent")), now = await seen(source);
    await sleep(300);
    if (now.join() !== size.join() || Number(await source.eval("n.textContent")) <= n) throw new Error(`${now} for ${size}`);
    return true;
  });
  await until("the sidebar keeps its tab and has the Peek's address", async () => (await shown(ui)) === "Source" && (await ui.eval(`document.querySelector(".address").textContent`)).includes("127.0.0.1"));
  await real(`click ${await inside(peeked, "#hit", "[data-peek]")}`);
  await until("a click is its page's", async () => (await peeked.eval("window.hits")) === 1);
  await real(`click ${await inside(peeked, "#field", "[data-peek]")}`);
  await real("tap a");
  await until("and typing", async () => (await peeked.eval("field.value")) === "a");
  await real(`click ${await inside(peeked, "#next", "[data-peek]")}`);
  await until("a link in it stays in it", async () => (await open("/next")) === 1 && (await phase()) === "shown");
  await real("tap Alt_L+Left");
  const again = await page("/peeked");
  const ways = () => ui.eval(`["Back", "Forward"].map((name) => !document.querySelector("nav [aria-label=" + name + "], [aria-label=" + name + "]").disabled).join()`);
  await until("it can go forward, and not back", async () => (await ways()) === "false,true");

  await real(`click ${await inside(again, "#full", "[data-peek]")}`);
  await until("its page fills the screen", () => again.eval(`!!document.fullscreenElement && innerWidth === screen.width`));
  await sleep(300);
  picture("fullscreen");
  await real("tap Escape");
  await until("Escape leaves that first", async () => !(await again.eval(`!!document.fullscreenElement`)) && (await phase()) === "shown");
  await sleep(500);

  // It waits on its tab.
  const first = await ui.eval(`[...document.querySelectorAll("nav .title")].length`);
  await real("tap Control_L+t");
  await go(ui, "/next");
  await until("another tab leaves it waiting", async () => (await shown(ui)) === "Next" && !(await phase()));
  await sleep(300);
  picture("parked");
  await row("Source");
  await landed();
  await until("back with it, its page as it was left", async () => (await again.eval("document.visibilityState")) === "visible" && (await open("/peeked")) === 1);
  await sleep(300);
  picture("back");
  await frames();
  await real("tap Escape");
  await gone();
  await until("it goes back into its link", async () => {
    const seen = await frames(), last = seen.at(-1);
    if (off(last) > 25 || last[4] > 0.2 || new Set(seen.map((f) => Math.round(f[2]))).size < 5) throw new Error(JSON.stringify(seen.slice(-14)));
    return true;
  });
  await until("Escape closed it, and its page", async () => (await open("/peeked")) === 0 && first === 1);
  await until("the keyboard is the page's again", () => source.eval("document.hasFocus()"));
  await real("tap Control_L+Shift_L+t");
  await landed();
  await until("Ctrl+Shift+T brings it back", async () => (await open("/peeked")) === 1);
  await until("with its back and forward list", async () => (await ways()) === "false,true");
  await real("tap Alt_L+Right");
  await until("which goes where it went", async () => (await open("/next")) >= 1 && (await open("/peeked")) === 0);

  // Closed on the page behind, by its button and by Ctrl+W.
  const edge = await ui.eval(`(() => { const r = document.querySelector("[data-peek]").getBoundingClientRect(); return [screenX + r.x - 30, screenY + 300].map(Math.round).join(" "); })()`);
  await real(`click ${edge}`);
  await gone();
  await shift("#same");
  await landed();
  await press("Close");
  await gone();
  await shift("#same");
  await landed();
  await real("tap Control_L+w");
  await gone();
  await until("Ctrl+W closed the Peek and not its tab", async () => (await shown(ui)) === "Source");

  // A page that keeps every Escape.
  await shift("#esc");
  await landed();
  await page("/keeps");
  await real("tap Escape");
  await until("a page that keeps Escape makes Close ask", () => ui.eval(`!!document.querySelector(".buttons [aria-label=Confirm]")`));
  picture("confirm");
  await until("for a second", () => ui.eval(`!document.querySelector(".buttons [aria-label=Confirm]")`));
  await real("tap Escape");
  await until("again", () => ui.eval(`!!document.querySelector(".buttons [aria-label=Confirm]")`));
  await real("tap Escape");
  await gone();

  await shift("#call");
  await landed();
  await until("its page asks for the microphone", () => ui.eval(`[...document.querySelectorAll("button")].some((b) => b.textContent.trim() === "Allow")`));
  picture("asks");
  await real(`click ${await ui.eval(`(([x, y]) => [screenX + x, screenY + y].map(Math.round).join(" "))((${middle})([...document.querySelectorAll("button")].find((b) => b.textContent.trim() === "Allow")))`)}`);
  await until("a call starts", async () => (await target((u) => u.endsWith("/call")))?.eval(`document.title === "On a call"`));
  await sleep(300);
  await press("Close");
  await until("Close asks before it hangs up", () => ui.eval(`document.querySelector(".buttons [aria-label=Confirm]")?.title === "Hang up"`));
  await press("Confirm");
  await gone();

  // Expand: the same live page becomes a tab.
  await shift("#same");
  await landed();
  const kept = await page("/peeked");
  await kept.eval("window.mark = 7");
  await real("tap Control_L+o");
  await until("Ctrl+O makes it a tab, below its own", async () => (await shown(ui)) === "Peeked" && !(await phase()) && (await ui.eval(`[...document.querySelectorAll("nav .title")].map((e) => e.textContent).join()`)).includes("Source,Peeked"));
  await until("with the very same page", async () => {
    const mark = await kept.eval("window.mark"), now = await seen(kept);
    if (mark !== 7 || now.join() !== size.join()) throw new Error(`${mark}, ${now} for ${size}`);
    return true;
  });
  await sleep(300);
  picture("expanded");
  await row("Source");
  await until("back to the source", async () => (await shown(ui)) === "Source");

  await shift("#same");
  await landed();
  await press("Add To Split");
  await until("Add To Split puts it beside the page", async () => (await ui.eval(`[...document.querySelectorAll("[data-pane]")].map((e) => e.ariaLabel).join()`)) === "Source,Peeked");
  await until("its page is a pane's", async () => (await source.eval("innerWidth")) < size[0] / 2);
  const [px, py] = (await inside(source, "#esc", "[data-pane]")).split(" ").map(Number);
  await real("down Shift_L");
  await real(`click ${px} ${py + 32}`);
  await real("up Shift_L");
  await landed();
  await sleep(500);
  picture("over-a-split");
  await press("Close");
  await gone();
  await until("the panes are as they were", async () => (await source.eval("innerWidth")) < size[0] / 2 && (await ui.eval(`document.querySelectorAll("[data-pane]").length`)) === 2);
  await row("Peeked");
  await ui.key("w", 87, { ctrl: true });
  await until("the pane closes", async () => (await ui.eval(`document.querySelectorAll("[data-pane]").length`)) === 0);

  // A pinned tab's links to another site, and to a new tab.
  await until("Source is alone", async () => (await shown(ui)) === "Source");
  await ui.eval(`craEngine.send(JSON.stringify({ do: "perform", title: "pinTab" }))`);
  await sleep(300);
  await real(`click ${await inside(source, "#other", "main")}`);
  await landed();
  await until("a pinned tab's link to another site peeks", async () => (await open("/away")) === 1 && (await open("/source")) === 1);
  picture("pinned");
  await until("the toast over its buttons goes", () => ui.eval(`!document.querySelector("output")`));
  await press("Close");
  await gone();
  await real(`click ${await inside(source, "#blank", "main")}`);
  await landed();
  await until("so does one that asks for a tab", async () => (await open("/peeked")) >= 1);
  await real(`click ${await inside(await page("/peeked"), "#out", "[data-peek]")}`);
  await until("a new tab's link in it leaves it, for a tab over it", async () => (await shown(ui)) === "Out" && !(await phase()));
  await row("Source");
  await landed();
  await until("which waits", async () => (await shown(ui)) === "Source");
  await quit();
});
