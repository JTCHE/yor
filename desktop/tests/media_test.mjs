// Library ▸ Media: nothing read before Show Media, then the pictures and videos of the folders ticked, previewed over the
// window, hidden and copied. A new home holds them.
import { mkdirSync, copyFileSync, symlinkSync, writeFileSync } from "node:fs";
import { out, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

const home = `${out}/home`;
process.env.HOME = home;
process.env.XDG_CONFIG_HOME = `${home}/.config`;
process.env.CRA_TEST_DOWNLOADS_DIR = `${home}/Downloads`;
for (const each of ["Documents", "Desktop", "Downloads", "Images/Screenshots", ".config"]) mkdirSync(`${home}/${each}`, { recursive: true });
// The system's own names for them, in its language.
writeFileSync(`${home}/.config/user-dirs.dirs`, `XDG_PICTURES_DIR="$HOME/Images"\n`);
// 2 by 1, red.
writeFileSync(`${home}/Images/Screenshots/red.png`, Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAIAAAB7QOjdAAAADUlEQVR4nGP4z8AARAAI/gH/xp559wAAAABJRU5ErkJggg==", "base64"));
copyFileSync(new URL("tone.mp4", import.meta.url).pathname, `${home}/Downloads/tone.mp4`);
writeFileSync(`${home}/Downloads/notes.txt`, "not media");
// Outside, and a way out.
copyFileSync(`${home}/Images/Screenshots/red.png`, `${home}/red.png`);
symlinkSync(`${home}/red.png`, `${home}/Downloads/linked.png`);

test("media_test", async () => {
  const ui = await start("--window-size=1200,820");
  const shelf = `document.querySelector("aside[aria-label=Library]")`, preview = `document.querySelector("[role=dialog] .panel")`;
  const names = () => ui.eval(`[...${shelf}.querySelectorAll(".tile[title]:not([role])")].map((e) => e.title).sort().join()`);
  await real("tap Control_L+Shift_L+l");
  await until("the Library opens", () => ui.eval(`!!${shelf}`));
  await ui.eval(`${shelf}.querySelector("[role=tab][aria-label=Media]").click()`);
  await until("Media asks first", () => ui.eval(`${shelf}.textContent.includes("Your Media in the Library")`));
  await sleep(500);
  picture("asks");
  await ui.eval(`${shelf}.querySelector(".card button").click()`);
  await until("the folders' pictures and videos come", async () => (await names()) === "red.png,tone.mp4");
  await until("a picture drawn from its file", () => ui.eval(`(${shelf}.querySelector("[title='red.png'] .picture img")?.src.includes("/media/thumb.png") && ${shelf}.querySelector("[title='red.png'] .picture img").naturalWidth > 0)`));
  await until("a video by its first frame", () => ui.eval(`${shelf}.querySelector("[title='tone.mp4'] .picture video")?.videoWidth > 0`));
  // Only the folders ticked, and media.
  const loads = (path) => ui.eval(`new Promise((done) => { const i = new Image(); i.onload = () => done(true); i.onerror = () => done(false); i.src = "cra-media:file?path=" + encodeURIComponent(${JSON.stringify(path)}); })`);
  if (!(await loads(`${home}/Images/Screenshots/red.png`))) throw new Error("a picture there is given");
  for (const path of [`${home}/red.png`, `${home}/Images/Screenshots/../../red.png`, `${home}/Downloads/linked.png`, `${home}/Downloads/notes.txt`])
    if (await loads(path)) throw new Error(`${path} is given`);
  await sleep(300);
  picture("grid");
  await ui.click("[title='red.png']");
  await until("a click opens one", () => ui.eval(`${preview}?.querySelector(".picture")?.naturalWidth === 2`));
  await sleep(400);
  picture("preview");
  await real("tap Escape");
  await until("Escape closes it", () => ui.eval(`!${preview} && !!${shelf}`));
  await ui.click("[title='tone.mp4']");
  await until("a video plays at once", () => ui.eval(`${preview}?.querySelector("video[controls]")?.currentTime > 0`));
  await ui.eval(`document.querySelector("[role=dialog] [aria-label=More]").click()`);
  await until("it has its menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].map((e) => e.textContent).join() === "Copy Video,Show in Folder,Hide from Yor"`));
  await sleep(400);
  picture("menu");
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].at(-1).click()`);
  await until("hidden, the next one shows", () => ui.eval(`${preview}?.querySelector("strong").textContent === "red.png"`));
  await real("tap space");
  await until("Space closes a picture", () => ui.eval(`!${preview}`));
  await until("the hidden one is gone", async () => (await names()) === "red.png");
  await quit();
});
