// Netflix and Disney+ need Widevine: Chromium's component updater fetches it from Google once (so this test is the one with
// a network: NETWORK=1), and a page then gets a licence request out of it.
import { go, page, pages, picture, quit, sleep, start, test, until } from "./browser.mjs";

pages["/drm"] = `<title>DRM</title><script>
  async function ask() {
    const access = await navigator.requestMediaKeySystemAccess("com.widevine.alpha", [{ initDataTypes: ["cenc"],
      videoCapabilities: [{ contentType: 'video/mp4; codecs="avc1.42E01E"' }], audioCapabilities: [{ contentType: 'audio/mp4; codecs="mp4a.40.2"' }] }]);
    const session = (await access.createMediaKeys()).createSession();
    const said = new Promise((done) => session.addEventListener("message", (e) => done([e.messageType, e.message.byteLength]), { once: true }));
    // A pssh box of Widevine's with one key id.
    const id = [8, 1, 18, 16, ...Array(16).keys()], system = [0xed, 0xef, 0x8b, 0xa9, 0x79, 0xd6, 0x4a, 0xce, 0xa3, 0xc8, 0x27, 0xdc, 0xd5, 0x1d, 0x21, 0xed];
    await session.generateRequest("cenc", new Uint8Array([0, 0, 0, 32 + id.length, 0x70, 0x73, 0x73, 0x68, 0, 0, 0, 0, ...system, 0, 0, 0, id.length, ...id]));
    return said;
  }
</script>`;

const open = async (ui) => { await ui.key("t", 84, { ctrl: true }); await go(ui, "/drm"); return page("/drm"); };

test("widevine_test", async () => {
  // As a person's: with the updater's own pace it is hours away, unless Cra asks for it first (protected_video.cc).
  let ui = await start();
  const { existsSync, readdirSync } = await import("node:fs");
  const { out } = await import("./browser.mjs");
  const folder = `${out}/data/Chromium/WidevineCdm`;
  await until("Widevine is fetched", () => existsSync(folder) && readdirSync(folder).some((name) => /^[0-9.]+$/.test(name)), 60000);
  await until("Cra says to restart", () => ui.eval(`document.body.textContent.includes("play once Yor restarts")`));
  await quit();
  ui = await start();  // Linux loads it at the start
  const drm = await open(ui);
  const [type, size] = await until("a page gets a licence request", () => drm.eval("ask()"));
  if (type !== "license-request" && type !== "individualization-request" || size < 2) throw new Error(`${type}, ${size} bytes`);
  console.log(`   ${type}, ${size} bytes`);
  picture("drm");
  await quit();

  // The profile's folder has moved since, as Cra's became Yor's: Chromium's note of where Widevine is names the old one.
  const { readFileSync, writeFileSync } = await import("node:fs");
  const note = `${folder}/latest-component-updated-widevine-cdm`, was = JSON.parse(readFileSync(note, "utf8"));
  writeFileSync(note, JSON.stringify({ ...was, Path: was.Path.replace("/Chromium/", "/Before/") }));
  ui = await start();
  const moved = await open(ui);
  await until("and in a folder that has moved, at the first start", () => moved.eval("ask().then(([type]) => type, (e) => { throw new Error(e.message); })"));
  await quit();

  // Fetched, and not loaded by this start: said again, not only as it comes.
  writeFileSync(note, "{}");
  ui = await start();
  const says = () => ui.eval(`document.body.textContent.includes("play once Yor restarts")`);
  await until("Cra says to restart, whenever that is what is missing", says);
  await sleep(6000);
  if (!(await says())) throw new Error("the notice is gone before anyone could read it");
  await quit();
});
