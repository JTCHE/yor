// The mouse's wheel pressed on a tab, in a sidebar long enough to scroll: a Today tab goes, a pinned one or a favorite closes and stays.
import { go, page, pages, picture, real, shown, start, test, titles, until } from "./browser.mjs";

const names = ["One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight"];
for (const name of names) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1>`;

test("wheel_test", async () => {
  const ui = await start("--window-size=1000,420");
  for (const [i, name] of names.entries()) {
    if (i) await real("tap Control_L+t");
    await go(ui, `/${name}`);
    await page(`/${name}`);
    await until(`${name} is open`, async () => (await shown(ui)) === name);
  }
  const row = (name) => ui.eval(`(() => { const e = [...document.querySelectorAll("nav .row .open")].find((r) => r.textContent.trim() === ${JSON.stringify(name)}); e?.scrollIntoView({ block: "nearest" });
    const r = e?.getBoundingClientRect(); return r && { id: e.closest("[data-id]")?.dataset.id, at: [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" ") }; })()`);
  const wheel = async (name) => { const r = await until(`${name}'s row`, () => row(name)); await new Promise((f) => setTimeout(f, 300)); await real(`wheel ${(await row(name)).at}`); return r; };
  await until("the list scrolls", () => ui.eval(`[...document.querySelectorAll("nav, nav *")].some((e) => e.scrollHeight > e.clientHeight + 1 && /auto|scroll/.test(getComputedStyle(e).overflowY))`));

  await wheel("Six");
  await until("a Today tab goes", async () => !(await titles(ui)).includes("Six"));
  await wheel("Eight");
  await until("the open one too", async () => !(await titles(ui)).includes("Eight") && (await shown(ui)) !== "Eight");

  // One is pinned while it is open.
  await real(`click ${(await until("One's row", () => row("One"))).at}`);
  await until("One is open", async () => (await shown(ui)) === "One");
  await ui.eval(`window.craEngine.send(JSON.stringify({ do: "perform", title: "pinTab" }))`);
  await until("One is pinned", async () => (await titles(ui))[0] === "One");
  await wheel("One");
  await until("the pinned one closes, and stays", async () => (await shown(ui)) !== "One" && (await titles(ui)).includes("One"));
  await wheel("One");
  await new Promise((f) => setTimeout(f, 800));
  if (!(await titles(ui)).includes("One")) throw new Error("a second press took the pinned tab away");
  picture("pinned-stays");
});
