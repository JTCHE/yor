// Google's list of dangerous sites, fetched by the browser itself with Yor's key, stops Google's own test pages (NETWORK=1 LIMIT=600).
import { go, picture, quit, sleep, start, target, test, until } from "./browser.mjs";

const good = "https://testsafebrowsing.appspot.com/", bad = good + "s/phishing.html";

test("safe_browsing_test", async () => {
  const ui = await start("--window-size=1000,700");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, good);
  await until("a page of the site that is no danger opens", async () => { const t = await target((u) => u === good); return !!t && t.eval(`document.links.length > 5`); }, 30000);
  // The list comes a few minutes after the first start at the latest: a page looked at before is only stopped once it is there.
  let words = "";
  await until("the dangerous one is stopped", async () => {
    await ui.key("t", 84, { ctrl: true });
    await go(ui, bad);
    await sleep(4000);
    const t = await target((u) => u.startsWith(bad) || u.startsWith("chrome-error"));
    words = t ? await t.eval("document.body.innerText") : "";
    return /Dangerous site|dangerous/i.test(words);
  }, 420000);
  picture("stopped");
  console.log(words);
  if (/Chrome/.test(words)) throw new Error("the warning speaks of Chrome");
  const warned = await target((u) => u.startsWith(bad) || u.startsWith("chrome-error"));
  const looks = await warned.eval(`(() => { const of = (id) => getComputedStyle(document.getElementById(id)); return [of("primary-button").borderRadius, of("details-button").borderRadius, of("primary-button").fontFamily === of("details-button").fontFamily].join(" "); })()`);
  if (looks !== "10px 10px true") throw new Error(`the warning's buttons aren't Yor's: ${looks}`);
  await quit();
});
