// Every Settings page in a real window, light and dark: its rows' pictures drawn at the Mac's size and nothing wider than the page. Then
// the command bar on a page without an icon, and a Boost's editor with its code.
import { readFileSync } from "node:fs";
import { go, page, pages, picture, sleep, start, test, until } from "./browser.mjs";

pages["/plain"] = `<title>Plain</title><meta name="color-scheme" content="light dark"><link rel=icon href="data:,"><h1>Plain</h1>`;
const ids = readFileSync("/src/Packages/CraCore/Sources/CraCore/DesktopSettings.swift", "utf8").match(/enum Page: [^{]*\{\s*case ([^\n]+)/)[1].split(",").map((id) => id.trim().split(" ")[0]);

test("looks_test", async () => {
  const ui = await start("--window-size=1220,780", "--window-position=5,5");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/plain");
  await page("/plain");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  for (const scheme of ["light", "dark"]) {
    await send({ do: "perform", title: scheme === "dark" ? "appearanceDark" : "appearanceLight" });
    await until(`the window is ${scheme}`, () => ui.eval(`matchMedia("(prefers-color-scheme: ${scheme})").matches`));
    let drawn = 0;
    for (const id of ids) {
      if (!(await send({ do: "openSettings", title: id }).then(() => true, () => false))) continue;
      await sleep(350);
      const told = await ui.eval(`(() => {
        const box = document.querySelector("[aria-label=Settings]"), body = box?.querySelector(".body");
        if (!body) return { none: true };
        const art = [...box.querySelectorAll("[data-row] > .framed, [data-row] .framed")].map((e) => [e.offsetWidth, e.offsetHeight].join("x"));
        return { art, wide: body.scrollWidth - body.clientWidth, high: body.scrollHeight, seen: body.clientHeight };
      })()`);
      if (told.none) { console.log(`${id}: no page of its own`); continue; }
      drawn += told.art.length;
      if (told.wide > 0) throw new Error(`${id} is ${told.wide} wider than its page`);
      if (new Set(told.art).size > 1) throw new Error(`${id}'s pictures aren't of one size: ${told.art}`);
      picture(`${scheme}-${id}`);
      for (let at = told.seen - 60, n = 2; at + 60 < told.high && n < 8; at += told.seen - 60, n++) {
        await ui.eval(`document.querySelector("[aria-label=Settings] .body").scrollTop = ${at}`);
        await sleep(150);
        picture(`${scheme}-${id}-${n}`);
      }
    }
    if (drawn < 40) throw new Error(`only ${drawn} settings have their picture`);
    console.log(`ok: ${drawn} pictures in ${scheme}`);
    await send({ do: "closeSettings" });
    await until("Settings closes", () => ui.eval(`!document.querySelector("[aria-label=Settings]")`));

    await ui.key("t", 84, { ctrl: true });
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: "plain" });
    await until("a page without an icon has a globe, on no tile", () => ui.eval(`[...document.querySelectorAll("#suggestions .tile")].some((e) => e.querySelector("svg") && !e.querySelector("img"))`));
    await sleep(300);
    picture(`${scheme}-command-bar`);
    await ui.key("Escape", 27);
    await until("the bar goes", () => ui.eval(`!document.querySelector(".bar input")`));

    await send({ do: "perform", title: "newBoost" });
    const panel = `document.querySelector(".place [role=dialog]")`;
    await until("a Boost's editor", () => ui.eval(`!!${panel}?.querySelector("[aria-label=Size]")`));
    await sleep(500);
    picture(`${scheme}-boost`);
    await ui.eval(`[...${panel}.querySelectorAll("button")].find((b) => b.textContent.trim() === "Code").click()`);
    await until("its code", () => ui.eval(`!!${panel}.querySelector("[role=textbox]")`));
    await ui.eval(`${panel}.querySelector("[role=textbox]").focus()`);
    await ui.send("Input.insertText", { text: "/* Titles */\nh1 {\n  color: #e0457b;\n  background: rgb(255 214 10 / 0.4);\n  margin: 12px auto;\n}\nh1 { bor" });
    await until("with its colours, swatches and suggestions", () => ui.eval(`!!${panel}.querySelector(".cm-lineNumbers") && !!document.querySelector("[role=listbox]")`));
    await sleep(300);
    picture(`${scheme}-boost-code`);
    await ui.key("Escape", 27);
    await ui.eval(`${panel}.querySelector(".back").click()`);
    await until("back from its code", () => ui.eval(`!!${panel}.querySelector("[aria-label=Done]")`));
    await ui.eval(`${panel}.querySelector("[aria-label=Done]").click()`);
    await until("the editor closes", () => ui.eval(`!${panel}`));
  }
});
