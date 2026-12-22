// Cra on a computer in French: the sidebar, its menus and Settings, with a picture of each, and no text cut by its own box.
import { go, page, pages, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

for (const name of ["Une", "Deux"]) pages[`/${name}`] = `<title>${name}</title>${name}`;
pages["/form"] = "<title>Form</title><form><input required></form>";
process.env.LANG = "fr_FR.UTF-8";
// Cra has no Turkish yet and Chromium does: the two speak the first language they share. (An engine from before
// cra_shell_locale: CRA_TEST_LANGUAGE=fr.)
process.env.LANGUAGE = process.env.CRA_TEST_LANGUAGE ?? "tr:fr";
delete process.env.LC_ALL;

/** Words that don't fit in their own box: a row's title may end in "…", a button or a line of Settings may not. */
const cut = `[...document.querySelectorAll("body *")].filter((e) => e.clientWidth && e.scrollWidth > e.clientWidth + 1 && !e.closest("nav .row") && getComputedStyle(e).textOverflow !== "ellipsis"
  && [...e.childNodes].some((n) => n.nodeType === 3 && n.data.trim())).map((e) => e.textContent.trim())
  .concat([...document.querySelectorAll("input[placeholder]")].filter((e) => !e.value && e.scrollWidth > e.clientWidth + 1).map((e) => e.placeholder))`;

await test("french_test", async () => {
  const ui = await start("--window-size=1200,820");
  const cuts = [];
  const look = async (name) => { await sleep(400); picture(name); for (const text of await ui.eval(cut)) cuts.push(`${name}: ${text}`); };
  await until("the interface is in French", () => ui.eval(`document.body.textContent.includes("Nouvel onglet")`));
  for (const name of ["Une", "Deux"]) {
    await real("tap Control_L+t");
    await until("the command bar speaks French", () => ui.eval(`document.querySelector(".bar input")?.placeholder.startsWith("Rechercher")`));
    if (name === "Une") await look("command-bar");
    await go(ui, `/${name}`);
    await page(`/${name}`);
  }
  await look("sidebar");
  await real("tap Control_L+t");
  await until("the command bar again", () => ui.eval(`!!document.querySelector(".bar input")`));
  await go(ui, "/form");
  const form = await page("/form");
  const said = await form.eval(`[document.querySelector("input").validationMessage, navigator.language].join(" ")`);
  if (!said.startsWith("Veuillez") || !said.includes(" fr")) throw new Error(`Chromium says: ${said}`);

  const at = await ui.eval(`(() => { const r = [...document.querySelectorAll("nav .row")].find((e) => e.textContent.includes("Une")).getBoundingClientRect(); return { x: r.x + 60, y: r.y + r.height / 2 }; })()`);
  for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) await ui.send("Input.dispatchMouseEvent", { type, ...at, button: "right", clickCount: 1 });
  await until("a tab's menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.includes("Archiver l’onglet"))`));
  await look("tab-menu");
  await ui.key("Escape", 27);
  await ui.eval(`document.querySelector("[aria-label='Menu de l’espace']").click()`);
  await until("the space's menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.includes("Renommer l’espace"))`));
  await look("space-menu");
  await ui.key("Escape", 27);

  await ui.eval(`document.querySelector("[aria-label='Menu de Yor']").click()`);
  await until("the ⋯ menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((e) => e.textContent.includes("Réglages"))`));
  await look("app-menu");
  await ui.key("Escape", 27);

  await real("tap Control_L+comma");
  await until("Settings opens", () => ui.eval(`!!document.querySelector("[aria-label='Réglages']")`));
  const tabs = await ui.eval(`document.querySelectorAll("[aria-label='Réglages'] [role=tab]").length`);
  if (!tabs) throw new Error("no tabs in Settings");
  let words = "";
  for (let n = 0; n < tabs; n++) {
    await ui.eval(`document.querySelectorAll("[aria-label='Réglages'] [role=tab]")[${n}].click()`);
    await look(`settings-${n + 1}`);
    words += await ui.eval(`document.querySelector("[aria-label='Réglages']").textContent`);
    const inside = await ui.eval(`document.querySelectorAll("[aria-label='Réglages'] nav button").length`);
    for (let k = 1; k < inside; k++) {
      await ui.eval(`document.querySelectorAll("[aria-label='Réglages'] nav button")[${k}].click()`);
      await look(`settings-${n + 1}-${k + 1}`);
    }
  }
  if (!words.includes("français (France)") || !/\d\u202f\d{3} règles/.test(words)) throw new Error("languages' names and numbers aren't French");
  await real("tap Escape");
  await until("nothing is cut", async () => { if (cuts.length) throw new Error(cuts.join(" | ")); return true; }, 1);
  await quit();
});
