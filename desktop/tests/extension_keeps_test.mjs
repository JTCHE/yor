// What an extension keeps (Bitwarden's sign-in) is there when Cra opens again after Ctrl+Q, in the first profile and
// in another one's own.
import { ended, go, page, pages, picture, real, sleep, start, target, test, until } from "./browser.mjs";

pages["/one"] = `<title>Page One</title><h1>One</h1>`;
pages["/two"] = `<title>Page Two</title><h1>Two</h1>`;
const folder = new URL("extension", import.meta.url).pathname;
const open = () => start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
const tile = "document.querySelector('[aria-label=\"Cra test\"]')";

/** The extension's popup over the page shown, opened as a person does; what `code` gives in it. */
async function inPopup(ui, code) {
  await until("the site controls list the extension", () => ui.eval(`(() => { if (!document.querySelector(".popover .more")) { document.querySelector(".sites")?.click(); return false; } return !!${tile}; })()`));
  await sleep(400);
  const at = await ui.eval(`(() => { const r = ${tile}.getBoundingClientRect(); return [r.x + r.width / 2 + screenX + (outerWidth - innerWidth) / 2, r.y + r.height / 2 + screenY + (outerHeight - innerHeight) / 2].map(Math.round); })()`);
  await real(`click ${at[0]} ${at[1]}`);
  const popup = await until("its popup opens", async () => { const it = await target((url) => url.endsWith("/popup.html")); return (await it?.eval("document.readyState === 'complete' && !!chrome.storage")) && it; });
  const got = await popup.eval(code);
  popup.eval("window.close()").catch(() => {});
  await until("and closes", async () => !(await target((url) => url.endsWith("/popup.html"))));
  return got;
}
const keep = (who) => `chrome.storage.local.set({ who: "${who}" }).then(() => chrome.storage.local.get("who")).then((r) => r.who)`;
const kept = `chrome.storage.local.get("who").then((r) => r.who ?? "nothing")`;
const says = async (ui, code, who, when) => { const got = await inPopup(ui, code); console.log(`${when}: ${got}`); if (got !== who) throw new Error(`${when} the extension has ${got}, not ${who}`); };
const quits = async () => { await real("down Control_L"); await real("tap q"); await sleep(400); await real("tap q"); await real("up Control_L"); await ended(); };

test("extension_keeps_test", async () => {
  let ui = await open();
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  await sleep(500);
  await real("tap Control_L+t");
  await go(ui, "/one");
  await page("/one");
  await says(ui, keep("me"), "me", "signed in");
  await quits();

  ui = await open();
  await page("/one");
  await says(ui, kept, "me", "after Ctrl+Q");
  picture("after-quit");

  await send({ do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  const work = await ui.eval(`[...document.querySelectorAll("footer .space")].at(-1).dataset.icon.split(" ")[1]`);
  await send({ do: "newProfile", title: "Office", ids: [work] });
  await sleep(500);
  await real("tap Control_L+t");
  await go(ui, "/two");
  await page("/two");
  await says(ui, kept, "nothing", "in another profile");
  await says(ui, keep("office"), "office", "signed in there");
  await quits();

  ui = await open();
  await page("/two");
  await says(ui, kept, "office", "after Ctrl+Q, in the other profile");
  const first = await ui.eval(`document.querySelector("footer .space").dataset.icon.split(" ")[1]`);
  await send({ do: "focusSpace", id: first });
  await page("/one");
  await sleep(500);
  await says(ui, kept, "me", "and in the first");
  await quits();
});
