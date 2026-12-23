// Settings: Cra's icon picked, its files where the desktop looks; About's version copied; Help > Troubleshooting's diagnostics.
import { existsSync, readFileSync, statSync } from "node:fs";
import { out, picture, quit, sleep, start, test, until } from "./browser.mjs";

const share = `${out}/share`, launcher = (side) => `${share}/icons/hicolor/${side}x${side}/apps/yor.png`;
Object.assign(process.env, { XDG_DATA_HOME: share, CRA_TEST_EXPORT_DATA: "1" });

test("troubleshooting_test", async () => {
  const ui = await start();
  await until("the launch's shimmer has gone by", () => ui.eval(`!document.querySelector(".shimmer")`));
  const tell = (command) => ui.eval(`window.chrome.send("cra", [${JSON.stringify(JSON.stringify(command))}])`);
  await tell({ do: "openSettings", title: "appIcon" });
  await until("Settings > App icon has its tiles", () => ui.eval(`document.querySelectorAll("[role=radio][aria-label$='app icon'] img").length === 6 && [...document.querySelectorAll("[role=radio] img")].every((i) => i.naturalWidth > 0)`));
  await sleep(400);
  picture("icons");
  await ui.click("[role=radio][aria-label='Neon app icon']");
  // Windows has it on the shortcuts instead, which nothing has made here.
  const wine = process.argv[2].endsWith("yor-in-wine");
  if (!wine) await until("the launcher has the one picked, at each size", () => [16, 24, 32, 48, 64, 128, 256].every((side) => existsSync(launcher(side))) && readFileSync(launcher(48)).readUInt32BE(16) === 48);
  await until("and its tile says so", () => ui.eval(`document.querySelector("[aria-label='Neon app icon']").getAttribute("aria-checked") === "true"`));
  picture("neon");
  await ui.click("[role=radio][aria-label='Original app icon']");
  // One unpacked for this person alone (install.sh) has its icons there: its own comes back.
  const own = process.argv[2].replace(/[^/]*$/, "linux/icons/48.png"), unpacked = existsSync(process.argv[2].replace(/[^/]*$/, "install.sh"));
  if (!wine) await until("the program's own takes them away", () => unpacked ? readFileSync(launcher(48)).equals(readFileSync(own)) : !existsSync(launcher(48)));

  await tell({ do: "openSettings", title: "about" });
  await until("About has Cra and its folder", () => ui.eval(`document.querySelector("[data-row=about] small")?.textContent.length > 3`));
  await sleep(300);
  await ui.click("[data-row=about] button");
  await until("a click copies the version", () => ui.eval(`document.body.innerText.includes("Yor version copied to clipboard")`));
  picture("about");
  await tell({ do: "openSettings", title: "sync" });
  await until("the first tab has the member card", () => ui.eval(`document.querySelector(".place img")?.naturalWidth === 480`));
  await sleep(300);
  picture("card");
  await ui.click("[aria-label='Copy your card']");
  await until("the card's picture is copied", () => ui.eval(`navigator.clipboard.read().then((all) => all[0].types.includes("image/png"))`));
  await ui.click("[aria-label='Save your card as a picture']");
  await until("and saved, 480 by 720", () => { const png = readFileSync(`${out}/data/card.png`); return png.readUInt32BE(16) === 480 && png.readUInt32BE(20) === 720; });
  await tell({ do: "closeSettings" });
  await tell({ do: "perform", title: "shareCra" });
  await until("Share Cra has its ticket", () => ui.eval(`document.querySelector(".ticket a")?.textContent.includes("yorbrowser.com")`));
  await sleep(300);
  picture("share");
  await ui.click(".ticket .foot button");
  await until("its link is copied", () => ui.eval(`navigator.clipboard.readText().then((s) => s.includes("move-from-arc"))`));
  await tell({ do: "shareCra" });
  await tell({ do: "perform", title: "exportDiagnostics" });
  await until("the diagnostics are a zip", () => statSync(`${out}/data/diagnostics.zip`).size > 500 && readFileSync(`${out}/data/diagnostics.zip`).includes("/cra.log"));
  await quit();
});
