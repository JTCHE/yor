// The sidebar by hand in the real browser: tabs picked with Ctrl and Shift and their menu, a folder made of them, middle and
// double clicks, and Ctrl+Z, which a page's text field keeps for itself.
import { go, page, pages, picture, quit, real, start, test, titles, until } from "./browser.mjs";

for (const name of ["One", "Two", "Three", "Four"]) pages[`/${name}`] = `<title>${name}</title><input value="kept" autofocus>${name}`;

await test("sidebar_test", async () => {
  const ui = await start();
  for (const name of ["One", "Two", "Three", "Four"]) {
    await ui.key("t", 84, { ctrl: true });
    await go(ui, `/${name}`);
    await page(`/${name}`);
  }
  const listed = async (...names) => { const all = await titles(ui); return names.every((n) => all.includes(n)); };
  await until("four tabs", () => listed("One", "Two", "Three", "Four"));
  const row = (title) => `[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open")`;
  /** A click on the row, as a pointer's with these keys. */
  async function click(title, { ctrl = false, shift = false, button = "left", times = 1 } = {}) {
    const at = await ui.eval(`(() => { const r = ${row(title)}.getBoundingClientRect(); return { x: r.x + 60, y: r.y + r.height / 2 }; })()`), modifiers = (ctrl ? 2 : 0) | (shift ? 8 : 0);
    await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...at, modifiers });
    for (let clickCount = 1; clickCount <= times; clickCount++) for (const type of ["mousePressed", "mouseReleased"]) await ui.send("Input.dispatchMouseEvent", { type, ...at, button, clickCount, modifiers });
  }
  const picked = () => ui.eval(`document.querySelectorAll("nav .row.picked").length`);
  const choose = (title) => until(`the menu has ${title}`, () => ui.eval(`(() => { const e = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === ${JSON.stringify(title)}); e?.click(); return !!e; })()`));

  await click("Two", { ctrl: true });
  await until("Ctrl-click picks a tab beside the open one", async () => (await picked()) === 1);
  picture("picked");
  await ui.key("Escape", 27);
  await until("Escape lets them go", async () => (await picked()) === 0);

  await click("One", { ctrl: true });
  await click("One", { button: "right" });
  await choose("New Folder with 2 Items");
  await until("a folder holds both", () => ui.eval(`!!document.querySelector("nav .row.folder")`));
  await ui.key("Escape", 27);
  picture("folder");

  await click("Two", { button: "middle" });
  await until("a middle click closes a tab", async () => !(await listed("Two")));
  await ui.eval(`document.activeElement?.blur()`);
  await ui.key("z", 90, { ctrl: true });
  await until("Ctrl+Z in the sidebar brings it back", () => listed("Two"));

  await click("Three", { button: "middle" });
  await until("another closes", async () => !(await listed("Three")));
  await click("Two");
  const two = await page("/Two");
  await two.eval(`document.querySelector("input").focus()`);
  await two.click("input");
  await real("tap Control_L+z");
  await new Promise((done) => setTimeout(done, 700));
  await until("Ctrl+Z in a page's field stays the field's", async () => !(await listed("Three")));

  await click("Two", { times: 2 });
  await until("a double click renames", () => ui.eval(`!!document.querySelector("nav input")`));
  await ui.key("Escape", 27);
  await quit();
});
