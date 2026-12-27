// The tabs as an extension sees them: in the sidebar's order, whatever order they were loaded in (#2862), and with each index it
// hears or gives counted without the blank page that holds the window's strip open (#2678). With the Mac's own extension for both.
import { go, inPlace, page, pages, quit, real, start, target, test, until } from "./browser.mjs";

for (const name of ["alpha", "beta", "gamma", "delta"]) pages[`/?n=${name}`] = `<title>${name}</title><h1>${name}</h1>`;
const folder = new URL("../../Tests/Fixtures/TabIndexExtension", import.meta.url).pathname;

test("extension_order_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const row = (name) => ui.eval(`[...document.querySelectorAll("nav [data-row]")].find((r) => r.textContent.includes(${JSON.stringify(name)}))?.dataset.row`);
  for (const name of ["alpha", "beta", "gamma", "delta"]) {
    await real("tap Control_L+t");
    await go(ui, `/?n=${name}`);
    await inPlace(ui, await page(`/?n=${name}`));
  }
  const worker = await until("its worker runs", () => target((url) => url.startsWith("chrome-extension://") && url.endsWith("/worker.js")));
  const check = (name, own) => worker.eval(`chrome.tabs.query({}).then((all) => checks.${name}(all.find((t) => nameOf(t) === ${JSON.stringify(own)})))`);
  const order = (want, what) => until(what, async () => {
    const got = await check("order", "delta");
    if (got !== want) throw new Error(got);
    return true;
  });

  // promise: #2862
  await order("delta gamma beta alpha", "an extension lists the tabs as the sidebar does, the newest first");
  await send({ do: "pinTab", id: await row("beta") });
  await order("beta delta gamma alpha", "one that is pinned moves for it too");
  await check("pair", "alpha");
  await send({ do: "selectTab", id: await row("gamma") });
  await order("beta alpha delta gamma", "a group of its own stays whole, at its first tab's place");
  await check("unpair", "alpha");
  await send({ do: "selectTab", id: await row("alpha") });
  await order("beta delta gamma alpha", "and out of it, they go back to their own");

  // promise: #2678
  for (const name of ["window", "highlight", "move", "create", "group"]) {
    const said = await check(name, "alpha");
    if (said.includes("wrong") || !said.includes("right")) throw new Error(`${name}: ${said}`);
    console.log(`ok: ${name}: ${said}`);
  }
  await quit();
});
