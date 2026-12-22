// A site installed as an app: Cra's sheet names it, it opens in a window of its own, its links to other sites come back to Cra, and it is removed.
import { Target, go, list, page, pages, picture, site, start, test, until } from "./browser.mjs";

const port = new URL(site).port;
Object.assign(pages, {
  "/mail": `<title>(2) Mail</title><p>Inbox</p><a id=in href="/mail?two">In</a><br><a id=out href="http://other.example:${port}/away">Out</a>`, "/mail?two": "<title>Second</title><p>Second</p>",
  "/away": "<title>Away</title><p>Away</p>",
});

test("apps_test", async () => {
  const ui = await start("--host-resolver-rules=MAP *.example 127.0.0.1");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const mails = async () => (await list()).filter((t) => t.type === "page" && t.url.startsWith(`${site}/mail`));
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/mail");
  await page("/mail");
  await send({ do: "perform", title: "installApp" });
  await until("the sheet names the app, without its count", () => ui.eval(`document.querySelector("[role=dialog] input, [role=alertdialog] input")?.value === "Mail"`));
  picture("sheet");
  await ui.key("Enter", 13);
  await until("it opens in a window of its own", async () => (await mails()).length === 2);
  picture("app");
  await send({ do: "openSettings", title: "behavior" });
  await send({ do: "setSetting", title: "installedApps" });
  await until("and is in the settings", () => ui.eval(`document.querySelector(".sheet .row")?.textContent.includes("Mail")`));
  picture("settings");
  await send({ do: "apps", title: "close" });
  await send({ do: "closeSettings" });

  // The tab's page is as wide as Cra's card; the app's is the other, in a window of its own.
  let window;
  const card = await ui.eval(`document.querySelector("main").getBoundingClientRect().width`);
  for (const found of await mails()) {
    const at = await Target.open(found.webSocketDebuggerUrl);
    if (Math.abs((await at.eval("innerWidth")) - card) > 2) window = at;
  }
  if (!window) throw new Error("no window of the app's own");
  await window.eval(`document.getElementById("out").click()`);
  await until("a link to another site opens in Cra", async () => (await list()).some((t) => t.url.endsWith("/away")));
  if ((await mails()).length !== 2) throw new Error("the app left its site");

  await send({ do: "openSettings", title: "behavior" });
  await send({ do: "setSetting", title: "installedApps" });
  await until("listed again", () => ui.eval(`!!document.querySelector(".sheet .row .remove")`));
  await ui.eval(`document.querySelector(".sheet .row .remove").click()`);
  await until("and removed", () => ui.eval(`!!document.querySelector(".sheet .none")`));
});
