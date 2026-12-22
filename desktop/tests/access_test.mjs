// What a screen reader is told (Chromium's own tree of the interface), and fingers on the sidebar.
import { out, pages, picture, quit, site, sleep, start, test, until } from "./browser.mjs";

const controls = new Set(["button", "link", "textbox", "searchbox", "combobox", "ComboBoxGrouping", "menuitem", "menuitemcheckbox", "tab", "radio", "checkbox", "switch", "slider", "listbox", "option", "dialog", "alertdialog", "image", "img", "ColorWell", "PopUpButton"]);

test("access_test", async () => {
  const ui = await start();
  const tell = (command) => ui.eval(`window.chrome.send("cra", [${JSON.stringify(JSON.stringify(command))}])`);
  await ui.send("Accessibility.enable");
  /** Every control has a name. */
  const named = async (where) => {
    await sleep(500);
    const { nodes } = await ui.send("Accessibility.getFullAXTree"), bare = nodes.filter((n) => !n.ignored && controls.has(n.role?.value) && !n.name?.value?.trim());
    const html = [];
    for (const n of bare.slice(0, 12)) {
      const { object } = await ui.send("DOM.resolveNode", { backendNodeId: n.backendDOMNodeId });
      html.push(`${n.role.value}: ${(await ui.send("Runtime.callFunctionOn", { objectId: object.objectId, functionDeclaration: "function () { return (this.outerHTML ?? this.textContent).slice(0, 160); }", returnByValue: true })).result.value}`);
    }
    if (bare.length) console.log(`NAMELESS in ${where}: ${bare.length}\n  ${html.join("\n  ")}`);
    else console.log(`ok: ${where}: all of ${nodes.filter((n) => controls.has(n.role?.value)).length} controls have a name`);
    return bare.length;
  };
  pages["/a"] = "<title>First</title>a";
  pages["/b"] = "<title>Second</title>b";
  let bare = await named("the command bar");
  await tell({ do: "barClose" });
  for (const p of ["/a", "/b"]) await tell({ do: "openTab", url: site + p });
  await until("two tabs", () => ui.eval(`document.querySelectorAll("nav .row").length >= 2`));
  bare += await named("the window");
  for (const page of ["sync", "general", "profiles", "sidebar", "appIcon", "commandBar", "shortcuts", "about", "privacy"]) { await tell({ do: "openSettings", title: page }); bare += await named(`Settings, ${page}`); }
  await tell({ do: "closeSettings" });
  await tell({ do: "perform", title: "openLibrary" });
  for (const page of ["spaces", "easels", "archive", "downloads", "media", "boosts"]) { await tell({ do: "library", title: "show", url: page }); bare += await named(`the Library, ${page}`); }
  await tell({ do: "library", title: "leave" });
  for (const id of ["editTheme", "newSpace", "shareCra", "essentialShortcuts", "newEasel"]) { await tell({ do: "perform", title: id }); bare += await named(id); await ui.key("Escape", 27); await tell({ do: "shareCra" }); await tell({ do: "essentials" }); await sleep(200); }
  if (bare) throw new Error(`${bare} controls without a name`);

  // The words of a toast are in a place that was there before them.
  await tell({ do: "perform", title: "copyURL" });
  await until("a toast is said", () => ui.eval(`document.querySelector("[role=status].said").textContent.length > 3`));

  // Fingers: Chromium's own long press gives a row its menu.
  const middle = (selector) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return { x: Math.round(r.x + r.width / 2), y: Math.round(r.y + r.height / 2) }; })()`);
  const touch = (type, at) => ui.send("Input.dispatchTouchEvent", { type, touchPoints: at ? [at] : [] });
  const swipe = async (from, dx, dy) => {
    await touch("touchStart", from);
    for (let i = 1; i <= 12; i++) { await touch("touchMove", { x: from.x + (dx * i) / 12, y: from.y + (dy * i) / 12 }); await sleep(12); }
    await touch("touchEnd");
  };
  await tell({ do: "createSpace", title: "Second", emoji: "🌊" });
  const name = () => ui.eval(`document.querySelector("section:not([inert]) h1")?.textContent.trim() ?? ""`);
  await until("a second space", async () => (await name()).includes("Second"));
  await sleep(800);
  await swipe(await middle("section:not([inert])"), 220, 0);
  await until("a finger across the sidebar goes to the space before", async () => !(await name()).includes("Second"));
  await sleep(600);
  const row = await middle("section:not([inert]) nav .row");
  ui.send("Input.synthesizeTapGesture", { ...row, duration: 900, gestureSourceType: "touch" });
  await sleep(1500);
  await sleep(500);
  await until("a finger held on a tab has its menu", () => ui.eval(`document.querySelectorAll(".menu [role=menuitem]").length > 5`));
  picture("menu");
  await ui.key("Escape", 27);
  await until("closed", () => ui.eval(`!document.querySelector(".menu")`));
  const titles = () => ui.eval(`[...document.querySelectorAll("section:not([inert]) nav .row .title")].map((e) => e.textContent)`);
  const before = await titles();
  await touch("touchStart", row);
  await sleep(700);
  for (let i = 1; i <= 4; i++) { await touch("touchMove", { x: row.x, y: row.y + 8 * i }); await sleep(20); }
  await sleep(500);
  // The favorites' place has opened over the list: under the second row, as it is now.
  const under = await ui.eval(`(() => { const r = document.querySelectorAll("section:not([inert]) nav .row")[1].getBoundingClientRect(); return Math.round(r.y + r.height * 0.9); })()`);
  await touch("touchMove", { x: row.x, y: under - 2 });
  await touch("touchMove", { x: row.x, y: under });
  await sleep(200);
  picture("dragged");
  await touch("touchEnd");
  await until("a finger takes a tab along", async () => { const now = await titles(); return now.length === before.length && now[0] === before[1] && now.includes(before[0]); });

  // Less motion: nothing slides or turns but what is under way.
  await ui.send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-reduced-motion", value: "reduce" }] });
  await tell({ do: "perform", title: "openLibrary" });
  await until("less motion: nothing moves", () => ui.eval(`!!document.querySelector("aside[aria-label=Library]") && document.getAnimations().filter((a) => !(a.effect.target.matches?.(".spinner"))).length === 0`));
  await quit();
});
