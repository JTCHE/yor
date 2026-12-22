// What pages ask: alert, confirm and prompt in Cra's sheet over their own page, which goes with a reload; "Save password?" over the
// window; an HTTP sign-in, Chrome's own; and DNS over HTTPS in Settings.
import { createServer } from "node:http";
import { existsSync, readFileSync } from "node:fs";
import { go, list, out, page, pages, picture, real, site, sleep, start, test, until } from "./browser.mjs";

const ask = (path, name) => `<title>${name}</title><button id=b style="position:fixed;left:20px;top:20px;width:200px;height:80px" onclick="${path}">Ask</button><p id=said style="margin-top:140px"></p>`;
Object.assign(pages, {
  "/alert": ask("alert('One\\nTwo'); said.textContent = 'done'", "Alert"),
  "/confirm": ask("said.textContent = confirm('Sure?')", "Confirm"),
  "/prompt": ask("said.textContent = prompt('Name?', 'Crab')", "Prompt"),
  "/late": "<title>Late</title><script>setTimeout(() => alert('Late'), 500)</script>",
  "/login": "<title>Login</title><p>Sign in</p><form action=/in><input id=u name=u autocomplete=username><input id=p name=p type=password autocomplete=current-password><button id=go>Go</button></form>",
  "/in?u=crab&p=shell-of-a-crab": "<title>In</title><p>Welcome</p>",
});
const guarded = createServer((q, r) => {
  const signed = q.headers.authorization === `Basic ${Buffer.from("crab:claw").toString("base64")}`;
  r.writeHead(signed ? 200 : 401, { "content-type": "text/html", ...(signed ? {} : { "www-authenticate": 'Basic realm="Reef"' }) });
  r.end(signed ? "<title>Reef</title>in" : "<title>No</title>no");
}).listen(0, "127.0.0.1");
await new Promise((done) => guarded.once("listening", done));

test("asks_test", async () => {
  const ui = await start("--window-size=1200,820");
  const sheet = (more = "") => ui.eval(`(() => { const e = document.querySelector("[role=alertdialog]"); return e ? ${more || "e.getAttribute('aria-label')"} : ""; })()`);
  const at = async (x, y) => ui.eval(`(({ x, y }) => [screenX + x + ${x}, screenY + y + ${y}].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`);
  const open = async (path) => { await real("tap Control_L+t"); await go(ui, path); const p = await page(path); await sleep(500); return p; };
  // It has the keyboard. The page's own focus still settles just after: a key within those milliseconds goes to it.
  const keys = async () => (await ui.eval("document.hasFocus()")) && (await sleep(400), true);
  const gone = () => until("the sheet goes", async () => (await sheet()) === "");
  const says = `127.0.0.1:${new URL(site).port} says`;

  await open("/alert");
  await real(`click ${await at(60, 60)}`);
  await until("alert() is Cra's sheet, named by its site", async () => (await sheet()) === says && keys());
  picture("alert");
  if ((await sheet("e.querySelector('p').textContent")) !== "One\nTwo") throw new Error("not the page's words");
  await real("tap Return");
  await gone();
  const confirms = await open("/confirm");
  await real(`click ${await at(60, 60)}`);
  await until("confirm()", async () => (await sheet()) === says && keys());
  await real("tap Escape");
  await gone();
  await until("Escape says no", () => confirms.eval("said.textContent === 'false'"));
  await sleep(300);
  await real(`click ${await at(60, 60)}`);
  await until("again", async () => (await sheet()) === says && keys());
  await real("tap Return");
  await until("Return says yes", () => confirms.eval("said.textContent === 'true'"));
  const prompts = await open("/prompt");
  await real(`click ${await at(60, 60)}`);
  await until("prompt() with its text", () => ui.eval(`document.activeElement?.value === "Crab"`));
  picture("prompt");
  await real("tap x");
  await real("tap Return");
  await until("sends what is typed over it", () => prompts.eval("said.textContent === 'x'"));

  // A page that asks and then goes.
  await open("/late");
  await until("one asks by itself", async () => (await sheet()) === says && keys());
  await real("tap Control_L+w");
  await gone();
  await until("and closes with its tab", async () => !(await list()).some((t) => t.url === `${site}/late`));

  const form = await open("/login");
  await form.eval("u.focus()");
  for (const c of "crab") await real(`tap ${c}`);
  await real("tap Tab");
  for (const c of "shell-of-a-crab") await real(`tap ${c === "-" ? "minus" : c}`);
  await real("tap Return");
  await page("/in?u=crab&p=shell-of-a-crab");
  await until("the password is offered", async () => (await sheet()) === "Save password for 127.0.0.1?");
  picture("password");
  await real("tap Return");
  await gone();
  await until("and kept", () => { const f = `${out}/data/Chromium/Default/Login Data`; return existsSync(f) && [f, `${f}-wal`].some((p) => existsSync(p) && readFileSync(p).includes("/login")); });

  // Chrome's own, over the page: it takes the keys as it shows.
  await real("tap Control_L+t");
  await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: `http://127.0.0.1:${guarded.address().port}/` });
  await sleep(300);
  await real("tap Return");
  await sleep(4000);  // a page of the browser's own dialogs: nothing tells it is there
  picture("sign-in");
  for (const c of "crab") await real(`tap ${c}`);
  await real("tap Tab");
  for (const c of "claw") await real(`tap ${c}`);
  await real("tap Return");
  await until("the HTTP sign-in lets in", async () => (await list()).some((t) => t.title === "Reef"));

  await until("Chrome saves that one too", async () => (await sheet()) && ui.eval("document.hasFocus()"));
  await real("tap Escape");
  await gone();
  await real("tap Control_L+comma");
  await until("Settings", () => ui.eval(`!!document.querySelector("[role=dialog][aria-label='Settings']")`));
  await ui.eval(`[...document.querySelectorAll("[role=tab]")].find((e) => e.textContent === "Privacy").click()`);
  const menu = `document.querySelector("select[aria-label='DNS over HTTPS']")`;
  await until("DNS over HTTPS is there", () => ui.eval(`${menu}?.value === "automatic"`));
  await ui.eval(`(${menu}.value = "off", ${menu}.dispatchEvent(new Event("change", { bubbles: true })), 0)`);
  await until("and changes in Chromium", () => ui.eval(`${menu}.value === "off" && document.body.textContent.includes("Lookups go in plain text")`));
  picture("dns");
  guarded.close();
});
