// Cra ends without having quit while a second profile's page is open: it comes back with its own window alone, and no window of Chromium's
// for the other profile. The window's name says Cra. With xdotool alone: scripts/test-desktop-browser-windows.sh.
import { execFileSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { existsProfile, go, page, pages, picture, sleep, start, test, until } from "./browser.mjs";

pages["/mine"] = `<title>Mine</title><h1>Mine</h1>`;
pages["/office"] = `<title>Office page</title><h1>Office</h1>`;
const running = () => readdirSync("/proc").filter((pid) => { try { return /^\d+$/.test(pid) && /(^|[\\/])(?:chrome|yor(?:-browser)?)(\.exe)?$/.test(readFileSync(`/proc/${pid}/cmdline`, "utf8").split("\0")[0]); } catch { return false; } });
// What a person sees: windows of some size on the screen.
const windows = () => {
  let ids = [];
  try { ids = execFileSync("xdotool", ["search", "--onlyvisible", "--name", "."], { encoding: "utf8" }).trim().split("\n").filter(Boolean); } catch {}
  return ids.map((id) => { try {
    const at = Object.fromEntries(execFileSync("xdotool", ["getwindowgeometry", "--shell", id], { encoding: "utf8" }).trim().split("\n").map((l) => l.split("=")));
    return { name: execFileSync("xdotool", ["getwindowname", id], { encoding: "utf8" }).trim(), width: Number(at.WIDTH), height: Number(at.HEIGHT) };
  } catch { return { width: 0, height: 0 }; } }).filter((w) => w.width > 300 && w.height > 300 && !/openbox/i.test(w.name));
};
const send = (ui, command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);

test("crash_profiles_test", async () => {
  if (!existsSync("/run/.containerenv") && !existsSync("/.dockerenv")) throw new Error("only in a container");
  let ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/mine");
  await page("/mine");
  const before = windows();
  if (before.length !== 1 || !/ - Yor$/.test(before[0].name)) throw new Error(`not one window of Cra's: ${JSON.stringify(before)}`);
  await send(ui, { do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  await send(ui, { do: "perform", title: "newProfile" });
  await until("its profile's name", () => ui.eval(`!!document.querySelector("#profile-name")`));
  await ui.send("Input.insertText", { text: "Office" });
  await ui.key("Enter", 13);
  await until("which spaces use it", () => ui.eval(`document.querySelector("[role=checkbox][aria-label=Work]")?.getAttribute("aria-checked") === "true"`));
  await sleep(400);
  await ui.key("Enter", 13);
  await until("it is made", () => ui.eval(`!document.querySelector("[role=dialog]")`));
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/office");
  await page("/office");
  await until("its folder is on disk", existsProfile);
  await sleep(13000);   // Chromium writes that it runs within ten seconds
  for (const pid of running()) try { process.kill(Number(pid), "SIGKILL"); } catch {}
  await until("Cra is ended", () => !running().length);
  await sleep(1000);
  ui = await start("--hide-crash-restore-bubble");   // the bubble has a test of its own
  await page("/office");
  await sleep(6000);
  picture("back");
  const now = windows();
  console.log(`windows before: ${JSON.stringify(before)}, after: ${JSON.stringify(now)}`);
  if (now.length !== before.length) throw new Error(`${now.length} windows, not ${before.length}`);
});
