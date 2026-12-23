// The surfaces drawn as the Mac's, measured in a real window in light and in dark: the + menu, a message, a tab's menu with
// its keys, the command bar and Settings' big keys.
import { go, pages, picture, sleep, start, test, until } from "./browser.mjs";

pages["/one"] = `<title>One</title><meta name="color-scheme" content="light dark"><h1>One</h1>`;
pages["/two"] = `<title>Two</title><meta name="color-scheme" content="light dark"><h1>Two</h1>`;

test("surfaces_test", async () => {
  const ui = await start();
  for (const path of ["/one", "/two"]) { await ui.key("t", 84, { ctrl: true }); await go(ui, path); }
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const size = (what) => ui.eval(`(() => { const e = document.querySelector(${JSON.stringify(what)}); return e ? [e.offsetWidth, e.offsetHeight].join("x") : ""; })()`);

  for (const scheme of ["light", "dark"]) {
    await send({ do: "perform", title: scheme === "dark" ? "appearanceDark" : "appearanceLight" });
    await until(`the sidebar is ${scheme}`, () => ui.eval(`matchMedia("(prefers-color-scheme: ${scheme})").matches`));
    await sleep(400);
    await send({ do: "perform", title: "copyURL" });
    await until("the message is a pill 42 high", async () => /x42$/.test(await size("output .pill")));
    await sleep(700);
    picture(`${scheme}-message`);
    await ui.click("aside .add");
    await until("the + menu has the Mac's height, and its names clear of their keys", () => ui.eval(`document.querySelector(".menu.create")?.offsetHeight === 296 && [...document.querySelectorAll(".menu.create kbd")].every((k) => k.offsetLeft - k.previousElementSibling.offsetLeft - k.previousElementSibling.offsetWidth >= 10 && k.offsetLeft + k.offsetWidth < k.parentElement.offsetWidth)`));
    await sleep(400);
    picture(`${scheme}-create`);
    await ui.key("Escape", 27);
    await until("and goes", async () => (await size(".menu.create")) === "");
    await ui.click("nav [aria-current=page]", "right");
    await until("a tab's menu has the keys of its commands", () => ui.eval(`[...document.querySelectorAll(".menu .keys")].some((k) => k.textContent === "Ctrl+W")`));
    await sleep(300);
    if (!(await size(".menu"))) throw new Error("the menu stays");
    picture(`${scheme}-tab-menu`);
    await ui.key("Escape", 27);
    await ui.key("t", 84, { ctrl: true });
    await until("the bar opens", () => ui.eval(`!!document.querySelector("[role=combobox], .bar input")`));
    await send({ do: "barQuery", title: "pin" });
    await until("a command has its keys", () => ui.eval(`[...document.querySelectorAll("#suggestions .end")].some((e) => e.textContent.trim() === "Ctrl+D")`));
    await sleep(400);
    picture(`${scheme}-commands`);
    await ui.key("Escape", 27);
    await send({ do: "openSettings", title: "shortcuts" });
    await until("Settings has its big keys, 64 high", async () => /x64$/.test(await size(".cap")));
    await sleep(400);
    picture(`${scheme}-shortcuts`);
    await send({ do: "closeSettings" });
  }
});
