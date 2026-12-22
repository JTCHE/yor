// One who had Cra: its folders, made up by a first run and given their old names, become Yor's as it starts, with the cookies, the tab and
// the settings (shell_test's `moved` has a Cra that is open). Linux; on folders of the test's own (docs/yor-name.md).
import { existsSync, mkdirSync, renameSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { hostname } from "node:os";
import { another, go, out, pages, picture, settled, test, titles, until } from "./browser.mjs";

pages["/kept"] = `<title>None</title><script>document.title = document.cookie.includes("kept=1") ? "Signed in" : "Signed out"; document.cookie = "kept=1; max-age=864000";</script>`;
const env = { CRA_DATA_DIR: "", XDG_CONFIG_HOME: `${out}/config`, XDG_DATA_HOME: `${out}/share`, XDG_CACHE_HOME: `${out}/cache` };
const pairs = [["config/cra", "config/yor"], ["share/Cra", "share/Yor"], ["cache/cra", "cache/yor"]].map((p) => p.map((f) => `${out}/${f}`));

test("moved_test", async () => {
  mkdirSync(pairs[1][1], { recursive: true });
  writeFileSync(`${pairs[1][1]}/settings.json`, JSON.stringify({ ...settled, sidebarOnRight: true }));
  let yor = await another("first", env);
  await go(yor.ui, "/kept");
  await until("signed out at first", async () => (await titles(yor.ui)).includes("Signed out"));
  await yor.quit();
  for (const [old, now] of pairs) if (existsSync(now)) renameSync(now, old);

  // Of a Cra that crashed: no process has that number.
  rmSync(`${pairs[0][0]}/Chromium/SingletonLock`, { force: true });
  symlinkSync(`${hostname()}-4194305`, `${pairs[0][0]}/Chromium/SingletonLock`);
  yor = await another("second", env);
  await until("the tab is there", async () => (await titles(yor.ui)).some((t) => /Signed/.test(t)));
  await go(yor.ui, "/kept").catch(async () => { await yor.ui.eval(`window.chrome.send("cra", ['{"do":"openBar"}'])`); await go(yor.ui, "/kept"); });
  await until("and the cookies", async () => (await titles(yor.ui)).includes("Signed in"));
  picture("moved");
  await yor.quit();
  if (pairs.some(([old]) => existsSync(old)) || !pairs.slice(0, 2).every(([, now]) => existsSync(`${now}/moved-from-cra.txt`))) throw new Error("the folders aren't Yor's");
  console.log("ok: in Yor's folders, which say where they were");
});
