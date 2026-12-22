// The sites' icons in the real browser: one that comes after its page, a badge, a redirect, an incognito window, another profile,
// a site never opened, and those of a made-up person's Zen (make_home.py), which are SVG and ICO.
import { execFileSync } from "node:child_process";
import { asked, cookies, go, list, out, pages, page, picture, quit, site, sleep, start, Target, test, until } from "./browser.mjs";

const port = new URL(site).port;
const svg = (colour) => ({ type: "image/svg+xml", body: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 8 8"><rect width="8" height="8" fill="${colour}"/></svg>` });
// In the head, where alone Chromium looks for it, and by a script: only the page itself says it, not its text, which Cra reads.
const linked = (icon) => `<script>{ const l = document.createElement("link"); l.rel = "icon"; l.href = "${icon}"; document.head.append(l); }</script>`;
Object.assign(pages, {
  "/green.svg": svg("#00c800"), "/red.svg": svg("#c80000"), "/blue.svg": svg("#0000c8"), "/violet.svg": svg("#800080"),
  "/late": `<title>Late</title><script>const wear = (icon) => { document.querySelector("link")?.remove(); const l = document.createElement("link"); l.rel = "icon"; l.href = icon; document.head.append(l); }; setTimeout(() => wear("/green.svg"), 1500)</script>`,
  "/from": { to: "/to" }, "/to": `<title>Landed</title>${linked("/blue.svg")}`,
  "/secret": `<title>Secret</title>${linked("/violet.svg")}`,
  "/office": `<title>Office</title>${linked("/violet.svg")}`,
  // Its section's page has an icon; this one names none.
  "/app/deep": `<title>Deep</title><script>document.cookie = "who=me; path=/"</script>`, "/app": `<title>App</title><link rel="icon" href="/red.svg">`,
});
Object.assign(process.env, { CRA_IMPORT_HOME: `${out}/home` });
const hosts = "--host-resolver-rules=MAP *.example 127.0.0.1";

const send = (ui, command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
/** The middle of the icon the row or favorite named so shows: "green", … or what is there in its place. */
const colour = (ui, name) => ui.eval(`(() => {
  const row = [...document.querySelectorAll("aside [data-icon]")].find((i) => { const b = i.closest("button, .row"); return b && ((b.getAttribute("aria-label") ?? "") + " " + b.textContent + " " + (b.title ?? "")).includes(${JSON.stringify(name)}); });
  if (!row) return "no row";
  if (row.tagName !== "IMG") return "the square";
  if (!row.complete || !row.naturalWidth) return "loading";
  const c = document.createElement("canvas"); c.width = c.height = row.naturalWidth;
  const g = c.getContext("2d"); g.drawImage(row, 0, 0);
  const [r, v, b] = g.getImageData(c.width / 2, c.width / 2, 1, 1).data.map((x) => x > 100);
  return r && b ? "violet" : r ? "red" : v ? "green" : b ? "blue" : "dark";
})()`);
const wears = (ui, name, what, saying) => until(saying, async () => { const now = await colour(ui, name); if (now !== what) throw new Error(now); return true; });
const visit = async (ui, path, lands = path) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); return page(lands); };
const favorite = (ui) => send(ui, { do: "perform", title: "favoriteTab" });
const open = async (ui, address) => {
  await ui.key("t", 84, { ctrl: true });
  await go(ui, address);
  await until(`${address} is loaded`, async () => (await list()).some((t) => t.url === address && t.title === "Deep"));
};

test("favicon_test", async () => {
  execFileSync("python3", [new URL("make_home.py", import.meta.url).pathname, `${out}/home`, port]);
  let ui = await start(hosts);

  const late = await visit(ui, "/late");
  await wears(ui, "Late", "the square", "a page with no icon yet has the square, not Chromium's globe");
  await wears(ui, "Late", "green", "its icon, an SVG that comes after it, is shown without a reload");
  await favorite(ui);
  await wears(ui, "Late", "green", "among the favorites too");
  await late.eval(`wear("/red.svg")`);
  await wears(ui, "Late", "red", "a badge the page puts on it is shown");
  await late.eval(`wear("/green.svg")`);
  await wears(ui, "Late", "green", "and taken off");
  picture("late");

  await visit(ui, "/from", "/to");
  await wears(ui, "Landed", "blue", "a page that was redirected has the icon of where it landed");
  await favorite(ui);

  // A page without one: its site is asked, without cookies; not by a name that leads to this computer.
  await open(ui, `http://localhost:${port}/app/deep`);
  await wears(ui, "Deep", "red", "a page that names none has its site's");
  if (cookies["localhost/app"] !== "" || cookies["localhost/red.svg"] !== "") throw new Error(`asked with "${cookies["localhost/app"]}"`);
  console.log("ok: which was asked without cookies");
  // By another name for this computer, which could as well be a site's of its own.
  await open(ui, `http://public.example:${port}/app/deep`);
  await sleep(3000);
  if (asked.includes("public.example/app")) throw new Error("a site's name reached this computer");
  if (await ui.eval(`document.querySelector("[aria-current=page] [data-icon]").tagName`) !== "SPAN") throw new Error("it has an icon");
  console.log("ok: a name that leads to this computer isn't asked");

  // Incognito: its own tab alone.
  const known = (await list()).map((t) => t.id);
  await send(ui, { do: "perform", title: "newIncognitoWindow" });
  const hidden = await until("an incognito window opens", async () => {
    const other = (await list()).find((t) => t.url.startsWith("chrome://yor") && !known.includes(t.id));
    const one = other && await Target.open(other.webSocketDebuggerUrl);
    if (await one?.eval(`!!document.querySelector(".bar input")`)) return one;
    one?.socket.close();
  });
  await go(hidden, "/secret");
  const secret = await page("/secret");
  await wears(hidden, "Secret", "violet", "an incognito page's icon is shown");
  if (asked.filter((a) => a === "127.0.0.1/secret").length !== 1) throw new Error("Cra asked an incognito page's site itself");
  if (await ui.eval(`document.body.innerHTML.includes("secret")`)) throw new Error("another window heard of it");
  await secret.eval("window.close()").catch(() => {});
  await hidden.key("w", 87, { ctrl: true, shift: true });
  await until("it closes", async () => (await list()).filter((t) => t.url.startsWith("chrome://yor")).length === 1);

  // Another profile's space.
  await send(ui, { do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  await send(ui, { do: "perform", title: "newProfile" });
  await until("its profile's name", () => ui.eval(`!!document.querySelector("#profile-name")`));
  await ui.send("Input.insertText", { text: "Office" });
  await ui.key("Enter", 13);
  await until("this space ticked", () => ui.eval(`document.querySelector("[role=checkbox][aria-label=Work]")?.getAttribute("aria-checked") === "true"`));
  await sleep(400);
  await ui.key("Enter", 13);
  await until("it is made", () => ui.eval(`!document.querySelector("[role=dialog]")`));
  await visit(ui, "/office");
  await wears(ui, "Office", "violet", "a page of another profile has its icon");
  await visit(ui, "/to");
  await sleep(1500);
  await quit();

  // From what Chromium keeps, their pages not opened.
  ui = await start(hosts);
  await wears(ui, "Office", "violet", "after a restart a tab of that profile has it before it is opened");
  await ui.click(`button[data-icon^=dock]:not(.current)`);
  await until("the first space", () => ui.eval(`!document.querySelector("h1").textContent.includes("Work")`));
  await wears(ui, "Late", "green", "and the favorites");
  await wears(ui, "Landed", "blue", "the redirected one as well");
  if ((await list()).some((t) => t.type === "page" && [`${site}/late`, `${site}/office`].includes(t.url))) throw new Error("they were opened");
  picture("restarted");

  // Zen's: the made-up one is a Linux home's.
  if (process.argv[2].endsWith("cra-in-wine")) { await quit(); return; }
  await send(ui, { do: "perform", title: "importData" });
  const act = (title, more = {}) => send(ui, { do: "importing", title, ...more });
  const says = (text) => until(`"${text}"`, () => ui.eval(`document.querySelector("[role=dialog][aria-label=Import]")?.textContent.includes(${JSON.stringify(text)})`));
  await says("Import now to get connected");
  await act("pick", { url: "zen" });
  await says("3 of 3 spaces");
  await act("next");
  await act("skip");
  await says("Select spaces to import");
  await sleep(500);
  picture("zen");
  await act("next");
  await says("Everything is in place.");
  await act("next");
  await act("next");
  await wears(ui, "Mail", "green", "a favorite from Zen has its SVG icon before it is opened");
  await ui.click(`button[data-icon^=dock][aria-label="Reconstruct"]`);
  await wears(ui, "Build", "blue", "another its ICO");
  picture("imported");
  if (asked.some((a) => a.startsWith("tracker.example"))) throw new Error("the SVG loaded something");
  console.log("ok: the SVG ran and loaded nothing");
  await quit();
});
