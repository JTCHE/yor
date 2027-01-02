// A link of another program that starts Cra goes where it does while Cra runs: a Little Window, as Settings ▸ Links has it. And a page
// Chromium itself starts on, which is Default's, in a space of another profile: the window closed under it, and Cra crashed.
import { readFileSync, writeFileSync } from "node:fs";
import { existsProfile, list, out, page, pages, quit, site, sleep, start, Target, test, until } from "./browser.mjs";

pages["/linked"] = `<title>Linked</title><h1>Linked</h1>`;
const profile = "6F2A1D0C-8B7E-4C55-9A43-1E0D5B7C2F18";
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));
const littles = async () => {
  let found = 0;
  for (const t of await interfaces()) {
    const ui = await Target.open(t.webSocketDebuggerUrl);
    if (await ui.eval(`!!document.querySelector(".little")`)) found++;
    ui.socket.close();
  }
  return found;
};

test("outside_link_start_test", async () => {
  const first = await start();
  // The sidebar is written once something in it changes.
  await first.eval(`craEngine.send(${JSON.stringify(JSON.stringify({ do: "createSpace", title: "Work", emoji: "💼" }))})`);
  await until("a second space", () => first.eval(`document.querySelector("h1").textContent.includes("Work")`));
  await sleep(1500);
  await quit();
  const file = `${out}/data/sidebar.json`, saved = JSON.parse(readFileSync(file, "utf8"));
  saved.profiles = [{ id: profile, name: "Office" }];
  for (const space of saved.spaces) space.profileID = profile;
  writeFileSync(file, JSON.stringify(saved));

  await start("data:text/html,<title>Plain</title>");
  await sleep(2000);
  await until("a page of Default's leaves the window open", async () => (await interfaces()).length === 1);
  await quit();

  await start("--single-argument", `${site}/linked`);
  await page("/linked");
  await until("in the space's own profile", existsProfile);
  await until("in a Little Window, beside the browser window", async () => (await interfaces()).length === 2 && (await littles()) === 1);
  await sleep(1000);
  if ((await list()).filter((t) => t.url === `${site}/linked`).length !== 1) throw new Error("its page is open twice");
  await quit();
});
