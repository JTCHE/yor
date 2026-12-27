// What an extension deletes of Chromium's history leaves Yor's own too: the archive no longer has the page (history.cc,
// Shell+HistoryDeletions.swift). One page first, then everything.
import { mkdirSync, writeFileSync } from "node:fs";
import { go, inPlace, out, page, pages, picture, quit, real, site, start, target, test, until } from "./browser.mjs";

const names = ["walrus", "narwhal", "beluga"];
for (const name of names) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1>`;
const folder = `${out}/forgets`;
mkdirSync(folder);
writeFileSync(`${folder}/manifest.json`, JSON.stringify({ manifest_version: 3, name: "Forgets", version: "1", permissions: ["history"], background: { service_worker: "worker.js" } }));
writeFileSync(`${folder}/worker.js`, "chrome.runtime.onInstalled.addListener(() => {});");

test("history_deleted_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const worker = await until("its worker runs", () => target((url) => url.startsWith("chrome-extension://") && url.endsWith("/worker.js")));
  for (const name of names) {
    await real("tap Control_L+t");
    await go(ui, `/${name}`);
    await inPlace(ui, await page(`/${name}`));
  }
  const known = () => worker.eval(`chrome.history.search({ text: "" }).then((all) => all.map((p) => p.url).join(" "))`);
  await until("Chromium remembers them", async () => { const all = await known(); return names.every((name) => all.includes(`/${name}`)); });
  for (const name of names) {
    await send({ do: "closeTab", id: await ui.eval(`[...document.querySelectorAll("nav [data-row]")].find((r) => r.textContent.includes("${name}")).dataset.row`) });
  }
  await send({ do: "library", title: "show", url: "archive" });
  const archived = async (want, what) => until(what, async () => {
    const got = await ui.eval(`${JSON.stringify(names)}.filter((name) => document.body.textContent.includes(name)).join(" ")`);
    if (got !== want) throw new Error(`"${got}"`);
    return true;
  });
  await archived("walrus narwhal beluga", "the archive has all three");
  await worker.eval(`chrome.history.deleteUrl({ url: "${site}/narwhal" })`);
  await archived("walrus beluga", "the page the extension deletes leaves it");
  picture("one");
  await worker.eval("chrome.history.deleteAll()");
  await archived("", "and all of it with all of them");
  await quit();
});
