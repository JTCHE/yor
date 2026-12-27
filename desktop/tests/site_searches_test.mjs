// Arc's site searches in the real browser: they go into the profile's own keywords once, the engine's search page lists them, and one
// removed there stops taking Tab, after a restart too.
import { existsSync, readFileSync } from "node:fs";
import { out, picture, quit, sleep, start, target, test, until } from "./browser.mjs";

// promise: #2563
test("site_searches_test", async () => {
  let ui = await start("about:blank");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const scoped = async (typed) => {
    await send({ do: "perform", title: "newTab" });
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input, .bar textarea")`));
    await send({ do: "barQuery", title: typed, on: true });
    await sleep(200);
    await send({ do: "barTab" });
    await sleep(300);
    const scope = await ui.eval(`document.querySelector(".bar .scope")?.textContent ?? ""`);
    await send({ do: "barClose" });
    await sleep(200);
    return scope;
  };
  if ((await scoped("yout")) !== "YouTube") throw new Error("Tab doesn't search YouTube");
  const marker = `${out}/data/Chromium/Default/Cra Site Search Seed`;
  await until("the profile has them", () => existsSync(marker), 40000);
  const kept = readFileSync(`${out}/data/Chromium/Default/Web Data`);
  for (const name of ["youtube.com", "github.com"]) if (!kept.includes(name)) throw new Error(`${name} isn't in Chrome's file`);

  await send({ do: "openTab", url: "chrome://settings/searchEngines" });
  let engines = await until("the engine's page of them opens", () => target((url) => url.startsWith("chrome://settings/searchEngines")));
  const listed = () => engines.eval(`import("chrome://resources/js/cr.js").then((cr) => cr.sendWithPromise("getSearchEnginesList")).then((all) => JSON.stringify(all.actives.map((e) => [e.keyword, e.id])))`).then(JSON.parse);
  await until("which lists them", async () => (await listed()).some(([keyword]) => keyword === "youtube.com"));
  await sleep(500);
  picture("engines");
  const [, id] = (await listed()).find(([keyword]) => keyword === "youtube.com");
  await engines.eval(`chrome.send("removeSearchEngine", [${JSON.stringify(id)}])`);
  await until("YouTube is removed", async () => !(await listed()).some(([keyword]) => keyword === "youtube.com"));
  await sleep(300);
  if (await scoped("yout")) throw new Error("it still takes Tab");
  if ((await scoped("gith")) !== "GitHub") throw new Error("GitHub went with it");
  console.log("ok: it no longer takes Tab, and the others do");
  await sleep(6000);   // Chrome writes its list five seconds after a change.
  await quit();

  ui = await start("about:blank");
  await sleep(1500);
  if (await scoped("yout")) throw new Error("it came back");
  if ((await scoped("gith")) !== "GitHub") throw new Error("GitHub is gone");
  console.log("ok: nor after a restart");
  await quit();
});
