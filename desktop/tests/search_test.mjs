// Chrome's search engines in Cra: the one picked, one added, their keywords in the command bar.
import { page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

for (const words of ["cats%20dogs", "blue%20sky"]) pages[`/find?w=${words}`] = "<title>Found</title><h1>Found</h1>";

test("search_test", async () => {
  let ui = await start("--window-size=1000,800");
  const settings = async () => {
    await real("tap Control_L+comma");
    await until("Settings open", () => ui.eval(`(() => { const tab = [...document.querySelectorAll("[role=tab]")].find((e) => e.textContent === "Profiles"); tab?.click(); return !!tab; })()`));
    await until("on Profiles", () => ui.eval(`!!document.querySelector(".setting select")`));
  };
  const close = async () => { await real("tap Escape"); await until("Settings close", () => ui.eval(`!document.querySelector("[role=dialog]")`)); };
  const engines = () => ui.eval(`[...document.querySelector(".setting select").options].map((o) => o.textContent)`);
  const chosen = () => ui.eval(`document.querySelector(".setting select").selectedOptions[0].textContent`);
  const type = async (name, text) => {
    await ui.eval(`document.querySelector('input[aria-label="${name}"]').focus(), document.querySelector('input[aria-label="${name}"]').select()`);
    await ui.send("Input.insertText", { text });
  };

  await settings();
  await until("Chrome's engines are listed", async () => { const all = await engines(); return ["Google", "DuckDuckGo", "Kagi"].every((n) => all.includes(n)); });
  if ((await chosen()) !== "Google") throw new Error(await chosen());

  // The person's own, of this test's site.
  await type("Address", `${site}/find?w=%s`);
  await real("tap Return");
  await until("one is added", () => ui.eval(`!!document.querySelector('[aria-label^="Edit "]') && document.querySelector('input[aria-label="Address"]').value === ""`));
  await ui.eval(`document.querySelector('[aria-label^="Edit "]').click()`);
  await type("Name", "Finder");
  await type("Keyword", "ff");
  await real("tap Return");
  await until("named", () => ui.eval(`!!document.querySelector('[aria-label="Edit Finder"]')`));
  await sleep(200);
  picture("settings");
  await close();

  await real("tap Control_L+t");
  await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "ff" });
  await real("tap Tab");
  await until("Tab on its keyword searches there", () => ui.eval(`document.querySelector(".bar .scope")?.textContent.includes("Finder") ?? false`));
  await ui.send("Input.insertText", { text: "cats dogs" });
  await sleep(300);
  picture("scope");
  await real("tap Return");
  await until("its page opens", async () => (await page("/find?w=cats%20dogs")).eval("document.title === 'Found'"));

  await settings();
  await ui.eval(`(() => { const s = document.querySelector(".setting select"); s.value = [...s.options].find((o) => o.textContent === "Finder").value; s.dispatchEvent(new Event("change", { bubbles: true })); })()`);
  await until("it is the default", async () => (await chosen()) === "Finder");
  await close();
  await real("tap Control_L+t");
  await until("the bar opens again", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "blue sky" });
  await sleep(300);
  await real("tap Return");
  await until("words typed go there", async () => (await page("/find?w=blue%20sky")).eval("document.title === 'Found'"));
  await sleep(500);
  await quit();

  ui = await start("--window-size=1000,800");
  await settings();
  await until("and after a restart, from Chrome's own list", async () => (await chosen()) === "Finder");
  await quit();
});
