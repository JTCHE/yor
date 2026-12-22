// Settings ▸ Sync in two real browsers at once, over one folder picked in the system's own dialog: what the first has, the
// second takes; then each gets the other's new tabs while both run, and after a restart.
import { existsSync, mkdirSync, readFileSync } from "node:fs";
import { another, go, pages, picture, quit, real, site, sleep, start, test, titles, until } from "./browser.mjs";

Object.assign(pages, { "/desk": "<title>From the desk</title>", "/laptop": "<title>From the laptop</title>", "/own": "<title>Its own</title>", "/late": "<title>Late one</title>" });
const folder = "/tmp/s", manifest = `${folder}/Cra/manifest.json`;
const writer = () => JSON.parse(readFileSync(manifest)).device;

test("sync_test", async () => {
  mkdirSync(folder);
  process.env.CRA_SYNC_DEVICE = "Desk";
  const has = (ui, title, there = true) => until(`${title} is ${there ? "there" : "gone"}`, async () => (await titles(ui)).includes(title) === there, 25000);
  const open = async (ui, path, title) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); await has(ui, title); };
  const settings = `document.querySelector("[role=dialog][aria-label=Settings]")`;
  const says = (ui, text) => until(`Settings says “${text}”`, () => ui.eval(`${settings}.textContent.includes(${JSON.stringify(text)})`));
  const press = (ui, name) => until(`presses ${name}`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("button")].find((e) => (e.getAttribute("aria-label") ?? e.textContent.trim()) === ${JSON.stringify(name)} && !e.disabled); b?.click(); return !!b; })()`));
  const openSync = async (ui) => {
    await ui.key(",", 188, { ctrl: true });
    await until("the first tab", () => ui.eval(`(() => { const tab = document.querySelector("[role=tab][aria-label=Cra]"); tab?.click(); return !!tab; })()`));
  };
  const useFolder = async (ui) => {
    await press(ui, "Sync through a folder in Dropbox, OneDrive or a similar service: Use a Folder…");
    await sleep(2500);
    picture("folder-dialog");
    for (const key of ["slash", "t", "m", "p", "slash", "s"]) await real(`tap ${key}`);
    await sleep(600);
    picture("folder-typed");
    await real("tap Return");
  };

  let ui = await start();
  await open(ui, "/desk", "From the desk");
  await openSync(ui);
  await says(ui, "Spaces, tabs, settings and shortcuts sync. Logins and history stay on each computer.");
  await sleep(400);
  picture("off");
  await useFolder(ui);
  await says(ui, "/tmp/s");
  await says(ui, "Synced ");
  await until("the bundle is Desk's", () => existsSync(manifest) && writer() === "Desk");
  await ui.key("Escape", 27);

  const laptop = await another("laptop", { CRA_SYNC_DEVICE: "Laptop" });
  await open(laptop.ui, "/own", "Its own");
  await openSync(laptop.ui);
  await useFolder(laptop.ui);
  await until("the question comes", () => laptop.ui.eval(`document.body.textContent.includes("Use the sidebar from your other computer?") && document.body.textContent.includes("Desk saved ")`));
  await sleep(500);
  picture("question");
  await until("every button is whole", () => laptop.ui.eval(`[...document.querySelectorAll("[role=alertdialog] button, [role=dialog] footer button")].every((e) => e.scrollWidth <= e.clientWidth)`));
  await until("with its buttons", () => laptop.ui.eval(`(() => { const b = [...document.querySelectorAll("button")].find((e) => e.textContent.startsWith("Use That Sidebar")); b?.click(); return !!b; })()`));
  await says(laptop.ui, "Also on Desk");
  await has(laptop.ui, "From the desk");
  await has(laptop.ui, "Its own", false);
  await sleep(300);
  picture("on");
  await laptop.ui.key("Escape", 27);

  // Both run: a folder's change is seen as it comes.
  await open(laptop.ui, "/laptop", "From the laptop");
  await has(ui, "From the laptop");
  await open(ui, "/late", "Late one");
  await has(laptop.ui, "Late one");
  picture("both");
  await laptop.quit();
  await quit();
  ui = await start();
  await has(ui, "From the laptop");
  await openSync(ui);
  await says(ui, "Also on Laptop");
  await press(ui, "Sync folder: Stop Syncing");
  await says(ui, "Use a Folder…");
  await quit();
});
