// Two windows with the same tabs: the pointer over one lights up nothing in the other, whatever changes in both.
import { go, list, pages, picture, real, sleep, start, Target, test, titles, until } from "./browser.mjs";

for (const name of ["One", "Two", "Three", "Four"]) pages[`/${name.toLowerCase()}`] = `<title>${name}</title><h1>${name}</h1>`;
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));

test("hover_test", async () => {
  const first = await start("--window-size=800,600");
  const known = (await interfaces())[0].id;
  for (const path of ["/one", "/two", "/three"]) { await first.key("t", 84, { ctrl: true }); await go(first, path); }
  await real("tap Control_L+n");
  const second = await until("a second window", async () => {
    const found = (await interfaces()).find((t) => t.id !== known);
    const ui = found && await Target.open(found.webSocketDebuggerUrl);
    return ui && (await ui.eval(`!!document.querySelector("aside")`)) && ui;
  });
  await sleep(500);
  await real("tap Escape");
  await until("with the same tabs", async () => (await titles(second)).join() === (await titles(first)).join());

  /** The row under the pointer, as the window draws it. */
  const lit = (ui) => ui.eval(`[...document.querySelectorAll("nav .row")].filter((e) => e.matches(":hover")).map((e) => e.textContent.trim()).join()`);
  const at = await second.eval(`(() => { const row = [...document.querySelectorAll("nav .row")].find((e) => e.textContent.includes("Two")).getBoundingClientRect(); return [screenX + row.x + 60, screenY + row.y + row.height / 2].map(Math.round).join(" "); })()`);
  await real(`move ${at}`);
  await until("the row under the pointer is lit", async () => (await lit(second)).includes("Two"));
  // Both windows are drawn again, three times.
  for (const path of ["/four", "/one", "/two"]) {
    await second.key("t", 84, { ctrl: true });
    await go(second, path);
    await sleep(400);
    const other = await lit(first);
    if (other) throw new Error(`the other window lit up ${other}`);
  }
  console.log("ok: nothing in the other window");
  picture("two-windows");
});
