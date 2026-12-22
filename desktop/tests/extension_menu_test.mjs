// What an extension adds to its button's menu, its access to the site, its side panel, the command bar's row, Settings' page, and an old (V2) one.
import { go, page, pages, picture, real, sleep, start, target, test, until } from "./browser.mjs";

pages["/one"] = `<title>Page One</title><h1>One</h1>`;
const folders = ["extension-panel", "extension-v2"].map((f) => new URL(f, import.meta.url).pathname).join(",");

test("extension_menu_test", async () => {
  const ui = await start(`--load-extension=${folders}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  await until("a Manifest V2 extension runs", async () => (await one.eval("document.documentElement.dataset.old")) === "here");

  const tile = `document.querySelector('.popover [aria-label="Cra panel"]')`;
  const menu = async () => {
    await ui.eval("document.querySelector('.popover') || document.querySelector('.sites').click()");
    await until("the site controls", () => ui.eval(`!!${tile}`));
    await ui.eval(`${tile}.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true, clientX: 100, clientY: 200 }))`);
    return until("its menu", () => ui.eval(`(() => { const all = [...document.querySelectorAll("[role^=menuitem]")].map((r) => r.textContent.trim()); return all.length && all; })()`));
  };
  const pick = (text) => ui.eval(`(() => { const row = [...document.querySelectorAll("[role^=menuitem]")].find((r) => r.textContent.includes(${JSON.stringify(text)})); row?.click(); return !!row; })()`);
  const rows = await menu();
  for (const each of ["Open the panel", "Often", "This Can Read and Change Site Data", "Manage Extension"]) if (!rows.some((r) => r.includes(each))) throw new Error(`no row ${each}: ${rows}`);
  picture("menu");

  const width = () => one.eval("innerWidth");
  const before = await width();
  await pick("Open the panel");
  const panel = await until("its own row opens its side panel", () => target((url) => url.endsWith("/panel.html")));
  await until("beside the page, which is narrower", async () => (await width()) < before - 200);
  await until("and is shown", async () => (await panel.eval("innerWidth")) > 200 && (await panel.eval("document.visibilityState")) === "visible");
  await sleep(500);
  picture("panel");

  await menu();
  await pick("Often");
  await until("a box ticked in it stays so", async () => { await menu(); return ui.eval(`[...document.querySelectorAll("[role^=menuitem]")].some((r) => r.textContent.includes("Often") && (r.getAttribute("aria-checked") === "true" || r.textContent.includes("✓")))`); });
  await real("tap Escape");
  await real("tap Escape");

  await real("tap Control_L+t");
  await until("the command bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "Cra pan" });
  await until("the command bar has it", () => ui.eval(`[...document.querySelectorAll("[role=option]")].some((r) => r.textContent.includes("Extension: Cra panel") && r.querySelector("img"))`));
  await ui.eval(`[...document.querySelectorAll("[role=option]")].find((r) => r.textContent.includes("Extension: Cra panel")).click()`);
  const worker = await until("its worker", () => target((url) => url.endsWith("/worker.js")));
  await until("and runs it", () => worker.eval("chrome.storage.local.get('pressed').then((s) => s.pressed === true)"));

  await ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify({ do: "openSettings", title: "extensions" }))})`);
  await until("Settings lists both, with their versions", () => ui.eval(`["Cra old 1.0", "Cra panel 1.0"].every((n) => [...document.querySelectorAll(".setting b")].some((b) => b.textContent === n))`));
  await sleep(300);
  picture("settings");
});
