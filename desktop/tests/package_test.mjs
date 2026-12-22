// The packaged browser as a person gets it: installed in their own folders, found by its launcher, started, removed.
// BROWSER=build/linux/yor scripts/test-desktop-browser.sh "" package_test
import { execFileSync } from "node:child_process";
import { existsSync, lstatSync, mkdirSync, readFileSync, readlinkSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { out, page, pages, quit, real, site, start, test, until } from "./browser.mjs";

pages["/hello"] = "<title>Hello</title><h1>Hello</h1>";

test("package_test", async () => {
  const home = `${out}/home`, from = dirname(process.argv[2]);
  mkdirSync(home, { recursive: true });
  const env = { ...process.env, HOME: home, XDG_DATA_HOME: "", XDG_CONFIG_HOME: "" };
  const run = (script, ...args) => execFileSync("bash", [script, ...args], { env, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
  const program = `${home}/.local/opt/yor/yor-browser`, bin = `${home}/.local/bin/yor-browser`, entry = `${home}/.local/share/applications/yor.desktop`;
  const check = (what, ok) => { if (!ok) throw new Error(what); console.log(`ok: ${what}`); };

  // What isn't Yor's stays.
  mkdirSync(dirname(bin), { recursive: true });
  writeFileSync(bin, "mine");
  let refused = false;
  try { run(`${from}/install.sh`); } catch { refused = true; }
  check("another program's place is not taken", refused && readFileSync(bin, "utf8") === "mine" && !existsSync(program));
  execFileSync("rm", [bin]);

  run(`${from}/install.sh`);
  run(`${from}/install.sh`);
  check("installs, and again over itself", existsSync(program) && readlinkSync(bin) === program);
  const launcher = readFileSync(entry, "utf8");
  check("its launcher starts it", launcher.includes(`Exec="${program}" %U`) && !launcher.includes("@") && existsSync(`${home}/.local/share/icons/hicolor/256x256/apps/yor.png`));

  process.argv[2] = bin;
  await start("--window-size=1000,700");
  await until("the desktop knows its window by the launcher's name", () => {
    const ids = execFileSync("xprop", ["-root", "_NET_CLIENT_LIST"], { encoding: "utf8" }).match(/0x[0-9a-f]+/g) ?? [];
    return ids.map((id) => execFileSync("xprop", ["-id", id, "WM_CLASS"], { encoding: "utf8" })).some((c) => c.includes('"yor", "Yor"') || c.includes('"yor", "yor"')) || (() => { throw new Error(ids.map((id) => execFileSync("xprop", ["-id", id, "WM_CLASS"], { encoding: "utf8" })).join()); })();
  });
  check("the person's Chromium is left alone", !existsSync(`${home}/.config/chromium`) && existsSync(`${out}/data/Chromium`));
  // A link clicked in another program.
  execFileSync(bin, [...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean), `${site}/hello`], { env: { ...env, CRA_DATA_DIR: `${out}/data` }, stdio: "ignore", timeout: 10000 });
  await until("a link from another program opens in the running one", async () => (await page("/hello")).eval("document.title === 'Hello'"));
  await quit();

  run(`${home}/.local/opt/yor/install.sh`, "remove");
  let link = true;
  try { lstatSync(bin); } catch { link = false; }
  check("and goes, its data kept", !link && !existsSync(program) && !existsSync(entry) && existsSync(`${out}/data/Chromium`));
});
