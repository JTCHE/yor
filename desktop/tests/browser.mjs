// What the tests of the whole browser share: Cra's window on Chromium, driven through the DevTools protocol and real keys,
// with pages of its own server. scripts/test-desktop-browser.sh runs each as <test>.mjs <chrome> <folder for the data and
// the pictures>.
import { spawn, execFileSync } from "node:child_process";
import { createServer } from "node:http";
import { existsSync, mkdirSync, readdirSync, writeFileSync } from "node:fs";


export const out = process.argv[3];
const PORT = 9333, TIMEOUT = 15000;
mkdirSync(`${out}/data`, { recursive: true });
/** Past the first launch, but for the test that is about it. */
/** Without the developer bar a page of this computer has by itself. */
export const settled = { hasSeenImportPrompt: true, disabledDefaultDeveloperHosts: ["127.0.0.1", "localhost"] };
if (!["onboarding_test", "panels_test"].includes(process.env.TEST) && !existsSync(`${out}/data/settings.json`)) writeFileSync(`${out}/data/settings.json`, JSON.stringify(process.env.TEST === "developer_test" ? { hasSeenImportPrompt: true } : settled));

/** What the test's own server answers, by path (a page, a film, `{ type, body }` or a redirect `{ to }`); what it was asked for, as "host/path"; and the cookies each came with. */
export const pages = {};
export const asked = [];
export const cookies = {};
/** The last headers each path was asked for with. */
export const headers = {};
/** A video, by ranges as a player asks for it. */
function video(q, r, data) {
  const [, from, to] = /bytes=(\d+)-(\d*)/.exec(q.headers.range ?? "") ?? [];
  const start = Number(from ?? 0), end = to ? Number(to) : data.length - 1;
  r.writeHead(from ? 206 : 200, { "content-type": "video/mp4", "accept-ranges": "bytes", "content-length": end - start + 1, ...(from ? { "content-range": `bytes ${start}-${end}/${data.length}` } : {}) });
  r.end(data.subarray(start, end + 1));
}
/** Those a page made by opening, and their cookies: a site without an icon is also asked for one, without cookies. */
export const opened = [], visits = {};
const server = createServer((q, r) => {
  const page = pages[q.url];
  asked.push(`${q.headers.host.split(":")[0]}${q.url}`);
  // The page itself, not what Yor asks of the same address after it (its icon).
  if (!headers[q.url] || q.headers["sec-fetch-mode"] === "navigate") headers[q.url] = q.headers;
  cookies[asked.at(-1)] = q.headers.cookie ?? "";
  if (q.headers["sec-fetch-mode"] === "navigate") {
    opened.push(asked.at(-1));
    visits[asked.at(-1)] = q.headers.cookie ?? "";
  }
  if (Buffer.isBuffer(page)) return video(q, r, page);
  if (page?.to) { r.writeHead(302, { location: page.to }); return r.end(); }
  if (page?.type) { r.writeHead(200, { "content-type": page.type }); return r.end(page.body); }
  r.writeHead(page ? 200 : 404, { "content-type": q.url.endsWith(".js") ? "text/javascript" : "text/html" });
  r.end(q.url.endsWith(".js") ? page ?? "" : page ? `<!doctype html><body style="background:#fff;font:20px sans-serif">${page}` : "");
}).listen(0, "127.0.0.1");
await new Promise((done) => server.once("listening", done));
export const site = `http://127.0.0.1:${server.address().port}`;

/** A profile besides Default has its folder. */
export const existsProfile = () => readdirSync(`${out}/data/Chromium`).some((name) => name.startsWith("Profile "));

export const sleep = (ms) => new Promise((done) => setTimeout(done, ms));
let step = "";
export async function until(what, ask, time = TIMEOUT) {
  step = what;
  let last;
  for (const end = Date.now() + time; Date.now() < end; await sleep(100)) {
    try { const got = await ask(); if (got) { console.log(`ok: ${what}`); return got; } last = got; } catch (e) { last = e.message; }
  }
  throw new Error(`${what} (last: ${JSON.stringify(last)})`);
}
/** The page is exactly over the interface's card, sidebar and edges around it. */
export const inPlace = (ui, page) => until("the page is in its place", async () => {
  const card = await ui.eval(`(({ x, y, width, height }) => [x, y, width, height].map(Math.round))(document.querySelector("main").getBoundingClientRect())`);
  const size = await page.eval(`[innerWidth, innerHeight]`);
  if (card[0] < 100 || Math.abs(card[2] - size[0]) > 1 || Math.abs(card[3] - size[1]) > 1) throw new Error(`card ${card}, page ${size}`);
  return true;
});
let shots = 0;
export const picture = (name) => { try { execFileSync("scrot", ["-o", `${out}/${String(++shots).padStart(2, "0")}-${name}.png`]); } catch (e) { console.log(`no picture: ${e.message}`); } };

export class Target {
  static async open(url) {
    const t = new Target();
    t.socket = new WebSocket(url);
    t.waiting = new Map();
    t.n = 0;
    await new Promise((done, fail) => { t.socket.onopen = done; t.socket.onerror = () => fail(new Error("no socket")); });
    t.socket.onmessage = ({ data }) => { const m = JSON.parse(data); const w = t.waiting.get(m.id); if (w) { t.waiting.delete(m.id); m.error ? w[1](new Error(m.error.message)) : w[0](m.result); } };
    return t;
  }
  send(method, params = {}) {
    return new Promise((done, fail) => {
      const id = ++this.n;
      this.waiting.set(id, [done, fail]);
      this.socket.send(JSON.stringify({ id, method, params }));
      setTimeout(() => fail(new Error(`${method} got no answer`)), 5000).unref();
    });
  }
  async eval(expression) {
    const r = await this.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true, userGesture: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
    return r.result.value;
  }
  async key(key, code, { ctrl = false, alt = false, shift = false } = {}) {
    const press = { key, code: key.length === 1 ? `Key${key.toUpperCase()}` : key, windowsVirtualKeyCode: code, modifiers: (alt ? 1 : 0) | (ctrl ? 2 : 0) | (shift ? 8 : 0) };
    await this.send("Input.dispatchKeyEvent", { type: "rawKeyDown", ...press });
    if (key === "Enter") await this.send("Input.dispatchKeyEvent", { type: "char", text: "\r", ...press });
    await this.send("Input.dispatchKeyEvent", { type: "keyUp", ...press });
  }
  async click(selector, button = "left") {
    const at = await this.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; })()`);
    for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) await this.send("Input.dispatchMouseEvent", { type, ...at, button, clickCount: 1 });
  }
}

export const list = async () => (await fetch(`http://127.0.0.1:${PORT}/json/list`)).json();
export const target = async (match) => { const found = (await list()).find((t) => match(t.url)); return found && Target.open(found.webSocketDebuggerUrl); };
export const page = (path) => until(`${path} is loaded`, async () => { const found = await target((url) => url === site + path); if (found && (await found.eval(`document.readyState !== "loading" && location.href !== "about:blank"`).catch(() => false))) return found;
  // The next try has its own: tools left on a page keep it awake.
  found?.socket.close();
});

// Keys and clicks as a person's: the DevTools protocol's own skip the browser's shortcuts.
const hands = spawn("python3", [new URL("real_keys.py", import.meta.url).pathname], { stdio: ["pipe", "pipe", "inherit"] });
let did = () => {};
hands.stdout.on("data", (said) => did(`${said}`.trim()));
export const real = (line) => new Promise((done, fail) => {
  const late = setTimeout(() => fail(new Error(`${line}: no answer`)), 5000);
  did = (said) => { clearTimeout(late); done(said); };
  hands.stdin.write(`${line}\n`);
});

/** Where in `box` (x, y, width, height on the screen) the picture is another than when `real("keep")` was said; undefined: nowhere. */
export const changed = async (box) => { const at = await real(`changed ${box.map(Math.round).join(" ")}`); return at ? at.split(" ").map(Number) : undefined; };

/** What the screen shows while `steps` run, picture by picture in <folder>/film/<name> [film.py]; only with FILM=1. */
export async function filmed(name, box, steps) {
  const camera = process.env.FILM && spawn("python3", [new URL("film.py", import.meta.url).pathname, `${out}/film/${name}`, ...box.map((n) => String(Math.round(n)))], { stdio: "inherit" });
  if (camera) await sleep(250);
  try { return await steps(); } finally { camera && camera.kill(); }
}

/** Another Cra beside it, on data of its own; `env`: more for it. Its interface, and how it ends. */
export async function another(name, env = {}) {
  const port = PORT + 1, data = `${out}/${name}`;
  mkdirSync(data, { recursive: true });
  writeFileSync(`${data}/settings.json`, JSON.stringify(settled));
  const other = spawn(process.argv[2], [`--remote-debugging-port=${port}`, "--remote-allow-origins=*", ...(process.env.BARE ? [] : ["--no-first-run", "--no-default-browser-check"]), ...(process.env.GPU ? [] : ["--disable-gpu"]), "--password-store=basic",
    "--window-size=900,600", "--window-position=300,120", ...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean)], { env: { CRA_PANELS: "0", ...process.env, CRA_DATA_DIR: data, ...env }, stdio: ["ignore", "inherit", "inherit"] });
  const gone = new Promise((done) => other.once("exit", (code, signal) => done(`${code ?? signal}`)));
  process.once("exit", () => other.kill("SIGKILL"));
  const ui = await until(`${name}'s interface opens`, async () => {
    const found = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.url.startsWith("chrome://yor"));
    return found && Target.open(found.webSocketDebuggerUrl);
  });
  await until("with its sidebar", () => still(ui));
  return { ui, async quit() {
    const { webSocketDebuggerUrl } = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json();
    (await Target.open(webSocketDebuggerUrl)).send("Browser.close").catch(() => {});
    const ended = await Promise.race([gone, sleep(TIMEOUT)]);
    if (ended !== "0") throw new Error(`${name} didn't end well: ${ended}`);
    console.log(`ok: ${name} quits`);
  } };
}

/** One without a way in for the tests, as a person's own is: `args` are all it is given, and it is looked at from outside. */
export function plain(env, ...args) {
  const at = { said: "" };
  const own = spawn(process.argv[2], ["--no-first-run", "--no-default-browser-check", ...(process.env.GPU ? [] : ["--disable-gpu"]), "--password-store=basic",
    ...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean), ...args], { env: { CRA_PANELS: "0", ...process.env, CRA_DATA_DIR: "", ...env }, stdio: ["ignore", "inherit", "pipe"] });
  own.stderr.on("data", (text) => { at.said += text; process.stderr.write(text); });
  const gone = new Promise((done) => own.once("exit", (code, signal) => done(`${code ?? signal}`)));
  process.once("exit", () => own.kill("SIGKILL"));
  /** As the session's end has it. */
  at.quit = async () => { own.kill("SIGTERM"); if ((await Promise.race([gone, sleep(TIMEOUT)])) === undefined) throw new Error("it doesn't end"); };
  return at;
}

let browser;
/** Settings, the import and the first launch are over the page here; panels_test, with CRA_PANELS=1, has the windows a person gets. */
export async function start(...more) {
  browser = spawn(process.argv[2], [`--remote-debugging-port=${PORT}`, "--remote-allow-origins=*", ...(process.env.BARE ? [] : ["--no-first-run", "--no-default-browser-check"]), ...(process.env.GPU ? [] : ["--disable-gpu"]), "--password-store=basic",
    "--window-size=1200,760", "--window-position=20,20", ...more, ...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean)],
    { env: { CRA_PANELS: "0", ...process.env, CRA_DATA_DIR: `${out}/data` }, stdio: ["ignore", "inherit", "inherit"] });
  const mine = browser;
  mine.gone = new Promise((done) => mine.once("exit", (code, signal) => { mine.ended = `${code ?? signal}`; done(); }));
  const ui = await until("Cra's interface opens", async () => { if (browser.ended) throw new Error(`the browser ended: ${browser.ended}`); return target((url) => url.startsWith("chrome://yor")); });
  await until("with its sidebar", () => still(ui));
  return ui;
}
/** Whether the sidebar is there and stays where it is: it slides in as a window opens, and a click would miss what it holds. */
async function still(ui) {
  const place = () => ui.eval(`(() => { const r = document.querySelector("aside")?.getBoundingClientRect(); return r && [r.x, r.y, r.width].join(); })()`);
  const one = await place();
  await sleep(150);
  return !!one && one === await place();
}
/** Until the browser has ended by itself, well. */
export const ended = () => until("Cra is gone", async () => { if (browser.ended && browser.ended !== "0") throw new Error(`it ended with ${browser.ended}`); return browser.ended === "0"; });
export async function quit() {
  const { webSocketDebuggerUrl } = await (await fetch(`http://127.0.0.1:${PORT}/json/version`)).json();
  (await Target.open(webSocketDebuggerUrl)).send("Browser.close").catch(() => {});
  await Promise.race([browser.gone, sleep(TIMEOUT)]);
  if (browser.ended !== "0") throw new Error(`the browser didn't end well: ${browser.ended}`);
  console.log("ok: quits");
}
export const titles = (ui) => ui.eval(`[...document.querySelectorAll("nav .title")].map((e) => e.textContent)`);
export const shown = (ui) => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.trim() ?? ""`);
/** `path` on the test's server, or a whole address. */
export async function go(ui, path) {
  await until("the command bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: path.startsWith("/") ? site + path : path });
  await until("takes the address", () => ui.eval(`document.querySelector(".bar .row.selected")?.textContent.includes("${path}")`));
  await ui.key("Enter", 13);
}

/** Runs a test: its steps are said as they pass, and a failure leaves a picture. */
export async function test(name, steps) {
  try {
    await steps();
    console.log(`${name}: ok`);
    process.exit(0);
  } catch (error) {
    picture("failure");
    console.error(`FAILED at "${step}": ${error.message}`);
    browser?.kill("SIGKILL");
    process.exit(1);
  }
}
