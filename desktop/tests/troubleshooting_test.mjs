// Settings: Cra's icon picked, its files where the desktop looks; About's version copied; Help > Troubleshooting's diagnostics.
import { existsSync, readFileSync, statSync } from "node:fs";
import { out, picture, quit, sleep, start, test, until } from "./browser.mjs";

const share = `${out}/share`, launcher = (side) => `${share}/icons/hicolor/${side}x${side}/apps/cra.png`;
Object.assign(process.env, { XDG_DATA_HOME: share, CRA_TEST_EXPORT_DATA: "1" });

test("troubleshooting_test", async () => {
  const ui = await start();
  const tell = (command) => ui.eval(`window.chrome.send("cra", [${JSON.stringify(JSON.stringify(command))}])`);
  await tell({ do: "openSettings", title: "appIcon" });
  await until("Settings > App icon has its tiles", () => ui.eval(`document.querySelectorAll("[role=radio][aria-label$='app icon'] img").length === 14 && [...document.querySelectorAll("[role=radio] img")].every((i) => i.naturalWidth > 0)`));
  await sleep(400);
  picture("icons");
  await ui.click("[role=radio][aria-label='Neon app icon']");
  await until("the launcher has the one picked, at each size", () => [16, 24, 32, 48, 64, 128, 256].every((side) => existsSync(launcher(side))) && readFileSync(launcher(48)).readUInt32BE(16) === 48);
  await until("and its tile says so", () => ui.eval(`document.querySelector("[aria-label='Neon app icon']").getAttribute("aria-checked") === "true"`));
  picture("neon");
  await ui.click("[role=radio][aria-label='No Background app icon']");
  await until("Cra's own takes them away", () => !existsSync(launcher(48)));

  await tell({ do: "openSettings", title: "about" });
  await until("About has Cra and its folder", () => ui.eval(`document.querySelector("[data-row=about] small")?.textContent.length > 3`));
  await sleep(300);
  await ui.click("[data-row=about] button");
  await until("a click copies the version", () => ui.eval(`document.body.innerText.includes("Cra version copied to clipboard")`));
  picture("about");
  await tell({ do: "closeSettings" });
  await tell({ do: "perform", title: "exportDiagnostics" });
  await until("the diagnostics are a zip", () => statSync(`${out}/data/diagnostics.zip`).size > 500 && readFileSync(`${out}/data/diagnostics.zip`).includes("/cra.log"));
  await quit();
});
