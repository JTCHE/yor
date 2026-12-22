// Cra ends without having quit, twice: it opens again, stays open, brings the window back itself and shows nothing of Chromium's about it.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { ended, go, page, pages, picture, real, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = `<title>Page One</title><h1>One</h1>`;
// The test has a container of its own: every Chromium in it is this one.
const running = () => readdirSync("/proc").filter((pid) => { try { return /^\d+$/.test(pid) && /(^|[\\/])(?:chrome|yor|yor-browser|cra-browser)(\.exe)?$/.test(readFileSync(`/proc/${pid}/cmdline`, "utf8").split("\0")[0]); } catch { return false; } });
const kill = async () => {
  if (!existsSync("/run/.containerenv") && !existsSync("/.dockerenv")) throw new Error("only in a container");
  if (!running().length) throw new Error("no Cra to end");
  for (const pid of running()) try { process.kill(Number(pid), "SIGKILL"); } catch {}
  await until("Cra is ended", () => !running().length);
  await sleep(1000);
};
test("reopen_test", async () => {
  let ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  await page("/one");
  await sleep(13000);   // Chromium writes that it runs within ten seconds
  for (const time of ["first", "second"]) {
    await kill();
    ui = await start();
    await until(`the page is back the ${time} time`, () => ui.eval(`document.body.innerText.includes("Page One")`));
    await sleep(12000);
    if (!(await ui.eval(`document.body.innerText.includes("Page One")`))) throw new Error(`Cra is gone the ${time} time`);
    picture(`after-${time}`);
  }
  await real("down Control_L"); await real("tap q"); await sleep(400); await real("tap q"); await real("up Control_L");
  await ended();
});
