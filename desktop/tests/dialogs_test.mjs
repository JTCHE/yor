// Chrome's own dialogs over the page that asks, beside another one: an HTTP sign-in in the pane it is for, a payment, a federated
// sign-in, a passkey, a client's certificate turned down, a device for an extension's own page, a file; what a page shares; a tab a call
// shares; and the developer tools, docked with Arc's handle, or on their own for a page of another profile.
import { createServer } from "node:http";
import { changed, go, inPlace, list, page, pages, picture, quit, real, shown, site, sleep, start, Target, target, test, until } from "./browser.mjs";

const button = (name, run, top) => `<button id=${name} style="position:fixed;left:0;top:${top}px;width:160px;height:40px" onclick="${`said.${name} = 'asked'; (async () => { ${run} })().then((r) => said.${name} = r ?? 'done', (e) => said.${name} = e.name)`.replaceAll('"', "&quot;")}">${name}</button>`;
pages["/asks"] = `<title>Asks</title><style>body{background:#dfe}</style><input id=file type=file style="position:fixed;left:20px;top:420px"><script>window.said = {}; file.oncancel = () => said.file = "cancelled";</script>`
  + button("pay", `const r = new PaymentRequest([{ supportedMethods: "https://pay.test/method" }], { total: { label: "Total", amount: { currency: "EUR", value: "1.00" } } }); await r.show()`, 20)
  + button("passkey", `await navigator.credentials.create({ publicKey: { challenge: new Uint8Array(16), rp: { name: "Reef" }, user: { id: new Uint8Array(8), name: "crab", displayName: "Crab" }, pubKeyCredParams: [{ type: "public-key", alg: -7 }], authenticatorSelection: { residentKey: "required" } } })`, 80)
  + button("share", `await navigator.share({ title: "A crab", text: "Look", url: "/asks" })`, 140)
  + button("files", `return String(navigator.canShare({ files: [new File(["x"], "x.txt", { type: "text/plain" })] }))`, 200);
pages["/left"] = "<title>Left</title><h1>Left</h1>";
const guarded = createServer((q, r) => {
  const signed = q.headers.authorization === `Basic ${Buffer.from("crab:claw").toString("base64")}`;
  r.writeHead(signed ? 200 : 401, { "content-type": "text/html", ...(signed ? {} : { "www-authenticate": 'Basic realm="Reef"' }) });
  r.end(signed ? "<title>Reef</title>in" : "<title>No</title>no");
}).listen(0, "127.0.0.1");
await new Promise((done) => guarded.once("listening", done));

test("dialogs_test", async () => {
  const ui = await start("--window-size=1200,820", "--auto-select-tab-capture-source-by-title=Left");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const open = async (path) => { await real("tap Control_L+t"); await go(ui, path); const p = await page(path); await inPlace(ui, p); return p; };
  // By a name: an address of numbers can't have passkeys.
  const local = `http://localhost:${new URL(site).port}/asks`;
  const openAsks = async () => {
    const p = await opened();
    await inPlace(ui, p);
    return p;
  };
  const opened = async () => {
    await real("tap Control_L+t");
    await go(ui, local);
    return until("the page that asks", async () => { for (const t of await list()) if (t.url === local) { const p = await Target.open(t.webSocketDebuggerUrl); if (await p.eval("document.visibilityState === 'visible' && document.readyState === 'complete' && !!document.querySelector('#files')")) return p; } return false; });
  };
  const pane = (name) => ui.eval(`(() => { const r = [...document.querySelectorAll("[data-pane]")].find((e) => e.ariaLabel === ${JSON.stringify(name)})?.getBoundingClientRect(); return r && [screenX + r.x, screenY + r.y + 32, r.width, r.height - 32].map(Math.round); })()`);
  const card = () => ui.eval(`(({ x, y, width, height }) => [screenX + x, screenY + y, width, height].map(Math.round))(document.querySelector("main").getBoundingClientRect())`);
  /** The page without the buttons at its left, and as much at its right. */
  const inner = async () => { const [x, y, w, h] = await card(); return [x + 170, y, w - 340, h]; };
  /** The dialog that comes as `opens` runs: in the middle of the page at `box`, from its top. */
  const over = async (what, box, opens) => {
    // The buttons' own look under the pointer is no dialog: they are at the page's left edge.
    await real("keep");
    await opens();
    return until(what, async () => {
      const at = await changed(box);
      if (!at || at[2] < 200 || at[3] < 80) return false;
      const middle = at[0] + at[2] / 2;
      if (Math.abs(middle - (box[0] + box[2] / 2)) > 14 || at[1] > box[1] + box[3] / 2) throw new Error(`it is at ${at}, the page at ${box}`);
      return at;
    });
  };

  const asks = await openAsks();
  // No program here takes the test's payment: Chrome says so once it has looked, where a page of a window it thinks behind is
  // turned down at once (AbortError).
  await asks.click("#pay");
  await until("a payment is looked at", () => asks.eval(`said.pay && said.pay !== "asked"`));
  if ((await asks.eval("said.pay")) !== "NotSupportedError") throw new Error(`the payment ended with ${await asks.eval("said.pay")}`);
  await sleep(300);
  await over("a passkey is asked over the page", await inner(), () => asks.click("#passkey"));
  await sleep(300);
  picture("passkey");
  // It takes no key until a moment after it shows.
  await until("and turned down", async () => { await real("tap Escape"); await sleep(400); return asks.eval(`said.passkey !== "asked"`); });

  // What a page shares, where the system has no panel. Windows has its own.
  if (!process.argv[2].endsWith("yor-in-wine")) {
    await until("files can't be shared", async () => { await asks.click("#files"); return asks.eval(`said.files === "false"`); });
    const sheet = () => ui.eval(`document.querySelector("[role=alertdialog]")?.getAttribute("aria-label") ?? ""`);
    await asks.click("#share");
    await until("a page's share asks what to do with it", async () => (await sheet()) === "Share from localhost");
    await sleep(400);
    picture("share");
    await real("tap Escape");
    await until("Escape shares nothing", () => asks.eval(`said.share === "AbortError"`));
    await asks.click("#share");
    await until("again", async () => (await sheet()) !== "");
    await sleep(400);
    await real("tap Return");
    await until("Copy does", () => asks.eval(`said.share === "done"`));
  }

  // The sign-in of a pane is over that pane, though the other is Chrome's active tab.
  await open("/left");
  await real("tap Control_L+Alt_L+Shift_L+equal");
  await until("an empty pane and the bar", () => ui.eval(`!!document.querySelector("[data-pane].empty") && !!document.querySelector(".bar input")`));
  const empty = await until("its place", () => ui.eval(`(() => { const r = document.querySelector("[data-pane].empty").getBoundingClientRect(); return [screenX + r.x, screenY + r.y + 32, r.width, r.height - 32].map(Math.round); })()`));
  await ui.send("Input.insertText", { text: `http://127.0.0.1:${guarded.address().port}/` });
  await sleep(300);
  await over("the HTTP sign-in is over the pane that asks", empty, () => real("tap Return"));
  await sleep(300);
  picture("sign-in");
  for (const c of "crab") await real(`tap ${c}`);
  await real("tap Tab");
  for (const c of "claw") await real(`tap ${c}`);
  await real("tap Return");
  await until("and lets in", async () => (await list()).some((t) => t.title === "Reef"));
  if (!(await pane("Left"))) throw new Error("the split is gone");
  await sleep(500);
  await real("tap Escape");

  // A call shares a tab: its row is ringed, the others can take its place.
  const call = await openAsks();
  await call.eval(`window.stream = "asked"; navigator.mediaDevices.getDisplayMedia({ video: true }).then((s) => { stream = s; }, (e) => { stream = String(e); }); 1`);
  await until("a tab is shared", async () => { const got = await call.eval("typeof stream === 'string' ? stream : 'yes'"); if (got !== "yes") throw new Error(got); return true; });
  const row = (title) => `[...document.querySelectorAll("nav .row")].find((r) => r.textContent.includes(${JSON.stringify(title)}))`;
  await until("the tab a call shares has Arc's ring", () => ui.eval(`!!${row("Left")}?.classList.contains("shared") || !!${row("Left")}?.querySelector(".shared")`));
  picture("shared");
  await call.eval("stream.getTracks().forEach((t) => t.stop())");
  await until("until it stops", () => ui.eval(`!document.querySelector("nav .shared")`));

  // The developer tools.
  const tools = await open("/left");
  const whole = await tools.eval("innerWidth");
  await real("tap Control_L+Shift_L+i");
  const frontend = await until("the developer tools", () => target((url) => url.startsWith("devtools://")));
  const handle = `(async () => { const m = await import("./ui/legacy/legacy.js"); const s = m.InspectorView.InspectorView.instance().ownerSplit(); const r = s.element.shadowRoot.querySelector(".shadow-split-widget-resizer"), b = r.getBoundingClientRect(); return JSON.stringify({ drawn: !!s.element.shadowRoot.querySelector("[data-handle]"), x: b.x, y: b.y, w: b.width, h: b.height, dot: getComputedStyle(r, "::after").width }); })()`;
  const strip = await until("docked beside the page with Arc's handle", async () => { const got = JSON.parse(await frontend.eval(handle)); return got.drawn && Math.min(got.w, got.h) === 10 && got.dot === "6px" && got; });
  await until("the page ends where the handle begins", async () => {
    const [w, h] = await tools.eval("[innerWidth, innerHeight]");
    if (strip.w === 10 ? Math.abs(strip.x - w) > 1 || w >= whole : Math.abs(strip.y - h) > 1) throw new Error(`page ${w} ${h}, handle ${JSON.stringify(strip)}`);
    return true;
  });
  await sleep(500);
  picture("devtools");
  const at = await card(), from = [Math.round(at[0] + strip.x + strip.w / 2), Math.round(at[1] + strip.y + strip.h / 2 + (strip.w === 10 ? 40 : 0))];
  const was = await tools.eval(strip.w === 10 ? "innerWidth" : "innerHeight");
  const to = strip.w === 10 ? [from[0] - 60, from[1]] : [from[0], from[1] - 60];
  await real(`drag ${from.join(" ")} ${to.join(" ")}`);
  await real(`release ${to.join(" ")}`);
  await until("which drags", async () => Math.abs(was - (await tools.eval(strip.w === 10 ? "innerWidth" : "innerHeight")) - 60) < 6);
  await real("tap Control_L+Shift_L+i");
  await until("and they close", async () => !(await target((url) => url.startsWith("devtools://"))) && (await tools.eval("innerWidth")) === whole);

  // A page of another profile: its own window is out of sight.
  await send({ do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  const work = await ui.eval(`[...document.querySelectorAll("footer .space")].at(-1).dataset.icon.split(" ")[1]`);
  await send({ do: "newProfile", title: "Office", ids: [work] });
  await sleep(500);
  const other = await openAsks();
  await over("a passkey asked there is over it", await inner(), () => other.click("#passkey"));
  await sleep(300);
  picture("passkey-profile");
  await real("tap Escape");
  await until("and is turned down", () => other.eval(`said.passkey !== "asked"`));
  await real("keep");
  await other.eval(`setTimeout(() => file.showPicker(), 0)`);
  const picks = async () => { const at = await changed([0, 0, 1240, 800]); return at && at[2] > 300 && at[3] > 200; };
  await until("a file can be picked there", picks);
  await sleep(300);
  picture("file");
  await real("tap Escape");
  await until("or not", () => other.eval(`said.file === "cancelled"`));
  // The file window gives the page its focus back.
  await until("the page has the keyboard again", () => other.eval("document.hasFocus()"));
  await real("tap Control_L+Shift_L+i");
  await until("its developer tools are in a window of their own", async () => { const tools = await target((url) => url.startsWith("devtools://")); return tools && (await tools.eval("innerWidth > 400 && innerHeight > 300 && document.visibilityState === 'visible'")); });
  picture("devtools-profile");
  await until("the page keeps its size", async () => { await inPlace(ui, other); return true; });
  guarded.close();
  await quit();
});
