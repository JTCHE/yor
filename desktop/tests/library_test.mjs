// The Library: its button and keys, a real download in it, a closed tab restored, the spaces' cards; the page beside it
// is moved, never laid out again.
import { page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = "<title>First page</title><body style='background:#cde'><h1>One</h1>";
pages["/two"] = "<title>Second page</title><body style='background:#edc'><h1>Two</h1>";
pages["/get"] = "<title>Get</title><a id=a download='notes.txt' href='data:text/plain,hello'>Get</a>";

test("library_test", async () => {
  const ui = await start("--window-size=1200,820");
  const open = async (url) => {
    await real("tap Control_L+t");
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: site + url });
    await sleep(200);
    await real("tap Return");
    return page(url);
  };
  const shelf = `document.querySelector("aside[aria-label=Library]")`;
  const titles = () => ui.eval(`[...${shelf}.querySelectorAll(".row .title")].map((e) => e.textContent)`);
  const still = () => until("it is in", () => ui.eval(`${shelf}?.style.left === "0px"`));

  await open("/one");
  const get = await open("/get");
  await get.eval("document.getElementById('a').click()");
  const second = await open("/two");
  await sleep(400);
  const size = await second.eval("[innerWidth, innerHeight].join()");
  await second.eval("window.sizes = 0; addEventListener('resize', () => sizes++)");

  await real("tap Control_L+Shift_L+l");
  await until("Ctrl+Shift+L opens the Library", () => ui.eval(`!!${shelf}`));
  await still();
  await until("with the downloaded file", async () => (await titles()).includes("notes.txt"));
  await sleep(700);
  picture("downloads");
  if ((await ui.eval(`${shelf}.getBoundingClientRect().width`)) !== 417) throw new Error("not 417 wide");
  if ((await second.eval("[innerWidth, innerHeight].join()")) !== size || (await second.eval("sizes"))) throw new Error("the page was laid out again");

  await ui.eval(`${shelf}.querySelector('[role=tab][aria-label="Archived Tabs"]').click()`);
  await sleep(700);
  picture("empty");
  await real("tap Escape");
  await until("Escape leaves it", () => ui.eval(`!${shelf}`));
  await until("the page has its place back", async () => (await second.eval("[innerWidth, innerHeight].join()")) === size);
  if (await second.eval("sizes")) throw new Error("the page was laid out again as it left");
  await until("and the keyboard", () => second.eval("document.hasFocus()"));

  await real("tap Control_L+w");
  await real("tap Control_L+Shift_L+l");
  await until("the archive has the closed tab", async () => (await ui.eval(`!!${shelf}`)) && (await titles()).includes("Second page"));
  await still();
  await sleep(400);
  picture("archive");
  await ui.eval(`${shelf}.querySelector(".row .open").click()`);
  await until("a click restores it", () => ui.eval(`!!document.querySelector("output button")`));
  await sleep(300);
  picture("restored");
  await ui.eval(`document.querySelector("output button").click()`);
  await until("its toast goes to it", () => ui.eval(`!${shelf} && document.querySelector("[aria-current=page]").textContent.includes("Second page")`));

  await ui.eval(`document.querySelector("[aria-label=Library]").click()`);
  await until("its button opens it", () => ui.eval(`!!${shelf}`));
  await still();
  await ui.eval(`${shelf}.querySelector("[role=tab][aria-label=Spaces]").click()`);
  await until("the spaces are cards", () => ui.eval(`!!${shelf}.querySelector(".card")`));
  await sleep(700);
  picture("spaces");
  await real("tap Escape");
  await until("which it leaves", () => ui.eval(`!${shelf}`));

  // From a hidden sidebar.
  await real("tap Control_L+s");
  await until("the sidebar hides", () => ui.eval(`!document.querySelector("aside")`));
  await real("tap Control_L+Shift_L+j");
  await until("the Library comes without it", () => ui.eval(`!!${shelf} && document.querySelectorAll("aside").length === 1`));
  await still();
  await sleep(300);
  picture("from-hidden");
  await real("tap Escape");
  await until("and it is hidden again", () => ui.eval(`!document.querySelector("aside")`));
  await quit();
});
