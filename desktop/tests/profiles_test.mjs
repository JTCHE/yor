// One profile per space in the real browser: a site's cookies, find bar, dialogs and full screen in a space's own profile, a
// split of two profiles, a page that loads again in another, and all of it after a restart.
import { cookies, existsProfile, go, inPlace, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

pages["/in"] = `<title>In</title><h1>signed in</h1><script>document.cookie = "who=" + (new URLSearchParams(location.search).get("as") ?? "personal") + "; max-age=9999"</script>`;
pages["/first"] = pages["/in"].replace('new URLSearchParams(location.search).get("as") ?? "personal"', '"personal"');
pages["/second"] = pages["/in"].replace('new URLSearchParams(location.search).get("as") ?? "personal"', '"work"');
pages["/me"] = `<title>Me</title><p>needle</p>`;
pages["/you"] = `<title>You</title><p>needle needle</p>`;
const came = (path) => cookies[`127.0.0.1${path}`];
const send = (ui, command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);

test("profiles_test", async () => {
  let ui = await start();
  await sleep(500);
  await real("tap Control_L+t");
  await go(ui, "/first");
  await page("/first");
  // Set Profile ▸ New Profile… by its own steps.
  await ui.click("h1", "right");
  await until("Set Profile is in the space's menu", () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === "Set Profile"); b?.click(); return !!b; })()`));
  await until("with New Profile…", () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent === "New Profile…"); b?.click(); return !!b; })()`));
  await until("which asks for a name", () => ui.eval(`!!document.querySelector("#profile-name")`));
  await sleep(400);
  picture("new-profile");
  await ui.key("Escape", 27);
  await until("Escape calls it off", () => ui.eval(`!document.querySelector("#profile-name")`));

  await send(ui, { do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  await send(ui, { do: "perform", title: "newProfile" });
  await until("its profile's name", () => ui.eval(`!!document.querySelector("#profile-name")`));
  await ui.send("Input.insertText", { text: "Office" });
  await ui.key("Enter", 13);
  await until("which spaces use it, this one ticked", () => ui.eval(`document.querySelector("[role=checkbox][aria-label=Work]")?.getAttribute("aria-checked") === "true" && document.querySelectorAll("[role=checkbox][aria-checked=true]").length === 1`));
  await sleep(400);
  picture("which-spaces");
  await ui.key("Enter", 13);
  await until("it is made", () => ui.eval(`!document.querySelector("[role=dialog]")`));

  await real("tap Control_L+t");
  await go(ui, "/second");
  const second = await page("/second");
  await inPlace(ui, second);
  await sleep(500);
  picture("second-profile");
  await until("its folder is on disk", existsProfile);
  await real("tap Control_L+t");
  await go(ui, "/me");
  const me = await page("/me");
  if (came("/second") !== "" || came("/me") !== "who=work") throw new Error(`cookies: "${came("/second")}", "${came("/me")}"`);
  console.log("ok: the second profile has its own cookies");
  if (!(await me.eval(`document.visibilityState === "visible"`))) throw new Error("the page is out of sight");

  await real("tap Control_L+f");
  await sleep(800);
  picture("find");
  await real("tap Escape");
  await me.eval(`document.documentElement.requestFullscreen().then(() => 1)`);
  await until("it fills the screen", () => me.eval(`innerWidth === screen.width && innerHeight === screen.height`));
  picture("full-screen");
  await real("tap Escape");
  await inPlace(ui, me);
  await sleep(500);
  await me.eval(`setTimeout(() => { window.answer = confirm("From the second profile?"); }, 0); 1`);
  await sleep(800);
  picture("dialog");
  await real("tap Return");
  await until("its dialog is answered", () => me.eval(`window.answer === true`));

  // The first space again, then the second takes Default: its page loads again there.
  const spaces = await ui.eval(`JSON.stringify([...document.querySelectorAll("footer .space")].map((e) => e.dataset.icon.split(" ")[1]))`).then(JSON.parse);
  await send(ui, { do: "focusSpace", id: spaces[0] });
  await inPlace(ui, await page("/first"));
  await go2(ui, "/you");
  if (came("/you") !== "who=personal") throw new Error(`cookies: "${came("/you")}"`);
  console.log("ok: the first kept its own");
  await quit();

  ui = await start();
  await send(ui, { do: "focusSpace", id: spaces[1] });
  await until("the second profile's page is back", async () => came("/me") === "who=work" && !!(await page("/me")));
  await inPlace(ui, await page("/me"));
  delete cookies["127.0.0.1/me"];
  await send(ui, { do: "setProfile", id: spaces[1] });
  await until("on Default it loads again, with the first's cookies", () => came("/me") === "who=personal");
  await inPlace(ui, await page("/me"));
  picture("back-on-default");
  await quit();
});

async function go2(ui, path) {
  await real("tap Control_L+t");
  await go(ui, path);
  return page(path);
}
