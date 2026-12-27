// Pages deleted on chrome://history, and Delete browsing data, leave the command bar too.
import { page, pages, picture, quit, real, site, sleep, start, target, test, until } from "./browser.mjs";

for (const name of ["walrus", "narwhal", "beluga"]) pages[`/${name}`] = `<title>All about the ${name}</title><h1>${name}</h1>`;

test("deleted_history_test", async () => {
  const ui = await start("--window-size=1000,800");
  const type = async (text) => {
    await real("tap Control_L+t");
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text });
    await sleep(500);
  };
  const shut = async () => { for (let i = 0; i < 3 && (await ui.eval(`!!document.querySelector(".bar input")`)); i++) { await real("tap Escape"); await sleep(300); } };
  const rows = async (word) => {
    await type(word);
    const text = await ui.eval(`[...document.querySelectorAll(".bar [role=option]")].map((e) => e.textContent).join("|")`);
    await shut();
    return text;
  };
  const suggested = async (name) => (await rows(name.slice(0, 5))).includes(`the ${name}`);
  // A page of Chromium's, asked through its own tab.
  const chrome = (start) => until(`${start} is loaded`, async () => {
    const found = await target((url) => url.startsWith(start));
    if (found && (await found.eval(`document.readyState === "complete"`))) return found;
    found?.socket.close();
  });
  const open = async (address) => { await type(address); await real("tap Return"); };

  for (const name of ["walrus", "narwhal", "beluga"]) {
    await open(`${site}/${name}`);
    (await page(`/${name}`)).socket.close();
    await sleep(500);
    await real("tap Control_L+w");
    await until("its tab closes", async () => !(await target((url) => url.endsWith(`/${name}`))));
  }
  for (const name of ["walrus", "narwhal", "beluga"]) await until(`the ${name} is suggested`, () => suggested(name));

  await open("chrome://history");
  const history = await chrome("chrome://history");
  await sleep(1500);
  // Its own list's Remove, for the one visit.
  await history.eval(`(async () => {
    const { BrowserProxyImpl } = await import("chrome://history/history.js"), list = BrowserProxyImpl.getInstance().handler;
    const { results } = await list.queryHistory("walrus", 10, null, null, true, true, []);
    await list.removeVisits(results.value.flatMap((v) => Object.entries(v.allTimestamps).map(([url, timestamps]) => ({ url, timestamps }))));
  })()`);
  history.socket.close();
  await until("a page deleted there is suggested no more", async () => !(await suggested("walrus")));
  if (!(await suggested("narwhal"))) throw new Error("the narwhal went with it");

  await open("chrome://settings/clearBrowserData");
  const settings = await chrome("chrome://settings");
  await sleep(1500);
  picture("clear");
  await until("its button is pressed", () => settings.eval(`(() => {
    const all = (root) => [...root.querySelectorAll("*")].flatMap((e) => [e, ...(e.shadowRoot ? all(e.shadowRoot) : [])]);
    const button = all(document).find((e) => e.id === "deleteButton" && !e.disabled && e.getBoundingClientRect().width);
    button?.click();
    return !!button;
  })()`));
  settings.socket.close();
  await until("nothing is suggested after Delete browsing data", async () => !(await suggested("narwhal")) && !(await suggested("beluga")));
  await quit();
});
