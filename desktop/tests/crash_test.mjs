// Windows: the first start there ever was ends by a crash of Chromium's own making, and leaves a report to send.
import { existsSync, readdirSync } from "node:fs";
import { Target, out, start, test, until } from "./browser.mjs";

test("crash_test", async () => {
  await start("--window-size=1100,720");
  const { webSocketDebuggerUrl } = await (await fetch("http://127.0.0.1:9333/json/version")).json();
  (await Target.open(webSocketDebuggerUrl)).send("Browser.crash").catch(() => {});
  await until("the browser is gone", () => fetch("http://127.0.0.1:9333/json/version").then(() => false, () => true));
  const reports = `${out}/data/Chromium/Crashpad/reports`;
  await until("and a report is there", () => existsSync(reports) && readdirSync(reports).some((name) => name.endsWith(".dmp")));
});
