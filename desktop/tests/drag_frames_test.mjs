// A drag through 300 tabs with a real pointer stays smooth: the time between the interface's frames, under Arc's line, with the gap of
// "Open folders on cards", and over the page.
import { go, page, pages, quit, real, sleep, start, test, until } from "./browser.mjs";

pages["/Page"] = `<title>Page</title><body style="background:#cde"><h1>Page</h1>`;
await test("drag_frames_test", async () => {
  const ui = await start("--window-size=1000,700");
  const send = (c) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(c))}); 1`);
  await ui.key("t", 84, { ctrl: true }); await go(ui, "/Page"); await page("/Page");
  const list = await until("the list", () => ui.eval(`document.querySelector("section:not([inert]) nav [data-row]")?.dataset.list`));
  for (let i = 0; i < 300; i++) await send({ do: "dropLink", id: list, n: i, url: `https://tab${i}.example/`, name: `Tab ${i}` });
  await until("300 tabs", () => ui.eval(`document.querySelectorAll("section:not([inert]) nav [data-row]").length > 299`));
  await sleep(1500);
  await ui.eval(`(() => {
    window.on = (e, x, y) => { const r = e.getBoundingClientRect(); return Math.round(screenX + r.x + r.width * x) + " " + Math.round(screenY + r.y + r.height * y); };
    window.frames = []; let last;
    window.films = (on) => { cancelAnimationFrame(window.id); last = undefined; if (!on) return; frames = []; const each = (t) => { if (last) frames.push(t - last); last = t; window.id = requestAnimationFrame(each); }; window.id = requestAnimationFrame(each); };
    window.said = () => { films(false); const all = [...frames].sort((a, b) => a - b), at = (p) => Math.round(10 * all[Math.min(all.length - 1, Math.floor(all.length * p))]) / 10; return { frames: all.length, median: at(0.5), p95: at(0.95), p99: at(0.99), worst: at(1), over33: all.filter((t) => t > 33.4).length }; };
    return 1; })()`);
  const spot = (y) => ui.eval(`(() => { const r = document.querySelector("section:not([inert]) nav").getBoundingClientRect(); return Math.round(screenX + 90) + " " + Math.round(screenY + r.y + r.height * ${y}); })()`);
  const say = (what, r) => { console.log(`${what}: ${JSON.stringify(r)}`); if (r.median > 34) throw new Error(`${what}: ${r.median} ms a frame`); };
  const down = await spot(0.8), up = await spot(0.2), mid = await spot(0.5);
  // With nothing dragged, for what the machine itself does.
  await ui.eval(`films(true); 1`); await real(`glide ${mid} ${up} 200 8`); await real(`glide ${up} ${mid} 200 8`); say("no drag", await ui.eval(`said()`));
  for (const cards of [false, true]) {
    if (cards) { await send({ do: "setSetting", title: "folderCards", url: "on" }); await sleep(800); }
    const [x, y] = mid.split(" ").map(Number);
    await real(`press ${mid}`); await real(`glide ${mid} ${x + 4} ${y + 8} 4 16`);
    await until("it is lifted", () => ui.eval(`!!document.querySelector(".row.dragged") || !!document.querySelector("nav.gaps")`));
    await ui.eval(`films(true); 1`);
    let from = `${x + 4} ${y + 8}`;
    for (const to of [down, up, down, up]) { await real(`glide ${from} ${to} 250 8`); from = to; }
    say(cards ? "the gap, 300 tabs" : "the line, 300 tabs", await ui.eval(`said()`));
    if (!cards) {
      const [a, b] = await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [0.95, 0.5].map((x) => Math.round(screenX + r.x + r.width * x) + " " + Math.round(screenY + r.y + r.height / 2)); })()`);
      await real(`glide ${from} ${b} 60 8`); await ui.eval(`films(true); 1`);
      for (const [p, q] of [[b, a], [a, b], [b, a], [a, b]]) await real(`glide ${p} ${q} 120 8`);
      say("over the page", await ui.eval(`said()`)); from = b;
    }
    await real("tap Escape"); await real(`release ${from}`); await sleep(600);
  }
  await quit();
});
