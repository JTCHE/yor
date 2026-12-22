// Boosts: a new one from the Site Control Center colours, writes on and zaps the page as it is edited, is still there after a
// reload and a restart, and goes when it is turned off in the Library.
import { existsSync, readFileSync } from "node:fs";
import { out, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/shop"] = "<title>Shop</title><body><h1 id=head>Shop</h1><div id=ad style='width:300px;height:120px;background:#fc0'>Buy</div><p>Text</p>";

test("boosts_test", async () => {
  let ui = await start("--window-size=1200,820");
  const panel = `document.querySelector(".place [role=dialog]")`, shelf = `document.querySelector("[role=toolbar][aria-label=Zap]")`;
  const press = (text) => ui.eval(`[...${panel}.querySelectorAll("button")].find((b) => b.textContent.trim() === ${JSON.stringify(text)}).click()`);
  const open = async () => {
    await real("tap Control_L+t");
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: site + "/shop" });
    await sleep(200);
    await real("tap Return");
    return page("/shop");
  };
  let shop = await open();
  const zoom = () => shop.eval("getComputedStyle(document.documentElement).zoom");
  await ui.eval(`document.querySelector("[aria-label='Site Control Center']").click()`);
  await until("the panel has New Boost", () => ui.eval(`!!document.querySelector("[aria-label='New Boost']")`));
  await ui.eval(`document.querySelector("[aria-label='New Boost']").click()`);
  await until("the editor opens", () => ui.eval(`${panel}?.getAttribute("aria-label") === "My Boost"`));
  await sleep(500);
  picture("editor");

  await press("Size");
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].at(-1).click()`);
  await until("the page is larger at once", async () => Number(await zoom()) > 1);
  await until("the address has its button", () => ui.eval(`!!document.querySelector("nav .sparks, .address .sparks, .sparks")`));
  await ui.eval(`${panel}.querySelector("[aria-label='Invert lightness']").click()`);
  await until("and inverted", () => shop.eval(`getComputedStyle(document.documentElement).filter.includes("invert")`));
  picture("inverted");
  await ui.eval(`${panel}.querySelector("[aria-label=Undo]").click()`);
  await until("Undo", () => shop.eval(`!getComputedStyle(document.documentElement).filter.includes("invert")`));

  await press("Code");
  await until("the code is there", () => ui.eval(`!!${panel}.querySelector("textarea")`));
  await ui.eval(`${panel}.querySelector("textarea").focus()`);
  await ui.send("Input.insertText", { text: "#head { color: rgb(0, 128, 128) }" });
  await until("CSS shows as it is typed", () => shop.eval(`getComputedStyle(document.getElementById("head")).color === "rgb(0, 128, 128)"`));
  picture("code");
  await press("Back");

  await ui.eval(`${panel}.querySelector("[aria-label^=Zap]").click()`);
  await until("Zap's bar comes", () => ui.eval(`!!${shelf}`));
  await sleep(600);
  await shop.click("#ad");
  await until("a click hides it", () => shop.eval(`getComputedStyle(document.getElementById("ad")).display === "none"`));
  await until("a cell brings it back", () => ui.eval(`${shelf}.querySelectorAll(".cells button").length === 1`));
  picture("zapped");
  await ui.eval(`${shelf}.querySelector(".cells button").click()`);
  await until("it is back", () => shop.eval(`getComputedStyle(document.getElementById("ad")).display === "block"`));
  await shop.click("#ad");
  await until("hidden again", () => shop.eval(`getComputedStyle(document.getElementById("ad")).display === "none"`));
  await ui.eval(`${shelf}.querySelector(".end").click()`);
  await until("Done", () => ui.eval(`!${shelf}`));
  await ui.eval(`${panel}.querySelector("[aria-label=Done]").click()`);
  await until("the editor closes", () => ui.eval(`!${panel}`));

  await shop.eval("location.reload()");
  await sleep(500);
  shop = await page("/shop");
  await until("a reload keeps it", async () => Number(await zoom()) > 1 && shop.eval(`getComputedStyle(document.getElementById("ad")).display === "none"`));
  await until("saved in the Mac's file", () => existsSync(`${out}/data/boosts.json`) && readFileSync(`${out}/data/boosts.json`, "utf8").includes("#ad"));
  await quit();

  ui = await start("--window-size=1200,820");
  shop = await open();
  await until("a restart too", async () => Number(await zoom()) > 1);
  await real("tap Control_L+Shift_L+l");
  await until("the Library opens", () => ui.eval(`!!document.querySelector("aside[aria-label=Library]")`));
  await ui.eval(`document.querySelector("[role=tab][aria-label=Boosts]").click()`);
  await until("lists it", () => ui.eval(`document.querySelector("aside .row .title")?.textContent === "My Boost"`));
  picture("library");
  await ui.eval(`document.querySelector("aside .row [role=switch]").click()`);
  await until("turned off, the page is as it was", async () => Number(await zoom()) === 1);
  await quit();
});
