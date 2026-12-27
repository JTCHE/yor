// Change Space Icon… in the real browser: an emoji, a symbol found by its word, a picture from a file, each still there after a
// restart; and icons of the Mac's in a sidebar it wrote.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { out, picture, quit, sleep, start, test, until } from "./browser.mjs";

const file = `${out}/data/sidebar.json`, saved = () => JSON.parse(readFileSync(file)).spaces[0];

test("icon_test", async () => {
  let ui = await start();
  const open = async (dock = false) => {
    await ui.click(dock ? "footer .space" : "h1", "right");
    await until("the menu has it", () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === "Change Space Icon…"); b?.click(); return !!b; })()`));
    await until("the picker opens", () => ui.eval(`!!document.querySelector("[aria-label='Space icon']")`));
  };
  const tab = (name) => ui.eval(`[...document.querySelectorAll("[aria-label='Space icon'] [role=radio]")].find((e) => e.textContent === "${name}").click()`);
  // It stays open after a pick, to try another; Esc clears a search first, then closes it.
  const shut = async () => {
    await sleep(400);
    if (!(await ui.eval(`!!document.querySelector("[aria-label='Space icon']")`))) throw new Error("a pick closed the picker");
    await until("Escape closes it", async () => { await ui.key("Escape", 27); await sleep(300); return !(await ui.eval(`!!document.querySelector("[aria-label='Space icon']")`)); });
  };
  await open();
  await sleep(400);
  picture("emoji");
  await until("its arrow is under the icon", () => ui.eval(`(() => { const p = document.querySelector("[aria-label='Space icon']").getBoundingClientRect(), i = document.querySelector("h1 .emoji").getBoundingClientRect(); return p.width === 272 && p.height === 272 && p.y >= i.bottom; })()`));
  await ui.send("Input.insertText", { text: "rocket" });
  await until("a search has it first, then who flies one", () => ui.eval(`(() => { const all = [...document.querySelectorAll("[aria-label='Space icon'] .grid button")].map((e) => e.textContent.trim()); return all[0] === "🚀" && all.length < 9; })()`));
  await ui.click("[aria-label='Space icon'] .grid button");
  await shut();
  await until("the space has it", () => ui.eval(`document.querySelector("h1 .emoji").textContent === "🚀"`));

  await open(true);
  await tab("Icon");
  await sleep(500);
  picture("symbols");
  const loose = await ui.eval(`(() => { const p = document.querySelector("[aria-label='Space icon']").getBoundingClientRect(); return [...document.querySelectorAll("[aria-label='Space icon'] :is(button, label, input, .scope, .scope svg)")].filter((e) => { const r = e.getBoundingClientRect(); return r.width && (r.x < p.x || r.right > p.right); }).map((e) => e.outerHTML.slice(0, 80)).slice(0, 5).join(" ; "); })()`);
  if (loose) throw new Error(`hangs out of the picker: ${loose}`);
  await ui.eval(`document.querySelector("[aria-label='Search icons']").focus()`);
  await ui.send("Input.insertText", { text: "bicycle" });
  await sleep(300);
  await ui.key("Enter", 13);
  await until("Return picks the first and closes it", async () => !(await ui.eval(`!!document.querySelector("[aria-label='Space icon']")`)));
  await until("a symbol is drawn", () => ui.eval(`!!document.querySelector("h1 .emoji svg path") && !!document.querySelector("footer .space svg path")`));
  await until("and kept by the Mac's name", () => saved().symbol === "bicycle" && !saved().emoji);
  picture("symbol");

  // A picture: one colour, so in the theme's ink.
  await open();
  await tab("Image");
  await sleep(300);
  picture("image-tab");
  await ui.eval(`(() => {
    const data = new DataTransfer();
    data.items.add(new File(['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><circle cx="5" cy="5" r="4" fill="#111"/></svg>'], "dot.svg", { type: "image/svg+xml" }));
    document.querySelector("[aria-label='Space icon'] .drop").dispatchEvent(new DragEvent("drop", { bubbles: true, cancelable: true, dataTransfer: data }));
  })()`);
  await until("a picture closes it", async () => !(await ui.eval(`!!document.querySelector("[aria-label='Space icon']")`)));
  await until("the picture is there, tinted", () => ui.eval(`!!document.querySelector("h1 .emoji i.tinted")`));
  await until("and kept", () => saved().iconImage?.startsWith("iVBORw0KGgo") && saved().iconImageTinted === true && !saved().symbol);
  await open();
  await sleep(300);
  picture("image-chosen");
  await until("nothing to switch there", () => ui.eval(`!document.querySelector("[aria-label='Space icon'] input[type=checkbox]") && !!document.querySelector("h1 .emoji i.tinted")`));
  // One of several colours keeps them while its space is open.
  await ui.eval(`(() => {
    const data = new DataTransfer();
    data.items.add(new File(['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><path d="M0 0h5v10H0z" fill="#d80027"/><path d="M5 0h5v10H5z" fill="#fff"/></svg>'], "flag.svg", { type: "image/svg+xml" }));
    document.querySelector("[aria-label='Space icon'] .drop").dispatchEvent(new DragEvent("drop", { bubbles: true, cancelable: true, dataTransfer: data }));
  })()`);
  await until("a flag keeps its colours while its space is open", () => ui.eval(`(() => { const at = document.querySelector("footer .space i"); return !!at && at.matches(".two:not(.shut)") && getComputedStyle(at).getPropertyValue("--shades").startsWith("url(") && !document.querySelector("h1 .emoji i.tinted"); })()`));
  await sleep(700);
  await quit();

  // As a Mac left it: a symbol this computer has no such drawing of.
  const all = JSON.parse(readFileSync(file));
  delete all.spaces[0].iconImage;
  all.spaces[0].symbol = "folder.fill.badge.gearshape";
  // A folder with one of its tabs open, as sidebar.json has them.
  const at = "2026-12-22T04:26:21Z", pinned = all.items.find((i) => i.id === all.spaces[0].pinnedContainerID);
  const [folder, ...tabs] = [0, 1, 2].map((n) => `F01DE000-0000-4000-8000-00000000000${n}`);
  pinned.children.push(folder);
  all.items.push({ id: folder, createdAt: at, isUnread: false, parentID: pinned.id, title: "Work", data: { folder: {} }, children: tabs },
    ...tabs.map((id, n) => ({ id, createdAt: at, isUnread: false, parentID: folder, title: `Page ${n + 1}`, data: { tab: { _0: { savedURL: "about:blank", url: "about:blank", savedTitle: "" } } }, children: [] })));
  writeFileSync(file, JSON.stringify(all));
  ui = await start();
  await until("one of the Mac's own is drawn by what comes close", () => ui.eval(`!!document.querySelector("h1 .emoji svg path")`));
  picture("near");

  const glyph = () => ui.eval(`JSON.stringify((() => { const q = (s) => document.querySelector("nav .folder " + s), r = q(".front")?.getBoundingClientRect(), f = q(".folder")?.getBoundingClientRect() ?? document.querySelector("nav .row.folder span.folder").getBoundingClientRect(); return { open: !!document.querySelector("nav span.folder.open"), dots: !!q(".dots"), right: r.right - f.x, top: r.y - f.y, rows: [...document.querySelectorAll("nav .title")].map((e) => e.textContent) }; })())`).then(JSON.parse);
  const shown = (what, check) => until(what, async () => { const g = await glyph(); return check(g) ? true : (shown.last = g, false); });
  await shown("the folder is there, shut", (g) => !g.open && g.rows.includes("Work") && !g.rows.includes("Page 1") && Math.abs(g.right - 16) < 0.1);
  await ui.click("nav .row.folder");
  await shown("a click turns it open", (g) => g.open && g.rows.includes("Page 2") && g.right > 18.5 && g.right < 19.7);
  picture("folder-open");
  await ui.eval(`[...document.querySelectorAll("nav .row .open")].find((e) => e.textContent.includes("Page 2")).click()`);
  await sleep(300);
  await ui.click("nav .row.folder");
  await shown("shut, it keeps the open tab in sight, with three dots", (g) => !g.open && g.dots && g.rows.includes("Page 2") && !g.rows.includes("Page 1"));
  await sleep(400);
  picture("folder-peeked");
  const pick = async (title, then) => {
    await ui.click("nav .row.folder", "right");
    await until(`the menu has ${title}`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === "${title}"); b?.click(); return !!b; })()`));
    await then?.();
  };
  await pick("Change Icon…", async () => {
    await until("the folder's picker opens", () => ui.eval(`!!document.querySelector("[aria-label='Space icon'] [aria-label=Lightning]")`));
    await sleep(300);
    picture("folder-picker");
    await ui.click("[aria-label='Space icon'] [aria-label=Lightning]");
  });
  const kept = () => JSON.parse(readFileSync(file)).items.find((i) => i.id === folder);
  await until("the folder has the Mac's own name for it", () => kept().folderSymbol === "bolt");
  await until("on its front", () => ui.eval(`!!document.querySelector("nav .folder .front .mark path")`));
  picture("folder-icon");
  // A tab's own: a symbol, kept as a picture in the Mac's folder, and back to the site's.
  const tabMenu = async (title) => {
    await ui.click("nav .row:not(.folder) .open", "right");
    await until(`a tab's menu has ${title}`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === "${title}"); b?.click(); return !!b; })()`));
  };
  await tabMenu("Change Icon…");
  await until("its picker opens", () => ui.eval(`!!document.querySelector("[aria-label='Space icon']")`));
  await tab("Icon");
  await until("with the symbols", () => ui.eval(`(() => { const b = document.querySelector("[aria-label='Space icon'] [aria-label='star.fill']"); b?.click(); return !!b; })()`));
  await until("the tab shows it", () => ui.eval(`!!document.querySelector("nav .row:not(.folder) img.inked")`));
  const iconOf = () => JSON.parse(readFileSync(file)).items.map((i) => i.data.tab?._0.customIconKey).find(Boolean);
  await until("under the Mac's kind of key", () => iconOf()?.startsWith("custom-symbol-") && existsSync(`${out}/data/Favicons/${iconOf()}.png`));
  picture("tab-icon");
  const old = iconOf();
  await tabMenu("Use Site Icon");
  await until("and goes back, its picture gone", () => !iconOf() && !existsSync(`${out}/data/Favicons/${old}.png`));
  await quit();
  if (saved().symbol !== "folder.fill.badge.gearshape") throw new Error("and its name was lost");
});
