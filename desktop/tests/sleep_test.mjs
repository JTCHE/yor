// Tabs put to sleep in the real browser, ten minutes going by in a second (CRA_SLEEP_SPEED): a page out of sight for long is let
// go and comes back when shown, one with text typed in it stays, and so does a site kept active.
import { writeFileSync } from "node:fs";
import { opened, go, out, page, pages, picture, quit, real, shown, sleep, start, test, until, settled } from "./browser.mjs";

process.env.CRA_SLEEP_SPEED = "600";
writeFileSync(`${out}/data/settings.json`, JSON.stringify({ ...settled, tabSleepAfter: "fifteenMinutes" }));
for (const name of ["Idle", "Frozen", "Form", "Notes"]) pages[`/${name.toLowerCase()}`] = `<title>${name}</title><h1>${name}</h1><textarea></textarea><script>window.kept = 0</script>`;

test("sleep_test", async () => {
  const ui = await start();
  // A page the tools look into stays awake: each is let go of before it is left.
  const open = async (path, then = async () => {}) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); const p = await page(path); await then(p); p.socket.close(); };
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`);
  const times = (path) => opened.filter((a) => a.endsWith(path)).length;

  await open("/idle", (p) => p.eval("window.kept = 1"));
  await open("/form", async (p) => { await p.click("textarea"); await p.send("Input.insertText", { text: "a letter" }); });
  await open("/frozen");
  await open("/notes");
  // As Chromium does with pages out of sight, beyond the last few used (#2674): one answers what it would lose all the same.
  const frozen = await page("/frozen");
  await frozen.send("Page.setWebLifecycleState", { state: "frozen" });
  frozen.socket.close();
  await sleep(6000);
  await row("Idle");
  await until("shown", async () => (await shown(ui)) === "Idle");
  await until("the idle page had gone, and is loaded again", async () => times("/idle") === 2);
  const idle = await page("/idle");
  await until("a new page", async () => (await idle.eval("window.kept")) === 0);
  idle.socket.close();
  await row("Frozen");
  await until("so had the frozen one", async () => times("/frozen") === 2);
  await row("Form");
  await until("the form is shown", async () => (await shown(ui)) === "Form");
  const form = await page("/form");
  await until("with its text", async () => (await form.eval(`document.querySelector("textarea").value`)) === "a letter");
  if (times("/form") !== 1) throw new Error("the form was loaded again");
  form.socket.close();

  await real("tap Control_L+comma");
  await until("Settings", () => ui.eval(`!!document.querySelector("[role=dialog][aria-label=Settings]")`));
  await ui.eval(`document.querySelector("[role=tab][aria-label=System]").click()`);
  await until("System", () => ui.eval(`[...document.querySelectorAll("nav button")].some((b) => b.textContent.includes("Environment"))`));
  await ui.eval(`[...document.querySelectorAll("nav button")].find((b) => b.textContent.includes("Environment")).click()`);
  await until("Memory", () => ui.eval(`!!document.querySelector("[aria-label='Always keep these sites active: Sites…']")`));
  picture("memory");
  await ui.eval(`document.querySelector("[aria-label='Always keep these sites active: Sites…']").click()`);
  await until("the sheet offers the open site", () => ui.eval(`!!document.querySelector("[aria-label='Add Site'] optgroup option")`));
  await ui.eval(`(() => { const s = document.querySelector("[aria-label='Add Site']"); s.value = s.querySelector("optgroup option").value; s.dispatchEvent(new Event("change", { bubbles: true })); })()`);
  await until("added", () => ui.eval(`document.querySelector(".site input")?.value === "127.0.0.1"`));
  picture("sites");
  await ui.eval(`document.querySelector("[aria-label='Always keep these sites active'] [aria-label=Close]").click()`);
  await until("listed", () => ui.eval(`document.body.textContent.includes("1 site listed.")`));
  await ui.eval(`document.querySelector("[aria-label='Close Settings']").click()`);
  // It may have gone to sleep while Settings was open, before its site was listed: it is shown once more, then left.
  await row("Idle");
  await until("idle once more", async () => (await shown(ui)) === "Idle");
  (await page("/idle")).socket.close();
  await sleep(500);
  const before = times("/idle");
  await row("Notes");
  await until("notes", async () => (await shown(ui)) === "Notes");
  await sleep(6000);
  await row("Idle");
  await until("idle again", async () => (await shown(ui)) === "Idle");
  await sleep(500);
  if (times("/idle") !== before) throw new Error("a page of a site kept active went to sleep");
  console.log("ok: a site kept active stays");
  await quit();
});
