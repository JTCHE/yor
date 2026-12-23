// Settings' search goes to a row, and Click beside the Library closes it: a real press on the page leaves the Library and
// the page never hears of it.
import { go, page, pages, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

pages["/beside"] = "<title>Beside</title><body style='background:#cde'><h1>Beside</h1>";

test("settings_test", async () => {
  const ui = await start("--window-size=1200,820");
  await real("tap Control_L+t");
  await go(ui, "/beside");
  const beside = await page("/beside");
  await beside.eval("window.presses = 0; addEventListener('mousedown', () => presses++, true)");

  await real("tap Control_L+d");
  await real("tap Control_L+comma");
  await until("Settings opens", () => ui.eval(`!!document.querySelector("[aria-label=Settings]")`));
  await real("tap Control_L+f");
  await until("the field takes the tabs' place", () => ui.eval(`document.activeElement.matches(".seek input")`));
  await ui.send("Input.insertText", { text: "beside the library" });
  await until("the row is found", () => ui.eval(`document.querySelector("[role=option]")?.textContent.includes("Click beside the Library closes it")`));
  await sleep(300); // drawn
  picture("search");
  await real("tap Return");
  await until("and lit", () => ui.eval(`document.querySelector(".setting.lit")?.dataset.row === "libraryClickBesideCloses"`));
  await sleep(300);
  picture("lit");
  await ui.eval(`document.querySelector("[data-row=libraryClickBesideCloses] input").click()`);
  // A pinned tab's own shortcut (Settings ▸ Shortcuts ▸ Pinned Tabs & Favorites).
  await ui.eval(`[...document.querySelectorAll("[aria-label=Settings] [role=tab]")].find((e) => /Shortcuts/.test(e.ariaLabel ?? e.textContent)).click()`);
  await until("the pinned tabs' list is beside the commands'", () => ui.eval(`(() => { const b = document.querySelectorAll(".which [role=radio]")[1]; b?.click(); return !!b; })()`));
  await until("with the tab in it", () => ui.eval(`document.querySelector(".line .command")?.textContent.includes("Beside")`));
  await ui.click(".line .chip");
  await real("tap Control_L+Alt_L+e");
  await until("its keys are taken", () => ui.eval(`/Ctrl.*Alt.*E/.test(document.querySelector(".line .chip").textContent)`));
  await sleep(300);
  picture("pin-shortcut");
  await real("tap Escape");
  await until("Settings closes", () => ui.eval(`!document.querySelector("[aria-label=Settings]")`));

  await real("tap Control_L+Shift_L+l");
  await until("the Library is in", () => ui.eval(`document.querySelector("aside[aria-label=Library]")?.style.left === "0px" && !!document.querySelector("[data-beside]")`));
  await sleep(300);
  const [x, y] = await ui.eval(`(() => { const r = document.querySelector("[data-beside]").getBoundingClientRect(); return [Math.round(screenX + r.x + r.width / 2), Math.round(screenY + r.y + r.height / 2)]; })()`);
  await real(`click ${x} ${y}`);
  await until("a press beside it leaves it", () => ui.eval(`!document.querySelector("aside[aria-label=Library]")`));
  if (await beside.eval("presses")) throw new Error("the page took the press");
  await real(`click ${x} ${y}`);
  await until("the next one is the page's", () => beside.eval("presses === 1"));
  await quit();
});
