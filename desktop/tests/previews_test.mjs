// The card beside a favorite in the real browser: a calendar's day read on a hidden page with the person's cookies, its event
// opened in the favorite, its menu, and the browser gone well while a page is read. The calendar is this test's own.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { createServer } from "node:https";
import { list, out, picture, quit, sleep, start, test, until } from "./browser.mjs";


execFileSync("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=calendar.google.com", "-keyout", `${out}/key.pem`, "-out", `${out}/cert.pem`], { stdio: "ignore" });
let cookie = "", reads = 0, slow = false;
const at = (minutes) => new Date(Date.now() + minutes * 60000).toISOString().replace(/\.\d+Z/, "Z");
const event = { summary: "Stand-up", htmlLink: "https://calendar.google.com/calendar/event?eid=1", hangoutLink: "https://calendar.google.com/call", start: { dateTime: at(-1) }, end: { dateTime: at(30) } };
const server = createServer({ key: readFileSync(`${out}/key.pem`), cert: readFileSync(`${out}/cert.pem`) }, (request, response) => {
  response.setHeader("Content-Type", "text/html");
  if (!request.url.endsWith("/embed")) {
    response.setHeader("Set-Cookie", "who=me; Secure; SameSite=Strict; HttpOnly; Path=/; Max-Age=3600");
    return response.end(`<title>Calendar ${request.url}</title>`);
  }
  reads++;
  cookie = request.headers.cookie ?? "";
  if (slow) return response.write("<title>Never ends</title>");
  response.end(`<title>Embed</title><script>window.gapi = { client: { request: () => Promise.resolve({ result: { items: [${JSON.stringify(event)}] } }) } };</script>`);
});

test("previews_test", async () => {
  await new Promise((ready) => server.listen(0, "127.0.0.1", ready));
  const flags = [`--host-resolver-rules=MAP calendar.google.com 127.0.0.1:${server.address().port}`, "--ignore-certificate-errors"];
  let ui = await start(...flags);
  const tile = ".favorites button[data-tile]";
  await until("a new tab", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "https://calendar.google.com/calendar/u/0/r" });
  await sleep(300);
  await ui.key("Enter", 13);
  await until("the calendar opens", () => ui.eval(`!!document.querySelector("nav .row.selected .title")?.textContent.includes("Calendar")`));
  await ui.click("nav .row.selected", "right");
  await until("its menu makes it a favorite", () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === "Add to Favorites"); b?.click(); return !!b; })()`));
  await until("it counts to its meeting", () => ui.eval(`document.querySelector("${tile} small")?.textContent === "Now"`));
  if (cookie !== "who=me") throw new Error(`read as the person: ${cookie}`);
  await until("and the meeting shows", () => ui.eval(`!!document.querySelector(".sitePreview.meeting")?.textContent.includes("Stand-up")`));
  picture("meeting");
  await until("the hidden page is gone", async () => !(await list()).some((t) => t.url.includes("/embed")));
  await ui.eval(`document.querySelector(".sitePreview .dismiss").click()`);

  // Another tab, then the pointer on the favorite.
  await ui.key("t", 84, { ctrl: true });
  await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "https://calendar.google.com/other" });
  await sleep(300);
  await ui.key("Enter", 13);
  await until("another tab opens", () => ui.eval(`!document.querySelector("${tile}.selected") && !document.querySelector(".bar input")`));
  const spot = await ui.eval(`(() => { const r = document.querySelector("${tile}").getBoundingClientRect(); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; })()`);
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", x: spot.x, y: spot.y + 200 });
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...spot });
  await until("its day shows beside it", () => ui.eval(`!!document.querySelector(".sitePreview.day .event")?.textContent.includes("Stand-up")`));
  await sleep(300);
  picture("day");
  await ui.click(".sitePreview .event .whole");
  await until("the event opens in the favorite", () => ui.eval(`!!document.querySelector("${tile}.selected") && !document.querySelector(".sitePreview")`));

  // Quit while a page is being read.
  slow = true;
  const before = reads;
  await ui.click(tile, "right");
  await until("Live Calendar ▸ Refresh", () => ui.eval(`(() => { const of = (name) => [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim().startsWith(name)); const r = of("Refresh"); if (r) { r.click(); return true; } of("Live Calendar")?.click(); return false; })()`));
  await until("it is being read", () => reads > before);
  await quit();
});
