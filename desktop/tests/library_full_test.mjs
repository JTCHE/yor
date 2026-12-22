// The Library's button over a Downloads folder as a used computer has it: thousands of files, dates before 1970, sizes past
// 2^32, names in every script, links to nothing, files nobody may read. The pointer rests on the button, then clicks it.
import { chmodSync, existsSync, mkdirSync, symlinkSync, truncateSync, utimesSync, writeFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { picture, quit, real, sleep, start, test, until } from "./browser.mjs";

/** Under Wine, the folder Windows calls Downloads. */
const home = process.env.HOME, users = `${process.env.WINEPREFIX}/drive_c/users`;
const folder = process.env.WINEPREFIX ? `${users}/${execFileSync("id", ["-un"]).toString().trim()}/Downloads` : `${home}/Downloads`;

test("library_full_test", async () => {
  if (!process.env.WINEPREFIX || existsSync(users)) mkdirSync(folder, { recursive: true });
  const make = (name, seconds = Date.now() / 1000 - 86400, size = 3) => {
    writeFileSync(`${folder}/${name}`, "abc");
    if (size !== 3) truncateSync(`${folder}/${name}`, size);
    utimesSync(`${folder}/${name}`, seconds, seconds);
  };
  for (let i = 0; i < 4000; i++) make(`file ${i}.${["pdf", "zip", "exe", "msi", "lnk", "url", "docx", "jpg"][i % 8]}`, 1_600_000_000 + i);
  const now = Date.now() / 1000;
  make("before 1970.txt", -500_000_000);
  make("tomorrow.txt", now + 90_000);
  make("far off.txt", 4_000_000_000);
  make("big.iso", now - 5, 5 * 1024 ** 3);
  make("desktop.ini", now - 6);
  make("Raccourci.lnk", now - 7);
  make("été – 日本語 😀 & 50% #1 +.pdf", now - 8);
  make("setup.exe", now - 9);
  make("no extension", now - 10);
  make("unreadable.zip", now - 4);
  chmodSync(`${folder}/unreadable.zip`, 0);
  make(`${"long ".repeat(48)}.txt`, now - 11);
  mkdirSync(`${folder}/A folder.zip`, { recursive: true });
  symlinkSync("/nowhere/at all", `${folder}/gone.txt`);

  const ui = await start("--window-size=1200,820");
  const shelf = `document.querySelector("aside[aria-label=Library]")`, button = `document.querySelector("button[aria-label=Library]")`;
  const at = await ui.eval(`(() => { const r = ${button}.getBoundingClientRect(); return [screenX + (outerWidth - innerWidth) / 2 + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round); })()`);
  await real(`move ${at[0]} ${at[1]}`);
  await real(`move ${at[0] + 1} ${at[1]}`);
  await until("resting on the button lists the newest files", () => ui.eval(`document.querySelectorAll("ul[aria-label=Downloads].shown li").length === 4`));
  console.log(await ui.eval(`[...document.querySelectorAll("ul[aria-label=Downloads] li")].map((e) => e.innerText).join(" | ")`));
  await sleep(1500);
  picture("tray");
  await real(`click ${at[0]} ${at[1]}`);
  await until("a click opens the Library", () => ui.eval(`!!${shelf}`));
  await sleep(1000);
  picture("library");
  for (const title of await ui.eval(`[...${shelf}.querySelectorAll("[role=tab]")].map((e) => e.getAttribute("aria-label"))`)) {
    await ui.eval(`${shelf}.querySelector("[role=tab][aria-label=${JSON.stringify(title)}]").click()`.replace(/aria-label="([^"]*)"/, `aria-label='$1'`));
    await until(`${title} opens`, () => ui.eval(`${shelf}.querySelector("[aria-selected=true]")?.getAttribute("aria-label") === ${JSON.stringify(title)}`));
    await sleep(1200);
    picture(title);
  }
  await quit();
});
