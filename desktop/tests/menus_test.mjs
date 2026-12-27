// The menus and what opens from them, in a real window in light and in dark: the + menu, a tab's with its submenu and a colour of its own,
// Alt's other row, Translate and Notify Me with their arrows, the toast that shares and goes dragged up, a page's history, and what a
// narrow sidebar keeps under its •••.
import { go, list, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

// Notify Me watches no page of this computer.
const shop = `http://shop.example:${new URL(site).port}`, elsewhere = "--host-resolver-rules=MAP *.example 127.0.0.1";
process.env.LC_ALL = "en_US.UTF-8";
const scheme = `<meta name="color-scheme" content="light dark"><style>:root { background: Canvas; }</style>`;
Object.assign(pages, {
  "/one": `<title>One</title>${scheme}<link rel=icon href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 1 1'><rect width='1' height='1' fill='crimson'/></svg>"><a id=on href="/two">Two</a>`,
  "/two": `<title>Two</title>${scheme}<h1>Two</h1><p>${"A page with words behind what opens over it. ".repeat(60)}</p>`,
  "/journal": `<html lang=fr><meta charset=utf-8>${scheme}<title>Le journal</title><h1>Le chat dort sur le canapé.</h1><p>Les habitants de la ville ont beaucoup aimé la nouvelle bibliothèque, ouverte depuis lundi dernier.</p>
    <p>Elle propose des livres, des journaux et des films pour tous les âges, et elle reste ouverte le dimanche matin.</p>`,
});

const wine = process.argv[2].endsWith("yor-in-wine");
test("menus_test", async () => {
  let ui = await start(elsewhere);
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const has = (selector) => ui.eval(`!!document.querySelector(${JSON.stringify(selector)})`);
  const named = (name) => `[...document.querySelectorAll("[role=menu] button")].findLast((b) => b.querySelector(".name")?.textContent === ${JSON.stringify(name)})`;
  const shut = async (what) => { await ui.key("Escape", 27); await until(`Escape closes ${what}`, async () => !(await has(".menu, .popover, .history"))); };
  /** The arrow's tip is on the box's edge, not cut off by the window. */
  const arrow = () => ui.eval(`(() => { const a = document.querySelector(".popover svg.arrow, .popover ~ svg.arrow")?.getBoundingClientRect(); return !!a && a.width > 0 && a.x >= 0 && a.y >= 0 && a.right <= innerWidth && a.bottom <= innerHeight; })()`);

  await send({ do: "openSettings", title: "pages" });
  await send({ do: "setSetting", title: "notifyMe", url: "on" });
  await send({ do: "setSetting", title: "tabColors", url: "on" });
  await send({ do: "closeSettings" });
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  const [x, y] = await one.eval(`(({ x, y }) => [x + 5, y + 5])(document.getElementById("on").getBoundingClientRect())`);
  for (const type of ["mousePressed", "mouseReleased"]) await one.send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount: 1 });
  await page("/two");
  for (const light of ["light", "dark"]) {
    const shot = async (name) => { await sleep(450); picture(`${light}-${name}`); };
    await send({ do: "perform", title: light === "dark" ? "appearanceDark" : "appearanceLight" });
    await until(`the window is ${light}`, () => ui.eval(`matchMedia("(prefers-color-scheme: ${light})").matches`));
    await sleep(400);

    await ui.click("aside .add");
    await until("the + menu writes Shift and = as +", () => ui.eval(`(() => { const keys = [...document.querySelectorAll(".menu.create kbd")].map((k) => k.textContent); return keys.length > 0 && !keys.some((k) => k.endsWith("Shift+=")); })()`));
    await shot("create");
    await shut("the + menu");

    await ui.click("nav [aria-current=page]", "right");
    if (wine) await until("a tab's menu opens Windows' own Share", () => ui.eval(`!!${named("Share…")}`));
    else {
      await until("a tab's menu has Share", () => ui.eval(`!!${named("Share")}`));
      await ui.eval(`${named("Share")}.click()`);
      await until("which opens beside it", () => ui.eval(`!!${named("Copy Link")} && !!document.querySelector(".menu.under")`));
    }
    await shot("tab-menu");
    const rows = () => ui.eval(`[...document.querySelectorAll(".menu .name")].map((n) => n.textContent).join()`);
    const before = await rows();
    await ui.send("Input.dispatchKeyEvent", { type: "rawKeyDown", key: "Alt", code: "AltLeft", windowsVirtualKeyCode: 18, modifiers: 1 });
    await until("Alt changes a row", async () => (await rows()) !== before);
    await ui.send("Input.dispatchKeyEvent", { type: "keyUp", key: "Alt", code: "AltLeft", windowsVirtualKeyCode: 18 });
    await until("until it is let go", async () => (await rows()) === before);
    await ui.eval(`${named("Tab Color")}.click()`);
    await until("Tab Color's swatches", () => has(".menu .wheel"));
    await ui.eval(`document.querySelector(".menu .wheel").click()`);
    await until("a colour of its own is picked beside the tab", async () => (await has("[aria-label^='Hex value']")) && (await arrow()));
    await shot("colour");
    await ui.eval(`document.querySelector("[role=dialog] .back").click()`);
    await until("Back opens the menu again", () => has(".menu"));
    await shut("the menu");

    await send({ do: "perform", title: "copyURL" });
    await until("the toast of a copied address shares it", () => has("output .pill button svg"));
    await shot("toast");
    const [toastX, toastY] = await ui.eval(`(({ x, y, height }) => [screenX + x + 40, screenY + y + height / 2].map(Math.round))(document.querySelector("output .pill").getBoundingClientRect())`);
    await real(`drag ${toastX} ${toastY} ${toastX} ${toastY - 45}`);
    await real(`release ${toastX} ${toastY - 45}`);
    await until("dragged up, it goes at once", async () => !(await has("output .pill")), 1200);

    await ui.click("aside [aria-label=Back]", "right");
    await until("Back's history, its icon there or the place of one", () => ui.eval(`(() => { const row = document.querySelector(".history [role=menuitem]"); if (row?.querySelector(".name, span:last-child")?.textContent !== "One" && row?.textContent !== "One") return false;
      const icon = row.querySelector("img"); return icon ? icon.complete && icon.naturalWidth > 0 : row.children.length > 0; })()`));
    await shot("history");
    await shut("the history");

    await ui.key("t", 84, { ctrl: true });
    await go(ui, `${shop}/two`);
    await until("a page of a shop is open", async () => (await list()).some((t) => t.url === `${shop}/two` && t.title === "Two"));
    await send({ do: "perform", title: "notifyMe" });
    await until("Notify Me asks, its arrow in the window", async () => (await has(".popover form input, form .popover input, form input")) && (await arrow()));
    await shot("notify");
    await shut("Notify Me");
    await ui.key("w", 87, { ctrl: true });

    await ui.key("t", 84, { ctrl: true });
    await go(ui, "/journal");
    await page("/journal");
    await until("the address offers a translation", () => ui.eval(`document.querySelector("[data-address] .line")?.textContent === "Translation Available"`), 20000);
    await ui.click("[data-address] .line");
    await until("Translate asks, its arrow in the window", async () => (await ui.eval(`document.querySelector("[role=dialog] p")?.textContent === "Translate this page to English?"`)) && (await arrow()));
    await shot("translate");
    await shut("Translate");
    await ui.key("w", 87, { ctrl: true });
    await until("the first tab is back", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Two")`));
  }

  // Beside the circles there is no room for the toggle and Reload under 212 px.
  await quit();
  process.env.CRA_WINDOW_BUTTONS = "circles";
  ui = await start();
  await send({ do: "sidebarResize", title: "begin" });
  await send({ do: "sidebarResize", title: "drag", x: -140, y: 0 });
  await send({ do: "sidebarResize", title: "end" });
  await until("a narrow sidebar has •••", async () => (await has("aside [aria-label='More options']")) && !(await has("aside [aria-label=Reload]")));
  await ui.click("aside [aria-label='More options']");
  await until("with Reload and the toggle", () => ui.eval(`[...document.querySelectorAll(".overflowed .name")].map((n) => n.textContent).join() === "Reload,Toggle Sidebar"`));
  await sleep(300);
  picture("narrow");
  await ui.eval(`[...document.querySelectorAll(".overflowed button")][1].click()`);
  await until("which hides it", async () => !(await has("aside [aria-label='More options']")));
});
