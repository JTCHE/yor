// Strict with the real lists, fetched from their hosts: needs a network (NETWORK=1). Their rules fit Chromium's limit and are in use.
import { existsSync, readFileSync, statSync } from "node:fs";
import { out, picture, quit, sleep, start, test, until } from "./browser.mjs";

test("strict_test", async () => {
  const ui = await start();
  const file = `${out}/data/NetworkFilters/applied`;
  await until("the built-in lists are in", () => existsSync(file));
  const before = readFileSync(file, "utf8");
  await ui.key(",", 188, { ctrl: true });
  const tap = (text) => until(text, () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=dialog] button")].find((e) => e.textContent.trim() === ${JSON.stringify(text)}); b?.click(); return !!b; })()`));
  await tap("Privacy");
  await tap("Strict");
  const said = () => ui.eval(`[...document.querySelectorAll(".setting")].find((e) => e.textContent.startsWith("Block lists")).textContent`);
  await until("every list is in use", async () => { const s = await said(); if (!/from [7-9] lists/.test(s)) throw new Error(s); return true; }, 45000);
  console.log(await said());
  await until("in the engine", () => readFileSync(file, "utf8") !== before, 30000);
  await sleep(1500);
  if (existsSync(`${out}/data/NetworkFilters/failed`)) throw new Error("the engine refused rules");
  const { rules } = JSON.parse(readFileSync(`${out}/data/NetworkFilters/rules.json`, "utf8"));
  console.log(`${rules.length} network rules, ${Math.round(statSync(`${out}/data/Blocklists/page-scriptlets.json`, { throwIfNoEntry: false })?.size / 1024 || 0)} KB of scriptlets`);
  await tap("Advanced…");
  await sleep(500);
  picture("strict");
  await quit();
});
