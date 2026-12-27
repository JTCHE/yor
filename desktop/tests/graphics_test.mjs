// After crashes of the GPU process close together Chromium draws without it until Yor restarts: Yor says so, once, and offers to
// (#2637; graphics_fallback.cc, Shell+Graphics.swift). The virtual screen's own GL stands for the GPU.
import { Target, picture, quit, sleep, start, test, until } from "./browser.mjs";

process.env.GPU = "1";

test("graphics_test", async () => {
  const ui = await start("--window-size=1000,700", "--ignore-gpu-blocklist", "--use-gl=angle", "--use-angle=gl");
  const { webSocketDebuggerUrl } = await (await fetch("http://127.0.0.1:9333/json/version")).json();
  const browser = await Target.open(webSocketDebuggerUrl);
  const uses = async () => (await browser.send("SystemInfo.getInfo")).gpu.featureStatus.gpu_compositing;
  await until("Chromium uses the GPU", async () => { const said = await uses(); if (said !== "enabled") throw new Error(`it is ${said}`); return true; });
  const asked = () => ui.eval(`!!document.querySelector("[role=alertdialog][aria-label='Graphics are running slowly.']")`);
  const crash = async () => { browser.send("Browser.crashGpuProcess").catch(() => {}); await sleep(3000); };
  await crash();
  await crash();
  if (await asked()) throw new Error("two crashes are no reason to ask");
  await crash();
  await until("after the third Chromium does without it", async () => (await uses()) !== "enabled");
  await until("and Yor asks", asked);
  picture("asked");
  await ui.key("Enter", 13);
  await sleep(300);
  if (!(await asked())) throw new Error("Return answered it");
  await ui.key("Escape", 27);
  await until("Not Now", async () => !(await asked()));
  await quit();
});
