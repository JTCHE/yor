// A page's scrollbar is the Mac's: over the page while it scrolls, a round thumb with no arrows and no track, then gone.
import { go, page, pages, picture, real, start, test, until } from "./browser.mjs";

for (const [name, colour] of [["Light", "#fff"], ["Dark", "#222"]]) pages[`/${name}`] = `<title>${name}</title><style>body { margin: 0; background: ${colour} !important }</style><p>${name}</p><div style="height:4000px"></div>`;

test("scrollbar_test", async () => {
  const ui = await start("--window-size=1000,620");
  for (const name of ["Light", "Dark"]) {
    if (name === "Dark") await real("tap Control_L+t");
    await go(ui, `/${name}`);
    const tab = await page(`/${name}`);
    await until("it is laid out", () => tab.eval("innerHeight > 100"));
    if (!(await tab.eval("document.documentElement.clientWidth === innerWidth"))) throw new Error("the scrollbar takes none of the page's width");
    // The space bar scrolls it, as the wheel does.
    await tab.click("p");
    await real("tap space");
    await until(`${name} scrolls`, () => tab.eval("scrollY > 100"));
    picture(name.toLowerCase());
    await new Promise((done) => setTimeout(done, 1600));
    picture(`${name.toLowerCase()}-after`);
  }
});
