// Page translation in the whole browser, with the real translator and Mozilla's French model, served by this test as if from Mozilla:
// the offer, the download the person agrees to, the page in English and back, what it adds later, a frame of another site, selected text,
// and that a site's policy changes nothing and no word goes out. First: python3 -I scripts/translation-models.py fetch vendor/translation-models fr-en
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { asked, go, list, out, page, pages, picture, real, site, sleep, start, test, until } from "./browser.mjs";

const folder = new URL("../../vendor/translation-models/fr-en/", import.meta.url).pathname;
if (!existsSync(`${folder}model.json`)) throw new Error("no French model: python3 -I scripts/translation-models.py fetch vendor/translation-models fr-en");
const model = JSON.parse(readFileSync(`${folder}model.json`, "utf8"));
for (const file of Object.values(model.files)) {
  file.at = file.name;
  pages[`/models/${file.name}`] = { type: "application/zstd", body: readFileSync(folder + file.name) };
}
writeFileSync(`${out}/models.json`, JSON.stringify({ host: `${site}/models/`, models: [model] }));
Object.assign(process.env, { CRA_TRANSLATION_MODELS: process.argv[2].endsWith("yor-in-wine") ? `Z:${out.replaceAll("/", "\\")}\\models.json` : `${out}/models.json`, CRA_TRANSLATION_IDLE: "4", LC_ALL: "en_US.UTF-8" });
Object.assign(pages, {
  // The policy stops every script but this one, and any markup made of a text.
  "/journal": `<html lang=fr><meta charset=utf-8><meta http-equiv="content-security-policy" content="script-src 'nonce-a'; require-trusted-types-for 'script'"><title>Le journal</title>
    <h1 id=h>Le chat dort sur le canapé.</h1><p id=p>Les habitants de la ville ont <b id=b>beaucoup</b> aimé <a id=a href="/other">la nouvelle bibliothèque</a>, ouverte depuis lundi dernier.</p>
    <p>Elle propose des livres, des journaux et des films pour tous les âges, et elle reste ouverte le dimanche matin.</p>
    <iframe id=f src="${site.replace("127.0.0.1", "localhost")}/frame" width=600 height=80></iframe><div style="height:5000px"></div><p id=far>La forêt est très grande.</p>`,
  "/frame": `<html lang=fr><meta charset=utf-8><p id=in>Le chien mange dans le jardin.</p>`,
  "/english": `<html lang=en><meta charset=utf-8><title>News</title><p>The people of the town liked the new library, which has been open since last Monday, and they come to read every day.</p>`,
});

test("translate_test", async () => {
  const ui = await start("--enable-logging=stderr", "--vmodule=page_menu=1");
  const line = () => ui.eval(`document.querySelector("[data-address] .line")?.textContent`);
  const press = (text) => ui.eval(`[...document.querySelectorAll("[role=dialog] button")].find((b) => b.textContent === ${JSON.stringify(text)}).click()`);
  await real("tap Control_L+t");
  await go(ui, "/english");
  await page("/english");
  await sleep(1500);
  if (await line()) throw new Error("a page in the person's language is offered");

  await real("tap Control_L+t");
  await go(ui, "/journal");
  const journal = await page("/journal");
  const text = (id) => journal.eval(`document.getElementById(${JSON.stringify(id)}).textContent`);
  await journal.eval(`window.kept = document.getElementById("a"); 0`);
  await until("Chromium reads French, on this computer: the address says so", async () => (await line()) === "Translation Available");
  picture("offered");
  await ui.click("[data-address] .line");
  await until("the popover asks", () => ui.eval(`document.querySelector("[role=dialog] p")?.textContent === "Translate this page to English?"`));
  await sleep(200);
  picture("popover");
  await press("Translate");
  await until("the download is asked about first, with its size", () => ui.eval(`/^Download French, English/.test(document.querySelector("[role=dialog] p")?.textContent) && /^\\d+ MB from Mozilla/.test(document.querySelector("[role=dialog] small").textContent)`));
  picture("download");
  if (asked.some((path) => path.includes("/models/"))) throw new Error("a model came before the person agreed");
  await press("Download");
  await until("the page is in English", async () => /\bcat\b/i.test(await text("h")), 40000);
  await until("the address says it", async () => (await line()) === "Translated");
  await until("a whole sentence, its link in it", async () => /library/.test(await text("a")) && /town|city/.test(await text("p")));
  if (!(await journal.eval(`window.kept === document.getElementById("a") && document.getElementById("a").isConnected && document.documentElement.lang === "en"`))) throw new Error("the page's own link was replaced");
  await until("a frame of another site too", async () => { const frame = (await list()).find((t) => t.url.endsWith("/frame")); return !frame || (await (await import("./browser.mjs")).Target.open(frame.webSocketDebuggerUrl)).eval(`/dog/i.test(document.body.textContent)`); });
  picture("translated");
  if (!/forêt/.test(await text("far"))) throw new Error("what is far below was translated already");
  await journal.eval(`scrollTo(0, 1e6)`);
  await until("the foot of the page, once it is near", async () => /forest/i.test(await text("far")));
  await journal.eval(`{ const p = document.createElement("p"); p.id = "late"; p.textContent = "Le train arrive demain."; document.getElementById("far").before(p); } 0`);
  await until("what the page adds", async () => /train/.test(await text("late")) && /tomorrow/i.test(await text("late")));
  const translators = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor-translator")).length;
  await until("the translator's page goes once there is nothing to do", async () => (await translators()) === 0, 20000);

  await ui.click("[data-address] .line");
  await until("the popover has the original", () => ui.eval(`[...document.querySelectorAll("[role=dialog] button")].some((b) => b.textContent === "Use Original")`));
  await press("Use Original");
  await until("which is the page's own again", async () => (await text("h")) === "Le chat dort sur le canapé." && (await text("far")) === "La forêt est très grande." && (await journal.eval(`document.documentElement.lang`)) === "fr");

  // Selected text, from the page's menu: its row is reached by its letter.
  await journal.eval(`scrollTo(0, 0); getSelection().selectAllChildren(document.getElementById("h")); 0`);
  const at = await ui.eval(`(({ x, y }) => [screenX + x + 60, screenY + y + 45].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`);
  await real(`menu ${at}`);
  await sleep(600);
  picture("menu");
  if (!readFileSync(`${out}/log.txt`, "utf8").includes("page menu: Translate “Le chat dort")) throw new Error("the menu has no row for the selection");
  await real("tap t");
  await until("the selection's translation, beside it", () => ui.eval(`/\\bcat\\b/i.test(document.querySelector("[aria-label=Translation] p")?.textContent ?? "")`), 20000);
  await sleep(200);
  picture("selection");
  await real("tap Escape");
  await until("Escape closes it", () => ui.eval(`!document.querySelector("[aria-label=Translation]")`));

  // Always French: the next page is translated as it opens.
  await ui.click("[data-address] .line");
  await until("the popover again", () => ui.eval(`!!document.querySelector("[role=dialog] [aria-haspopup]")`));
  await ui.click("[role=dialog] [aria-haspopup]");
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].find((e) => /Always Translate French/.test(e.textContent)).click()`);
  await until("Always Translate French translates it", async () => /\bcat\b/i.test(await text("h")));
  await journal.eval(`location.reload()`);
  await sleep(500);
  await until("and once more as it loads again", async () => /\bcat\b/i.test(await (await page("/journal")).eval(`document.getElementById("h").textContent`)), 20000);
  const strange = asked.filter((path) => /cat|chat|canap/i.test(path));
  if (strange.length) throw new Error(`the page's words went out: ${strange}`);
});
