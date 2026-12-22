// "Import from Another Browser…" in the real browser: a made-up person's Chrome (make_home.py), from Settings to the sites
// that know them, still after a restart; and the exports under it.
import { execFileSync } from "node:child_process";
import { existsSync } from "node:fs";
import { cookies, go, list, out, pages, picture, quit, site, sleep, start, target, test, titles, until } from "./browser.mjs";

const port = new URL(site).port, on = (host, path) => `http://${host}:${port}${path}`;
Object.assign(pages, { "/me": "<title>Me</title><h1>Me</h1>", "/again": "<title>Again</title><h1>Again</h1>" });
const hosts = "--host-resolver-rules=MAP *.example 127.0.0.1, MAP example.com 127.0.0.1";
Object.assign(process.env, { CRA_IMPORT_HOME: `${out}/home`, CRA_IMPORT_KEYRING: "a secret in the keyring", CRA_TEST_EXPORT_DATA: "1" });

test("import_test", async () => {
  execFileSync("python3", [new URL("make_home.py", import.meta.url).pathname, `${out}/home`, port]);
  let ui = await start(hosts);
  const box = `document.querySelector("[role=dialog][aria-label=Import]")`;
  const heading = (text) => until(`"${text}"`, () => ui.eval(`(() => { const h = [...${box}.querySelectorAll("h1")]; return h.length === 1 && h[0].textContent === ${JSON.stringify(text)}; })()`));
  const button = (text, within = box) => until(`presses ${text}`, () => ui.eval(`(() => { const b = [...${within}.querySelectorAll("button")].find((e) => (e.getAttribute("aria-label") ?? e.textContent.trim()) === ${JSON.stringify(text)} && !e.disabled); b?.click(); return !!b; })()`));
  const visit = async (host, path) => {
    await ui.key("t", 84, { ctrl: true });
    await go(ui, on(host, path));
    await until(`${host}${path} is loaded`, async () => (await list()).some((t) => t.type === "page" && t.url === on(host, path)) && `${host}${path}` in cookies);
    return cookies[`${host}${path}`];
  };
  const signedIn = async (path) => {
    const all = await visit("signed.example", path), sub = await visit("only.signed.example", path);
    if (all !== "session=in" || sub.split("; ").sort().join() !== "host=here,session=in") throw new Error(`cookies: ${all} | ${sub}`);
    console.log("ok: the sites get their cookies, and only the good ones");
  };
  const saved = () => until("the passwords are in Chromium's own list", async () => {
    await ui.key("t", 84, { ctrl: true });
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: "chrome://password-manager/passwords" });
    await sleep(400);
    await ui.key("Enter", 13);
    const page = await until("the password manager opens", () => target((url) => url.startsWith("chrome://password-manager")));
    const found = await until("which lists them", () => page.eval(`new Promise((done) => chrome.passwordsPrivate.getSavedPasswordList((l) => done(l.length && JSON.stringify(l.map((p) => p.username).sort()))))`));
    if (found !== '["ada","ada@old.example"]') throw new Error(found);
    return true;
  });
  const remembers = () => until("the bar knows the old history", async () => {
    await ui.key("t", 84, { ctrl: true });
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: "quagga" });
    await until("and finds it", () => ui.eval(`document.querySelector(".bar").textContent.includes("Quagga breeding")`));
    await ui.key("Escape", 27);
    return until("the bar shuts", async () => { if (await ui.eval(`!!document.querySelector(".bar input")`)) { await ui.key("Escape", 27); return false; } return true; });
  });

  // From Settings.
  await ui.key(",", 188, { ctrl: true });
  await until("Settings opens", () => ui.eval(`(() => { const tab = document.querySelector("[role=tab][aria-label=Cra]"); tab?.click(); return !!tab; })()`));
  await until("Settings names the browsers here", () => ui.eval(`document.querySelector("[aria-label=Settings]").textContent.includes("Bring tabs and passwords from Chrome, Firefox and more.")`));
  picture("your-data");
  await button("Export spaces and tabs as text: Export Data", "document");
  await until("the text is written", () => existsSync(`${out}/data/data-export.md`));
  await button("Import from another browser: Import…", "document");
  await heading("Import now to get connected");
  await sleep(500);
  picture("source");
  await button("Chrome");
  await until("it is read", () => ui.eval(`${box}.textContent.includes("1 of 1 space")`));
  picture("picked");
  await button("Continue");
  await heading("Unlock your data for import");
  await sleep(400);
  picture("unlock");
  await button("Continue");
  await heading("Select spaces to import");
  await until("the preview has the page's icon", () => ui.eval(`(() => { const i = ${box}.querySelector(".mock li img"); return i?.complete && i.naturalWidth === 32; })()`));
  await sleep(400);
  picture("spaces");
  await button("Continue");
  await until("everything comes over", () => ui.eval(`${box}.textContent.includes("Everything is in place.")`));
  await sleep(300);
  picture("imported");
  const tiles = await ui.eval(`[...${box}.querySelectorAll(".tile")].map((e) => e.getAttribute("aria-label")).join("; ")`);
  if (!tiles.includes("2 passwords") || !tiles.includes("2 cookies") || await ui.eval(`!!${box}.querySelector(".failed")`)) throw new Error(tiles);
  await button("Continue");
  await heading("You're all set");
  await sleep(400);
  picture("all-set");
  await button("Continue");
  await until("it shuts on the new space", async () => !(await ui.eval(`!!${box}`)) && (await titles(ui)).includes("Docs"));
  // Chromium's own store has the icon, for the page nobody has opened yet.
  await until("with the old icons", () => ui.eval(`(async () => {
    const i = [...document.querySelectorAll("nav img")].find((e) => e.src.includes(encodeURIComponent("https://example.com/docs")));
    if (!i?.complete) return false;
    const c = new OffscreenCanvas(1, 1).getContext("2d"); c.drawImage(i, 0, 0, 1, 1);
    const [r, g, b] = c.getImageData(0, 0, 1, 1).data; if (Math.abs(r - 200) > 6 || Math.abs(b - 60) > 6) throw new Error([r, g, b].join()); return true; })()`));
  picture("space");
  await signedIn("/me");
  await saved();
  await remembers();

  await sleep(800);
  await quit();
  ui = await start(hosts);
  await until("the space is there the next time", async () => (await titles(ui)).includes("Docs"));
  const again = await visit("signed.example", "/again");
  if (again !== "session=in") throw new Error(`cookies: ${again}`);
  await saved();
  await remembers();
  await quit();
});
