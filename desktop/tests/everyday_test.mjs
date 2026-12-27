// The profile a person is signed in with opens to no other program, whatever switches the browser is started with (#2658 on the Mac): not
// by its command line, by CHROME_EXTRA_FLAGS, nor by its folder written another way. A folder of its own does, and keeps the
// shell's files too. Linux; the everyday folders here are the test's own.
import { existsSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { asked, out, pages, plain, settled, site, sleep, test, until } from "./browser.mjs";

const PORT = 9344, usual = { XDG_CONFIG_HOME: `${out}/config`, XDG_DATA_HOME: `${out}/share`, XDG_CACHE_HOME: `${out}/cache` };
const everyday = `${out}/config/yor/Chromium`, port = `--remote-debugging-port=${PORT}`;
const opens = () => fetch(`http://127.0.0.1:${PORT}/json/version`).then((r) => r.ok, () => false);

test("everyday_test", async () => {
  mkdirSync(`${out}/share/Yor`, { recursive: true });
  writeFileSync(`${out}/share/Yor/settings.json`, JSON.stringify(settled));
  /** It opens a page, so it runs; and nobody can come in. */
  const shut = async (what, path, env, ...args) => {
    pages[path] = `<title>${what}</title>`;
    const yor = plain({ ...usual, ...env }, ...args, site + path);
    await until(`${what}: it runs`, () => asked.some((each) => each.endsWith(path)));
    await sleep(1500);
    if (await opens()) throw new Error(`${what}: the port is open`);
    if (existsSync(`${everyday}/DevToolsActivePort`)) throw new Error(`${what}: a port is written down`);
    await until(`${what}: it says so`, () => /left out on the everyday profile.*--remote-debugging-/.test(yor.said));
    await yor.quit();
  };
  await shut("a port", "/port", {}, port);
  await shut("any port", "/any", {}, "--remote-debugging-port=0");
  await shut("a pipe", "/pipe", {}, "--remote-debugging-pipe");
  await shut("a port in the environment", "/environment", { CHROME_EXTRA_FLAGS: port });
  await shut("a port with the folder's own name", "/named", {}, port, `--user-data-dir=${everyday}`);
  symlinkSync(everyday, `${out}/elsewhere`);
  await shut("a port through a link", "/link", {}, port, `--user-data-dir=${out}/elsewhere`);
  await shut("a port with the data folder's variable", "/variable", { CRA_DATA_DIR: `${out}/config/yor` }, port);

  pages["/tool"] = `<title>A tool's</title>`;
  const tool = plain(usual, port, `--user-data-dir=${out}/tool`, `${site}/tool`);
  await until("a folder of its own takes the port", opens);
  await until("with the shell's files in it", () => existsSync(`${out}/tool/.yor/sidebar.json`));
  await tool.quit();
});
