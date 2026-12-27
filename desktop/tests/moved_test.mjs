// One who had Cra: its folders, made up by a first run and given their old names, become Yor's as it starts, with the cookies, the tab and
// the settings (shell_test's `moved` has a Cra that is open). Linux; on folders of the test's own (docs/yor-name.md).
import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { hostname } from "node:os";
import { cookies, out, pages, picture, plain, settled, site, sleep, test, until } from "./browser.mjs";

// Looked at from outside: this is the everyday profile, which takes no debugging port (everyday_test).
const kept = (path) => { pages[path] = `<title>Kept ${path.slice(1)}</title><script>document.cookie = "kept=1; max-age=864000; path=/";</script>`; return site + path; };
const came = (path) => cookies[`127.0.0.1${path}`];
const env = { XDG_CONFIG_HOME: `${out}/config`, XDG_DATA_HOME: `${out}/share`, XDG_CACHE_HOME: `${out}/cache` };
const pairs = [["config/cra", "config/yor"], ["share/Cra", "share/Yor"], ["cache/cra", "cache/yor"]].map((p) => p.map((f) => `${out}/${f}`));
const saved = (name) => { try { return readFileSync(`${pairs[1][1]}/${name}.json`, "utf8"); } catch { return ""; } };

test("moved_test", async () => {
  mkdirSync(pairs[1][1], { recursive: true });
  writeFileSync(`${pairs[1][1]}/settings.json`, JSON.stringify({ ...settled, sidebarSide: "right" }));
  let yor = plain(env, kept("/first"));
  await until("signed out at first", () => came("/first") === "");
  await until("its tab is saved", () => saved("sidebar").includes("Kept first"));
  await sleep(1000);
  await yor.quit();
  for (const [old, now] of pairs) if (existsSync(now)) renameSync(now, old);

  // Of a Cra that crashed: no process has that number.
  if (readdirSync(`${pairs[0][0]}/Chromium`).includes("SingletonLock")) unlinkSync(`${pairs[0][0]}/Chromium/SingletonLock`);
  symlinkSync(`${hostname()}-4194305`, `${pairs[0][0]}/Chromium/SingletonLock`);
  yor = plain(env, kept("/second"));
  await until("the cookies are there", () => came("/second")?.includes("kept=1"));
  await until("and the tab, beside the new one", () => saved("sidebar").includes("Kept first") && saved("sidebar").includes("Kept second"));
  picture("moved");
  await yor.quit();
  if (!/"sidebarSide"\s*:\s*"right"/.test(saved("settings"))) throw new Error("the settings aren't there");
  if (pairs.some(([old]) => existsSync(old)) || !pairs.slice(0, 2).every(([, now]) => existsSync(`${now}/moved-from-cra.txt`))) throw new Error("the folders aren't Yor's");
  console.log("ok: in Yor's folders, which say where they were");
});
