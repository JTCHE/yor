// Settings ▸ General ▸ Language in the real browser: another one is picked, Restart quits Yor and opens it again, in that language, while
// websites are still told the computer's.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { ended, out, page, pages, picture, quit, site, sleep, start, target, test, until } from "./browser.mjs";

const windows = process.argv[2].endsWith("yor-in-wine");
pages["/said"] = "<title>Said</title><h1>Said</h1>";
/** The browser's windows on the screen. */
const shown = () => execFileSync("xwininfo", ["-root", "-tree"]).toString().split("\n").filter((l) => /\s([89]\d\d|1\d\d\d)x[4-9]\d\d\+/.test(l)).length;

// promise: #2539
test("language_test", async () => {
  let ui = await start(`${site}/said`);
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const told = async () => (await page("/said")).eval("JSON.stringify([navigator.language, ...navigator.languages])");
  const languages = await told();
  await send({ do: "openSettings", title: "general" });
  const menu = `document.querySelector("[data-row=language] select")`;
  await until("Settings has the language", () => ui.eval(`!!${menu}`));
  const offered = JSON.parse(await ui.eval(`JSON.stringify([...${menu}.options].map((o) => o.textContent))`));
  if (offered.join() !== "Same as computer,English,Français") throw new Error(`it offers ${offered}`);
  if (await ui.eval(`!!document.querySelector("[data-row=language] button")`)) throw new Error("Restart before there is a need");
  await ui.eval(`(() => { const s = ${menu}; s.value = "fr"; s.dispatchEvent(new Event("change", { bubbles: true })); })()`);
  await until("Restart is beside it", () => ui.eval(`document.querySelector("[data-row=language] button")?.textContent === "Restart Yor"`));
  await ui.eval(`document.querySelector("[data-row=language]").scrollIntoView({ block: "center" })`);
  await sleep(300);
  picture("picked");
  const before = windows || shown();
  await ui.eval(`document.querySelector("[data-row=language] button").click()`).catch(() => {});
  await ended();
  if (!before) throw new Error("no window was there to begin with");
  if (windows) {
    ui = await until("it opens again by itself", () => target((url) => url.startsWith("chrome://yor")), 30000);
  } else {
    // It is started as from the menu, with no tools to look at it by: its window is there, then this one is ended.
    await until("it opens again by itself", () => shown() > 0, 30000);
    await sleep(2500);
    picture("again");
    execFileSync("pkill", ["-TERM", "-x", "yor-browser"]);
    await until("and ends", () => shown() === 0);
    await sleep(1000);
    ui = await start(`${site}/said`);
  }
  await until("it speaks French", () => ui.eval(`[...document.querySelectorAll("nav button, aside button")].some((e) => /Nouvel onglet/.test(e.textContent + e.ariaLabel))`));
  picture("french");
  if (!(await ui.eval(`(() => { const p = document.querySelector(".card p"); return p.scrollHeight <= p.clientHeight; })()`))) throw new Error("the empty Favorites lose a line");
  if (JSON.parse(readFileSync(`${out}/data/settings.json`, "utf8")).language !== "fr") throw new Error("it isn't kept");
  if (!windows && (await told()) !== languages) throw new Error(`websites are told ${await told()}, not ${languages}`);
  console.log(`ok: websites are told ${languages}`);
  await quit();
});
