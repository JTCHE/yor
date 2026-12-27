// What plays in other tabs in the real browser: a card at the bottom of the sidebar, whose buttons are the page's own media
// session's, its volume, Pause All Media, and a call's microphone with the red dot on its row.
import { writeFileSync } from "node:fs";
import { go, out, page, pages, picture, quit, real, settled, shown, sleep, start, test, until } from "./browser.mjs";

writeFileSync(`${out}/data/settings.json`, JSON.stringify({ ...settled, nowPlayingArtworkGradient: true }));

/** Ten seconds of a tone: Chromium has no session with controls for a sound under five. */
function tone() {
  const rate = 8000, n = rate * 10, wav = Buffer.alloc(44 + n);
  wav.write("RIFF", 0); wav.writeUInt32LE(36 + n, 4); wav.write("WAVEfmt ", 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22);
  wav.writeUInt32LE(rate, 24); wav.writeUInt32LE(rate, 28); wav.writeUInt16LE(1, 32); wav.writeUInt16LE(8, 34); wav.write("data", 36); wav.writeUInt32LE(n, 40);
  for (let i = 0; i < n; i++) wav[44 + i] = 128 + Math.round(60 * Math.sin((i * 2 * Math.PI * 440) / rate));
  return wav;
}
Object.assign(pages, {
  "/tone.wav": tone(),
  "/song": `<title>Song</title><h1>Song</h1><audio src=/tone.wav loop autoplay></audio><script>
    let went = 0; const audio = document.querySelector("audio");
    navigator.mediaSession.setActionHandler("nexttrack", () => { document.title = "Next " + ++went; });</script>`,
  "/aria": `<title>Tab</title><h1>Aria</h1><audio src=/tone.wav loop autoplay></audio><script>
    navigator.mediaSession.metadata = new MediaMetadata({ title: "Aria", artist: "Someone", artwork: [{ src: "/cover.svg", sizes: "128x128", type: "image/svg+xml" }] });</script>`,
  "/cover.svg": { type: "image/svg+xml", body: `<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><rect width="128" height="128" fill="#c03"/><rect x="64" width="64" height="128" fill="#07c"/></svg>` },
  "/call": `<title>Call</title><h1>Call</h1><script>
    let on = true; navigator.mediaDevices.getUserMedia({ audio: true, video: true }).then((s) => { window.stream = s; document.title = "On a call"; });
    navigator.mediaSession.setMicrophoneActive(true);
    navigator.mediaSession.setActionHandler("togglemicrophone", () => { on = !on; navigator.mediaSession.setMicrophoneActive(on); });</script>`,
  "/notes": `<title>Notes</title><h1>Notes</h1>`,
});

test("player_test", async () => {
  const ui = await start("--autoplay-policy=no-user-gesture-required", "--disable-audio-output", "--use-fake-device-for-media-stream");
  const open = async (path) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); return page(path); };
  const cards = () => ui.eval(`[...document.querySelectorAll(".player article")].map((a) => a.ariaLabel)`);
  const press = (what) => ui.eval(`document.querySelector(".player article:last-child .${what}").click()`);
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`);

  /** Presses the switch of the row `id` of Settings, found by its search. */
  const setting = async (name, id) => {
    await real("tap Control_L+comma");
    await until("Settings", () => ui.eval(`!!document.querySelector("[aria-label=Settings]")`));
    await real("tap Control_L+f");
    await until("its search", () => ui.eval(`document.activeElement.matches(".seek input")`));
    await ui.send("Input.insertText", { text: name });
    await until(`finds ${name}`, () => ui.eval(`document.querySelector("[role=option]")?.textContent.includes(${JSON.stringify(name)})`));
    await real("tap Return");
    await until("its switch", () => ui.eval(`!!document.querySelector("[data-row=${id}] input")`));
    await ui.eval(`document.querySelector("[data-row=${id}] input").click()`);
    await sleep(200);
    await real("tap Escape");
    await until("Settings closes", () => ui.eval(`!document.querySelector("[aria-label=Settings]")`));
  };
  const song = await open("/song"), audio = (what) => song.eval(`document.querySelector("audio").${what}`);
  await until("the song plays", async () => !(await audio("paused")) && (await audio("currentTime")) > 0.3);
  await sleep(500);
  if ((await cards()).length) throw new Error("a card for the tab on screen");
  await open("/notes");
  await until("another tab in front, it has a card", async () => `${await cards()}` === "Song");
  picture("card");
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...(await ui.eval(`(({ x, y }) => ({ x: x + 40, y: y + 12 }))(document.querySelector(".player article").getBoundingClientRect())`)) });
  await until("open under the pointer", () => ui.eval(`!!document.querySelector(".player.open")`));
  await sleep(300);
  picture("open");
  await until("it takes its next track, and has none before", () => ui.eval(`!document.querySelector(".player .next").disabled && document.querySelector(".player .previous").disabled`));
  await press("play");
  await until("Pause", () => audio("paused"));
  await until("the button is Play", () => ui.eval(`document.querySelector(".player .play").title === "Play"`));
  await press("play");
  await until("which plays", async () => !(await audio("paused")));
  await press("next");
  await until("its own next track, whose title the card has", async () => `${await cards()}` === "Next 1");
  await press("loud");
  await ui.eval(`document.querySelector(".player [role=slider]").dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowLeft", bubbles: true }))`);
  await until("quieter by a twentieth", async () => Math.abs(await audio("volume") - 0.95) < 0.001);
  picture("volume");
  await press("icon");
  await until("Back to Tab", async () => (await shown(ui)) === "Next 1" && !(await cards()).length);
  await row("Notes");
  await until("its card again", async () => (await cards()).length === 1);

  await ui.key("t", 84, { ctrl: true });
  await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "pause all media" });
  await until("offers Pause All Media", () => ui.eval(`document.querySelector(".bar .row.selected")?.textContent.includes("Pause All Media")`));
  await ui.key("Enter", 13);
  await until("which pauses it", () => audio("paused"));
  await until("and says how many", () => ui.eval(`document.querySelector("output")?.textContent.includes("Paused 1 Tab")`));
  await audio("play()");
  await until("plays again", async () => (await cards()).length === 1);
  await press("shut");
  await until("the cross pauses it, its card gone", async () => (await audio("paused")) && !(await cards()).length);

  // Player with artwork: Settings turns it on, and the card is the slim one with the page's words, picture and time.
  const aria = await open("/aria");
  await until("it plays", async () => (await aria.eval("document.querySelector('audio').currentTime")) > 0.3);
  await row("Notes");
  await until("Arc's card first", async () => (await cards()).length === 1 && !(await ui.eval(`!!document.querySelector(".island")`)));
  // "Artwork gradient" is on: open, the card takes its cover's colours.
  const wash = `(({ backgroundImage, opacity }) => backgroundImage.startsWith('url("data:image/png') && Number(opacity) > 0.2)(getComputedStyle(document.querySelector(".player.open article > i")))`;
  const point = async (over) => ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...(over ? await ui.eval(`(({ x, y }) => ({ x: x + 40, y: y + 12 }))(document.querySelector(".player article").getBoundingClientRect())`) : { x: 700, y: 300 }) });
  await point(true);
  await until("open, it is in its cover's colours", () => ui.eval(`!!document.querySelector(".player.open article > i") && ${wash}`));
  await sleep(300);
  picture("colours");
  await point(false);
  await until("closed again", () => ui.eval(`!document.querySelector(".player.open")`));
  await setting("Player with artwork", "nowPlayingStyle");
  await until("the slim player has its words", () => ui.eval(`document.querySelector(".island .line")?.textContent === "Aria  Someone"`));
  await until("and its artwork", () => ui.eval(`!!document.querySelector(".island .rest .art")?.naturalWidth`));
  picture("island");
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...(await ui.eval(`(({ x, y }) => ({ x: x + 40, y: y + 12 }))(document.querySelector(".player article").getBoundingClientRect())`)) });
  await until("open, it has the time", () => ui.eval(`/^0:\\d\\d-0:\\d\\d$/.test(document.querySelector(".player.open .times")?.textContent ?? "")`));
  await until("and its colours", () => ui.eval(`!!document.querySelector(".player.open article > i") && ${wash}`));
  await sleep(300);
  picture("island open");
  await aria.eval("document.querySelector('audio').currentTime = 5");
  await ui.eval(`document.querySelector(".island .full .previous").click()`);
  await until("back 15 seconds is its start", async () => (await aria.eval("document.querySelector('audio').currentTime")) < 3);
  await ui.eval(`document.querySelector(".island .full .shut").click()`);
  await until("closed", async () => !(await cards()).length);
  await setting("Player with artwork", "nowPlayingStyle");

  const call = await open("/call");
  // Chrome's switches that answer for the person also leave out what says that a page records.
  await until("Cra asks for the camera and the microphone", () => ui.eval(`!!document.querySelector("[role=dialog] .allow")`));
  await ui.click("[role=dialog] .allow");
  await until("the call has the microphone", () => call.eval("!!window.stream"));
  await until("its row has the red dot", () => ui.eval(`!!document.querySelector("nav .recording")`));
  await row("Notes");
  await until("its card has the call's buttons alone", () => ui.eval(`!!document.querySelector(".player .microphone") && !document.querySelector(".player .play")`));
  picture("call");
  await until("the one its page takes", () => ui.eval(`!document.querySelector(".player .microphone").disabled && document.querySelector(".player .camera").disabled`));
  await press("microphone");
  await until("muted by the page", () => ui.eval(`!!document.querySelector(".player [data-name='mic.slash']")`));
  await call.eval("stream.getTracks().forEach((t) => t.stop())");
  await until("ended, no card and no dot", () => ui.eval(`!document.querySelector(".player, nav .recording")`));
  await quit();
});
