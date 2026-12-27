// A window of 640 by 420, French for its long words: nothing to press hangs out of it, and the search stays beside a sidebar over it.
import assert from "node:assert/strict";
import { go, list, pages, picture, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/a"] = "<title>One</title><h1>One</h1>";
process.env.LANG = "fr_FR.UTF-8";
process.env.LANGUAGE = "fr";
delete process.env.LC_ALL;

// What is out of the window, but for what a panel that scrolls can bring in.
const OUT = `(() => {
  const w = innerWidth, h = innerHeight;
  const scrolls = (e) => { for (let p = e.parentElement; p; p = p.parentElement) { const s = getComputedStyle(p); if (/auto|scroll/.test(s.overflowX + s.overflowY)) return true; } return false; };
  return [...document.querySelectorAll("button, input, h1, h2, h3, [role=dialog], [role=menu], form")].filter((e) => {
    const r = e.getBoundingClientRect();
    if (!r.width || !r.height || !e.checkVisibility({ opacityProperty: true, visibilityProperty: true }) || scrolls(e)) return false;
    // The space that made room for Create a Space, out of sight beside it.
    if (document.querySelector("aside.creating") && e.closest("aside.creating > :not([role=dialog])")) return false;
    return r.left < -2 || r.top < -2 || r.right > w + 2 || r.bottom > h + 2;
  }).map((e) => e.getAttribute("aria-label") || e.textContent.trim().slice(0, 30));
})()`;

test("a small window holds what Cra opens in it", async () => {
  const ui = await start("--window-size=640,420", "--host-resolver-rules=MAP *.example 127.0.0.1");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  await until("the home's search", () => ui.eval(`!!document.querySelector(".home input, .home [role=combobox]") || document.querySelectorAll("input").length > 0`));
  await real("tap Control_L+s");
  await sleep(1000);
  picture("floating");
  assert.deepEqual(await ui.eval(OUT), [], "with the sidebar over the home");
  await real("tap Control_L+s");
  await real("tap Control_L+t");
  // Notify Me refuses what is on this computer.
  const shop = `http://shop.example:${new URL(site).port}/a`;
  await go(ui, shop);
  await until("the page", async () => (await list()).some((t) => t.url === shop && t.title === "One"));
  await send({ do: "setSetting", title: "notifyMe", url: "on" });
  for (const title of ["newProfile", "newSpace", "editTheme", "shareCra", "notifyMe", "newBoost"]) {
    await send({ do: "perform", title });
    await until(title, () => ui.eval(`!!document.querySelector("[role=dialog], form[aria-label]")`));
    await sleep(900);
    picture(title);
    assert.deepEqual(await ui.eval(OUT), [], title);
    if (title === "newBoost") break;
    await ui.key("Escape", 27);
    await until(`${title} gone`, () => ui.eval(`!document.querySelector("[role=dialog], form[aria-label]")`));
  }
  // The last button of a panel cut by the window is a scroll away.
  assert.equal(await ui.eval(`(() => { const all = [...document.querySelectorAll("[role=dialog] button")], last = all.at(-1); last.scrollIntoView(); const r = last.getBoundingClientRect(); return r.bottom <= innerHeight && r.top >= 0; })()`), true, "the Boost's last button");
});
