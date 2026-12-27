// The sidebar's rows dragged with a real pointer [SidebarListDrop]: the line that slides from place to place, the rows that slide
// home, two tabs rested on each other, the places to pin and to add to the favorites, the next space, a drag taken back.
import { filmed as film, go, page, pages, picture, quit, real, sleep, start, test, titles, until } from "./browser.mjs";

const names = ["One", "Two", "Three", "Four", "Five"], more = ["Six", "Seven"];
for (const name of [...names, ...more]) pages[`/${name}`] = `<title>${name}</title><body style="background:#cde"><h1>${name}</h1>`;

await test("drags_test", async () => {
  const ui = await start("--window-size=1000,700");
  for (const name of names) { await ui.key("t", 84, { ctrl: true }); await go(ui, `/${name}`); await page(`/${name}`); }
  await until("five tabs", async () => { const all = await titles(ui); return names.every((n) => all.includes(n)); });
  await ui.eval(`(() => {
    window.rowOf = (t) => [...document.querySelectorAll("section:not([inert]) nav [data-row]")].find((e) => [...e.querySelectorAll(".title")].some((x) => x.textContent === t));
    window.on = (e, x, y) => { const r = e.getBoundingClientRect(); return Math.round(screenX + r.x + r.width * x) + " " + Math.round(screenY + r.y + r.height * y); };
    window.line = () => { const e = document.querySelector("section:not([inert]) .insertion"); if (!e?.classList.contains("shown")) return null; const r = e.getBoundingClientRect(); return Math.round(r.y + r.height / 2); };
    return 1;
  })()`);
  const at = (title, y = 0.5, x = 0.4) => ui.eval(`on(rowOf("${title}"), ${x}, ${y})`), listed = async () => (await titles(ui)).filter((t) => names.includes(t)).join(" ");
  const line = () => ui.eval("line()"), edge = (title, side) => ui.eval(`Math.round(rowOf("${title}").getBoundingClientRect().${side})`);
  const near = (a, b) => a !== null && Math.abs(a - b) <= 3;
  const glide = async (to, steps = 24, ms = 8, from = here) => { here = to; await real(`glide ${from} ${to} ${steps} ${ms}`); };
  let here = "";
  const lift = async (title, x = 0.4) => { here = await at(title, 0.5, x); await real(`press ${here}`); const [a, b] = here.split(" ").map(Number); await glide(`${a + 4} ${b + 8}`, 4, 16); await until(`${title} is lifted`, () => ui.eval(`!!document.querySelector(".row.dragged, .tile.dragged")`)); await sleep(300); };
  const drop = async () => { await real(`release ${here}`); await until("the drag is over", () => ui.eval(`!document.querySelector(".carrying")`)); };
  const box = await ui.eval(`[screenX, screenY, 560, innerHeight]`);
  const first = (await listed()).split(" ");
  await sleep(400);

  await film("line", box, async () => {
    await lift(first[4]);
    await glide(await at(first[1], 0.1), 60);
    await until("a line above the second", async () => near(await line(), await edge(first[1], "top")));
    picture("line");
    await ui.eval(`(() => { window.ys = []; const each = () => { ys.push(line()); window.watching && requestAnimationFrame(each); }; window.watching = true; each(); return 1; })()`);
    await glide(await at(first[2], 0.1), 20);
    await until("and above the third", async () => near(await line(), await edge(first[2], "top")));
    await sleep(300);
    const [a, b] = [await edge(first[1], "top"), await edge(first[2], "top")], between = await ui.eval(`(() => { watching = false; return ys.filter((y) => y > ${a} + 4 && y < ${b} - 4).length; })()`);
    if (!between) throw new Error("the line jumped");
    console.log(`ok: it slides there (${between} frames on the way)`);
    await glide(await at(first[4], 0.3));
    await until("no line on itself", async () => (await line()) === null);
    await glide(await at(first[1], 0.1));
    await until("and the line again", async () => near(await line(), await edge(first[1], "top")));
    await ui.eval(`(() => { window.slid = []; const each = () => { slid.push(["${first[0]}", "${first[4]}"].map((t) => rowOf(t)?.getBoundingClientRect()).map((r) => r && [Math.round(r.y), Math.round(r.height)])); window.watching && requestAnimationFrame(each); }; window.watching = true; each(); return 1; })()`);
    await drop();
    await until("the tab is there", async () => (await listed()) === [first[0], first[4], ...first.slice(1, 4)].join(" "));
    await sleep(400);
  });
  const slid = await ui.eval(`(() => { watching = false; return slid; })()`), ys = new Set(slid.map((s) => s[0]?.[0])), sizes = new Set(slid.flat().map((s) => s?.[1]));
  if (ys.size < 4 || sizes.size !== 1) throw new Error(`rows: ${[...ys]} high ${[...sizes]}`);
  console.log(`ok: the rows slide to their places (${ys.size} places), never squashed`);

  // A drag taken back.
  const was = await listed();
  await lift(first[0]);
  await glide(await at(first[3], 0.9), 40);
  await until("a line below", async () => (await line()) !== null);
  await real("tap Escape");
  await until("Escape takes the line away", async () => (await line()) === null && await ui.eval(`!document.querySelector(".dim, .carrying")`));
  await real(`release ${here}`);
  if (await listed() !== was) throw new Error("Escape moved it");
  console.log("ok: and nothing moved");

  await film("split", box, async () => {
    await lift(first[0]);
    await glide(await at(first[2], 0.45, 0.75), 40);
    await until("rested on another's middle, a split of the two shows", () => ui.eval(`!!document.querySelector(".combine") && !document.querySelector(".combine").classList.contains("leading")`));
    await sleep(250); picture("split");
    await glide(await at(first[2], 0.45, 0.2), 30);
    await until("its place follows the side", () => ui.eval(`!!document.querySelector(".combine.leading")`));
    await sleep(250); picture("split-leading");
    await drop();
    await until("the split is made", () => ui.eval(`(() => { const r = rowOf("${first[2]}"); return r && r === rowOf("${first[0]}") && [...r.querySelectorAll(".title")].map((e) => e.textContent).join(" ") === "${first[0]} ${first[2]}"; })()`));
  });

  await film("pin", box, async () => {
    await lift(first[4]);
    const [x, y] = here.split(" ").map(Number);
    await glide(`${x + 6} ${y + 14}`, 6);
    const pin = await until("the empty pinned list has a place", () => ui.eval(`(() => { const e = document.querySelector("section:not([inert]) .toPin"); return e && on(e, 0.4, 0.5); })()`));
    await sleep(250);
    await glide(await ui.eval(`on(document.querySelector("section:not([inert]) .toPin"), 0.4, 0.5)`) ?? pin, 30);
    await until("which lights", () => ui.eval(`!!document.querySelector(".toPin.aimed")`));
    await sleep(200); picture("pin");
    await drop();
    await until("the tab is pinned", () => ui.eval(`rowOf("${first[4]}").compareDocumentPosition(document.querySelector("section:not([inert]) nav .line")) === 4`));
    // Pinned tabs leave the rows where they are, one under the other.
    await until("the rows stay together", () => ui.eval(`(() => { const nav = document.querySelector("section:not([inert]) nav"); return getComputedStyle(nav).display !== "grid" && getComputedStyle(nav.closest("section").querySelector("h1")).display !== "grid"; })()`));
    await sleep(300);
  });

  await film("favorite", box, async () => {
    await lift(first[1]);
    const card = await ui.eval(`(() => { const e = [...document.querySelectorAll("section:not([inert]) strong")].find((e) => e.textContent === "Drag to add Favorites"); return e && on(e, 0.4, 0.5); })()`);
    if (!card) throw new Error("no place among the favorites");
    await glide(card, 50);
    await sleep(400); picture("favorite");
    await drop();
    await until("a first favorite", () => ui.eval(`document.querySelectorAll("section:not([inert]) [data-tile]").length === 1`));
    await sleep(500);
    await lift(first[3]);
    await glide(await ui.eval(`on(document.querySelector("section:not([inert]) .toFavorites"), 0.4, 0.5)`), 50);
    await until("Add to Favorites opens under it", () => ui.eval(`(() => { const e = document.querySelector("section:not([inert]) .toFavorites.aimed"); return e && e.getBoundingClientRect().height > 30; })()`));
    await sleep(200); picture("strip");
    await drop();
    await until("a second favorite", () => ui.eval(`document.querySelectorAll("section:not([inert]) [data-tile]").length === 2`));
  });

  // The press opens it; over the page the one from before is back, and a room opens for it [PageSplitDrop].
  const send = (c) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(c))}); 1`), whole = await ui.eval(`[screenX, screenY, innerWidth, innerHeight]`);
  for (const name of more) { await ui.key("t", 84, { ctrl: true }); await go(ui, `/${name}`); await page(`/${name}`); }
  const left = more;
  await ui.eval(`rowOf("${left[0]}").querySelector(".open").click(); 1`);
  await sleep(500);
  await film("room", whole, async () => {
    await lift(left[1]);
    const [px, py, pw, ph] = await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [Math.round(screenX + r.x), Math.round(screenY + r.y), Math.round(r.width), Math.round(r.height)]; })()`);
    await glide(`${px + pw - 40} ${py + Math.round(ph / 2)}`, 90);
    await until("a room opens at the page's side", () => ui.eval(`!!document.querySelector(".region")`));
    await sleep(350); picture("room");
    // The page's hole in the interface goes with the page: at its new place at once, it showed nothing but black until the page came.
    await ui.eval(`(() => { const g = document.querySelector(".grounds .grounds"); window.holeSlid = 0; g.addEventListener("transitionend", (e) => { if (e.propertyName === "clip-path") holeSlid++; }); })()`);
    await glide(`${px + 50} ${py + Math.round(ph / 2)}`, 110);
    await until("the page's hole slides over with it", () => ui.eval("holeSlid > 0"));
    await sleep(350); picture("room-left");
    await glide(`${px + pw - 40} ${py + Math.round(ph / 2)}`, 110);
    await until("and again", () => ui.eval(`!!document.querySelector(".region")`));
    await drop();
    await until("two panes", () => ui.eval(`document.querySelectorAll(".pane").length === 2`));
    await sleep(400); picture("panes");
  });
  await send({ do: "perform", title: "separateFromSplit" });
  await sleep(500);

  // Held at the sidebar's side, the space beside comes.
  await send({ do: "createSpace", title: "Second", emoji: "🌊" });
  await until("a second space", () => ui.eval(`document.querySelectorAll(".dock .space").length === 2`));
  await ui.eval(`document.querySelectorAll(".dock .space")[0].click(); 1`);
  await sleep(700);
  const over = (await listed()).split(" ")[0];
  await film("next-space", box, async () => {
    await lift(over);
    await glide(await ui.eval(`(() => { const r = document.querySelector("section:not([inert]) nav").getBoundingClientRect(); return Math.round(screenX + r.right - 3) + " " + Math.round(screenY + r.y + 200); })()`), 40);
    await until("held at its side, the next space comes", () => ui.eval(`document.querySelector("section:not([inert]) nav").getAttribute("aria-label") === "Second"`));
    await sleep(500);
    await glide(await ui.eval(`(() => { const r = document.querySelector("section:not([inert]) nav").getBoundingClientRect(); return Math.round(screenX + 100) + " " + Math.round(screenY + r.y + 200); })()`), 20);
    await sleep(200); picture("next-space");
    await drop();
    await until("and takes it", async () => (await titles(ui)).includes(over));
  });

  // [SidebarDragGap] On cards the row leaves the list and a gap opens.
  await ui.eval(`document.querySelectorAll(".dock .space")[0].click(); 1`);
  await sleep(700);
  await send({ do: "setSetting", title: "folderCards", url: "on" });
  for (const name of ["One", "Two", "Three"]) { await ui.key("t", 84, { ctrl: true }); await go(ui, `/${name}`); await page(`/${name}`); }
  await sleep(800);
  const cards = (await titles(ui)).filter((t) => names.includes(t));
  await film("gap", box, async () => {
    await lift(cards[0]);
    await glide(await at(cards[2], 0.9), 60);
    await until("the rows make room", () => ui.eval(`!!document.querySelector("section:not([inert]) nav.gaps [data-row][style*=translate]") && [...document.querySelectorAll("section:not([inert]) nav [data-row]")].some((e) => e.style.visibility === "hidden") && !document.querySelector(".insertion.shown")`));
    await sleep(250); picture("gap");
    await drop();
    await until("and are as they were", () => ui.eval(`!document.querySelector("nav.gaps") && !document.querySelector("nav [data-row][style*=hidden]")`));
    await sleep(300); picture("gap-done");
  });

  // [SidebarSpring] A rest on a closed folder opens it; let go elsewhere it closes again, let go in it it stays open.
  await send({ do: "setSetting", title: "folderCards", url: "off" });
  await send({ do: "perform", title: "newFolder" });
  await until("a folder", () => ui.eval(`!!document.querySelector("section:not([inert]) .folder")`));
  await ui.key("Escape", 27);
  const folder = await ui.eval(`document.querySelector("section:not([inert]) .folder").dataset.row`), id = (title) => ui.eval(`rowOf("${title}").dataset.row`);
  const opened = () => ui.eval(`document.querySelector("section:not([inert]) .folder .open").ariaExpanded === "true"`), middle = () => ui.eval(`on(document.querySelector("section:not([inert]) .folder"), 0.4, 0.5)`);
  const [inFolder, taken] = (await titles(ui)).filter((t) => ["One", "Two", "Three"].includes(t));
  await send({ do: "moveItem", id: await id(inFolder), url: folder, n: 0 });
  await sleep(500);
  if (await opened()) await send({ do: "toggleFolder", id: folder });
  await until("closed", async () => !(await opened()));
  await sleep(500);
  await film("spring", box, async () => {
    await lift(taken);
    await glide(await middle(), 40);
    await until("it blinks", () => ui.eval(`!!document.querySelector(".folder.blinks")`));
    await until("and opens under the drag", opened);
    await sleep(300); picture("spring");
    await glide(await ui.eval(`(() => { const r = document.querySelector("section:not([inert]) nav").getBoundingClientRect(); return Math.round(screenX + 90) + " " + Math.round(screenY + r.bottom - 60); })()`), 30);
    await drop();
    await until("let go elsewhere, it closes again", async () => !(await opened()));
    await sleep(400);
    await lift(taken);
    await glide(await middle(), 40);
    await until("it opens again", opened);
    await drop();
    await sleep(500);
    if (!(await opened()) || !(await ui.eval(`!!rowOf("${taken}").closest("[data-in='${folder}']")`))) throw new Error("let go in it, it closed or lost the tab");
    console.log("ok: let go in it, it stays open with the tab");
  });
  await quit();
});
