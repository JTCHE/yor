// A call that shares a tab (the Mac's page-shared-tab-marks.scenario): the shared tab's row and page are ringed in yellow, another tab offers "Share
// this tab instead", a press on it moves the call there, and every mark goes with the call. The page shares itself (preferCurrentTab), so no picker
// of the desktop's.
import { go, page, pages, picture, quit, real, shown, sleep, start, test, until } from "./browser.mjs";

pages["/present"] = `<title>Present</title><h1>Present</h1>`;
pages["/other"] = `<title>Other</title><h1>Other</h1>`;

test("sharing_test", async () => {
  const ui = await start();
  const open = async (path) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); return page(path); };
  const row = (title) => `[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === "${title}")`;
  const marks = () => ui.eval(`[[...document.querySelectorAll("nav .row.shared .title")].map((e) => e.textContent).join(), [...document.querySelectorAll("nav .row:has(.instead) .title")].map((e) => e.textContent).join()].join("|")`);
  await open("/other");
  const present = await open("/present");
  await sleep(500);
  if ((await marks()) !== "|") throw new Error(`marks with no call: ${await marks()}`);
  // Chrome's question comes over the page. Escape is no.
  const ask = () => present.eval(`window.said = ""; navigator.mediaDevices.getDisplayMedia({ preferCurrentTab: true, video: true }).then((s) => { window.sharing = s; window.said = "yes"; }, (e) => { window.said = e.name; }); 0`);
  const said = () => present.eval("window.said");
  await ask();
  await sleep(1500);
  picture("prompt");
  await real("tap Escape");
  await until("Escape says no", async () => (await said()) === "NotAllowedError");
  // Its two buttons take the keys, one after the other.
  for (let tabs = 1; (await said()) !== "yes"; tabs++) {
    if (tabs > 5) throw new Error("no button of the question allows it");
    await ask();
    await sleep(1500);
    for (let i = 0; i < tabs; i++) await real("tap Tab");
    await real("tap space");
    await sleep(500);
    if (!(await said())) { await real("tap Escape"); await until("answered", said); }
  }
  await until("the shared tab is marked, and the other can take over", async () => (await marks()) === "Present|Other");
  await until("its page has the yellow ring", () => ui.eval(`!!document.querySelector(".pane .ring")`));
  picture("shared");
  await ui.eval(`${row("Other")}.querySelector(".instead").click()`);
  await until("the call moves to the other, which shows", async () => (await shown(ui)) === "Other" && (await marks()).startsWith("Other|"));
  picture("instead");
  await present.eval("sharing.getTracks().forEach((t) => t.stop())");
  await until("the call ends, and the marks", async () => (await marks()) === "|" && !(await ui.eval(`!!document.querySelector(".pane .ring")`)));
  await quit();
});
