// Boosts: a new one from the Site Control Center colours, writes on and zaps the page as it is edited, is still there after a
// reload and a restart, and goes when it is turned off in the Library.
import { existsSync, readFileSync } from "node:fs";
import { out, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/shop"] = "<title>Shop</title><body><h1 id=head>Shop</h1><div id=ad style='width:300px;height:120px;background:#fc0'>Buy</div><p>Text</p><a id=gift href='cra-boost:cut'>A Boost</a>";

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

  // A right click lists the sizes; a click only takes the next.
  await ui.eval(`${panel}.querySelector("[aria-label=Size]").dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }))`);
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].at(-1).click()`);
  await until("the page is larger at once", async () => Number(await zoom()) > 1);
  await until("the address has its button", () => ui.eval(`!!document.querySelector("nav .sparks, .address .sparks, .sparks")`));
  await ui.eval(`${panel}.querySelector("[aria-label='Invert lightness']").click()`);
  await until("and inverted", () => shop.eval(`getComputedStyle(document.documentElement).filter.includes("invert")`));
  picture("inverted");
  await ui.eval(`${panel}.querySelector("[aria-label=Undo]").click()`);
  await until("Undo", () => shop.eval(`!getComputedStyle(document.documentElement).filter.includes("invert")`));

  // The tint: the engine's own drawing, which no style tells.
  const drawn = async () => {
    const { data } = await shop.send("Page.captureScreenshot", { format: "png" });
    const { x, y } = await shop.eval(`(() => { const r = document.getElementById("ad").getBoundingClientRect(); return { x: r.right - 10, y: r.bottom - 10 }; })()`);
    return ui.eval(`(async () => { const i = new Image(); i.src = "data:image/png;base64,${data}"; await i.decode(); const c = document.createElement("canvas"); c.width = i.width; c.height = i.height;
      const g = c.getContext("2d"); g.drawImage(i, 0, 0); return [...g.getImageData(${x}, ${y}, 1, 1).data].slice(0, 3).join(); })()`);
  };
  const plain = await drawn();
  const wheel = await ui.eval(`(() => { const r = document.querySelector("[role=group][aria-label=Color]").getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 + 28 }; })()`);
  for (const type of ["mousePressed", "mouseReleased"]) await ui.send("Input.dispatchMouseEvent", { type, ...wheel, button: "left", clickCount: 1 });
  await until("the wheel colours the page", async () => (await drawn()) !== plain);
  if ((await shop.eval(`getComputedStyle(document.documentElement).filter`)) !== "none") throw new Error("with no filter");
  picture("tinted");
  await ui.eval(`${panel}.querySelector("[aria-label=Undo]").click()`);
  await until("Undo takes it off", async () => (await drawn()) === plain);

  await press("Code");
  await until("the code is there", () => ui.eval(`!!${panel}.querySelector("[role=textbox]")`));
  await real(`click ${await ui.eval(`(() => { const r = ${panel}.querySelector("[role=textbox]").getBoundingClientRect(); return [screenX + r.x + 60, screenY + r.y + 12].map(Math.round).join(" "); })()`)}`);
  await until("a click there takes the keys", () => ui.eval(`document.hasFocus() && document.activeElement === ${panel}.querySelector("[role=textbox]")`));
  await ui.send("Input.insertText", { text: "#head { color: rgb(0, 128, 128) }" });
  await until("CSS shows as it is typed", () => shop.eval(`getComputedStyle(document.getElementById("head")).color === "rgb(0, 128, 128)"`));
  await until("in its colours", () => ui.eval(`${panel}.querySelector(".selector")?.textContent === "#head" && ${panel}.querySelector(".property")?.textContent === "color"`));
  picture("code");
  // What can follow is offered under the caret, and Return takes it.
  await real("tap Return");
  await ui.send("Input.insertText", { text: "p { back" });
  await until("it is offered", () => ui.eval(`${panel}.querySelector(".list [role=option]")?.textContent === "background-color"`));
  picture("suggestions");
  await real("tap Return");
  await ui.send("Input.insertText", { text: "#ffcc0080" });
  await until("a hex colour has its swatch", () => ui.eval(`${panel}.querySelector(".swatch")?.dataset.hex === "#ffcc0080"`));
  await until("and the page its ground", () => shop.eval(`getComputedStyle(document.querySelector("p")).backgroundColor.startsWith("rgba(255, 204, 0")`));
  const swatch = await ui.eval(`(() => { const r = ${panel}.querySelector(".swatch").getBoundingClientRect(); return { x: r.x + 5, y: r.y + 5 }; })()`);
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...swatch });
  await until("whose picker opens under the pointer", () => ui.eval(`!!${panel}.querySelector(".picker")`));
  picture("code-picker");
  await press("Back");

  await ui.eval(`${panel}.querySelector("[aria-label^=Zap]").click()`);
  await until("Zap's bar comes", () => ui.eval(`!!${shelf}`));
  await sleep(600);
  // A click asks first, under the element; the popover is in a closed shadow root, so its button by its place (BoostZap).
  const zapThis = async () => {
    await shop.click("#ad");
    await sleep(300);
    if ((await shop.eval(`getComputedStyle(document.getElementById("ad")).display`)) !== "block") throw new Error("a click asks first");
    const at = await shop.eval(`(() => { const r = document.getElementById("ad").getBoundingClientRect(); return { x: r.x + 42, y: r.bottom + 41 }; })()`);
    for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) await shop.send("Input.dispatchMouseEvent", { type, ...at, button: "left", clickCount: 1 });
  };
  await zapThis();
  await until("Zap this hides it", () => shop.eval(`getComputedStyle(document.getElementById("ad")).display === "none"`));
  await until("a cell brings it back", () => ui.eval(`${shelf}.querySelectorAll(".cells button").length === 1`));
  picture("zapped");
  await ui.eval(`${shelf}.querySelector(".cells button").click()`);
  await until("it is back", () => shop.eval(`getComputedStyle(document.getElementById("ad")).display === "block"`));
  await zapThis();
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
  await until("lists it", () => ui.eval(`document.querySelector("aside[aria-label=Library] .row .title")?.textContent === "My Boost"`));
  await until("a site with no icon has the brush", () => ui.eval(`!!document.querySelector("aside[aria-label=Library] .row .icon svg")`));
  picture("library");
  await ui.click("aside[aria-label=Library] .row", "right");
  await until("its menu shares it", () => ui.eval(`[...document.querySelectorAll(".menu button")].some((b) => b.textContent.includes("Share Boost…") && !b.disabled)`));
  await ui.eval(`[...document.querySelectorAll(".menu button")].find((b) => b.textContent.includes("Share Boost…")).click()`);
  await until("its link is copied", () => ui.eval(`document.querySelector("output")?.textContent.includes("Copied Boost URL")`));
  await ui.eval(`document.querySelector("aside[aria-label=Library] .row [role=switch]").click()`);
  await until("turned off, the page is as it was", async () => Number(await zoom()) === 1);
  await shop.click("#gift");
  await until("a Boost's link is Cra's to open", () => ui.eval(`document.body.textContent.includes("This Boost Link Doesn’t Work")`));
  await quit();
});
