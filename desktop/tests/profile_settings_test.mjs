// Settings ▸ Profiles and General in the real browser: an engine, a download folder and a name for one profile only, one of Chromium's
// pages in it, and its folder gone once it is deleted.
import { existsSync, mkdirSync, readFileSync, readdirSync } from "node:fs";
import { existsProfile, go, out, page, pages, picture, quit, real, site, sleep, start, target, test, until } from "./browser.mjs";

pages["/files"] = `<title>Files</title><a id=get download="notes.txt" href="data:text/plain,hello">get</a>`;
for (const words of ["cats%20dogs"]) pages[`/find?w=${words}`] = "<title>Found</title><h1>Found</h1>";

test("profile_settings_test", async () => {
  let ui = await start("--window-size=1000,800");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const press = (label) => ui.eval(`document.querySelector('[role=dialog] [aria-label="${label}"]').click()`);
  const open = async () => { await send({ do: "openSettings", title: "profiles" }); await until("Settings ▸ Profiles opens", () => ui.eval(`!!document.querySelector("[role=option]")`)); };
  const choose = (name) => until(`${name} is chosen`, () => ui.eval(`(() => { const row = [...document.querySelectorAll("[role=option]")].find((e) => e.querySelector("span").textContent === "${name}"); if (row?.getAttribute("aria-selected") !== "true") { row?.click(); return false; } return true; })()`));
  const chosen = (row) => ui.eval(`document.querySelector('select[aria-label="${row}"]').selectedOptions[0].textContent`);
  const pick = (row, option) => ui.eval(`(() => { const s = document.querySelector('select[aria-label="${row}"]'); s.value = [...s.options].find((o) => o.textContent === "${option}").value; s.dispatchEvent(new Event("change", { bubbles: true })); })()`);
  const spaces = () => ui.eval(`JSON.stringify([...document.querySelectorAll("footer .space")].map((e) => e.dataset.icon.split(" ")[1]))`).then(JSON.parse);
  await sleep(500);

  await send({ do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  const [, work] = await spaces();
  await send({ do: "newProfile", title: "Office", ids: [work] });
  await open();
  await choose("Office");
  await until("its Chromium profile loads", existsProfile);
  await until("with Chrome's engines", () => ui.eval(`[...document.querySelector('select[aria-label="Search engine"]').options].some((o) => o.textContent === "DuckDuckGo")`));
  await until("and its languages", () => ui.eval(`/English/.test([...document.querySelectorAll(".setting")].find((e) => e.textContent.includes("Website languages")).textContent)`));
  await send({ do: "engine", title: "add", url: `${site}/find?w=%s` });
  await until("an engine is added", () => ui.eval(`[...document.querySelector('select[aria-label="Search engine"]').options].some((o) => o.textContent.startsWith("127"))`));
  const own = await ui.eval(`[...document.querySelector('select[aria-label="Search engine"]').options].find((o) => o.textContent.startsWith("127")).textContent`);
  await pick("Search engine", own);
  await until("and picked", async () => (await chosen("Search engine")) === own);
  await sleep(400);
  picture("profiles");
  const folder = `${out}/office`;
  mkdirSync(folder, { recursive: true });
  const id = readdirSync(`${out}/data/Chromium`).find((n) => n.startsWith("Profile ")).slice(8);
  await send({ do: "folderPicked", title: `downloads ${id}`, path: folder });
  await until("its downloads have a folder", async () => (await chosen("Download location")) === "office");
  await choose("Default");
  if ((await chosen("Search engine")) !== "Google" || (await chosen("Download location")) === "office") throw new Error("Default changed too");
  console.log("ok: Default keeps its own");
  await choose("Office");
  await press("Rename Profile…");
  await until("a new name is asked for", () => ui.eval(`document.querySelector("[role=alertdialog] input")?.value === "Office"`));
  await sleep(400);
  picture("rename");
  await ui.send("Input.insertText", { text: "Atelier" });
  await real("tap Return");
  await until("and taken", () => ui.eval(`[...document.querySelectorAll("[role=option] span")].some((e) => e.textContent === "Atelier") && !document.querySelector("[role=alertdialog]")`));
  await real("tap Escape");
  await until("Settings close", () => ui.eval(`!document.querySelector("[role=dialog]")`));

  // The words typed in its space go to its engine.
  await real("tap Control_L+t");
  await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "cats dogs" });
  await sleep(300);
  await real("tap Return");
  await page("/find?w=cats%20dogs");
  await real("tap Control_L+t");
  await go(ui, "/files");
  const files = await page("/files");
  await files.eval(`document.querySelector("#get").click()`);
  await until("a download is in its folder", () => existsSync(`${folder}/notes.txt`) && readFileSync(`${folder}/notes.txt`, "utf8") === "hello");

  await send({ do: "focusSpace", id: (await spaces())[0] });
  await open();
  await choose("Atelier");
  await ui.eval(`[...document.querySelectorAll(".data button")].find((e) => e.textContent.includes("Privacy and Security")).click()`);
  await until("a page of Chromium's opens", () => target((url) => url.startsWith("chrome://settings/privacy")));
  await until("in its space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  await sleep(700);
  picture("privacy");
  await quit();
  const kept = (name) => JSON.parse(readFileSync(`${out}/data/Chromium/${name}/Preferences`, "utf8"));
  const theirs = kept(`Profile ${id}`), mine = kept("Default");
  if (theirs.profile.name !== "Atelier" || theirs.download?.default_directory !== folder || mine.download?.default_directory) throw new Error(`names and folders: ${theirs.profile.name}, ${theirs.download?.default_directory}, ${mine.download?.default_directory}`);
  console.log("ok: Chromium has its name and folder");

  ui = await start("--window-size=1000,800");
  await send({ do: "setProfile", id: work });
  await open();
  await choose("Atelier");
  await until("no space uses it", () => ui.eval(`!document.querySelector('[aria-label="Delete Profile…"]').disabled`));
  if ((await chosen("Search engine")) !== own) await until("its engine is back", async () => (await chosen("Search engine")) === own);
  await press("Delete Profile…");
  await until("Cra asks", () => ui.eval(`document.querySelector("[role=alertdialog] h2")?.textContent === "Delete “Atelier”?"`));
  await sleep(400);
  picture("delete");
  await real("tap Return");
  await until("it is gone", () => ui.eval(`document.querySelectorAll("[role=option]").length === 1`));
  await send({ do: "openSettings", title: "general" });
  await until("General is Default's engine", async () => (await chosen("Search engine")) === "Google");
  await sleep(300);
  picture("general");
  await send({ do: "setSetting", title: "startOnNewTab", url: "on" });
  await quit();
  ui = await start("--window-size=1000,800");
  if (existsProfile()) throw new Error("its folder is still there");
  console.log("ok: and its folder too");
  await until("it starts on a new tab", () => ui.eval(`!!document.querySelector(".bar input") && !document.querySelector("[aria-current=page]")`));
  await quit();
});
