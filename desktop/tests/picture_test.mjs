// Picture in Picture in the real browser: a tab left while its video plays aloud, brought home by coming back, the command,
// the window's own "back to tab", a player in a frame, and the site's switch.
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { changed, go, list, out, page, pages, picture, quit, real, shown, sleep, start, target, test, until } from "./browser.mjs";

const player = `<video id=v src=/clip.mp4 loop autoplay style="position:absolute;left:40px;top:120px;width:480px;height:270px"></video>`;
Object.assign(pages, {
  "/clip.mp4": readFileSync(new URL("tone.mp4", import.meta.url)),
  "/film": `<title>Film</title><h1>Film</h1>${player}`, "/lines.vtt": { type: "text/vtt", body: "WEBVTT\n\n00:00.000 --> 01:00.000\nA line of its film\n" }, "/subtitled": `<title>Subtitled</title><h1>Subtitled</h1>${player.replace("</video>", "<track kind=subtitles default src=/lines.vtt></video>")}`, "/notes": `<title>Notes</title><h1>Notes</h1>`,
  "/embed": `<title>Embed</title><h1>Embed</h1><iframe src=/player allow="autoplay; picture-in-picture" style="border:0;width:640px;height:420px"></iframe>`, "/player": player,
  "/call": `<title>Call</title><h1>Call</h1><script>
    window.asked = 0; navigator.mediaDevices.getUserMedia({ audio: true, video: true }).then((s) => { window.stream = s; });
    navigator.mediaSession.setActionHandler("enterpictureinpicture", async () => { window.asked++; const w = await documentPictureInPicture.requestWindow({ width: 320, height: 240 }); w.document.body.textContent = "The call"; });</script>`,
});

test("picture_test", async () => {
  const ui = await start("--window-size=1000,700", "--autoplay-policy=no-user-gesture-required", "--disable-audio-output", "--use-fake-device-for-media-stream");
  const open = async (path) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); return page(path); };
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`);
  const on = (p, is, where = "document") => until(is ? "its video is in the window" : "its video is home", async () => (await p.eval(`!!${where}.pictureInPictureElement`)) === is);
  const plays = (p, where = "document") => until("the video plays aloud", () => p.eval(`(() => { const v = ${where}.querySelector("video"); return !v.paused && v.currentTime > 0.3 && !v.muted; })()`));

  const film = await open("/film");
  await plays(film);
  await on(film, false);
  const notes = await open("/notes");
  await on(film, true);
  await plays(film);
  await sleep(700);
  // Arc's window: its size and place, 10 px from the top right corner, as the CraCore rules have it (picture_layout.h).
  const [sx, sy, sw, sh] = await ui.eval("[screen.availLeft, screen.availTop, screen.availWidth, screen.availHeight]");
  const w = Math.round(sh * (440 / 1084) * (16 / 9)), h = Math.round(w * 9 / 16), x = sx + sw - 10 - w, y = sy + 10;
  const size = () => film.eval("window.pip ? [pip.width, pip.height] : 0");
  await film.eval(`document.querySelector("video").requestPictureInPicture().then((p) => { window.pip = p; })`);
  await until("it is as large as Arc's", async () => { const now = await size(); return Math.abs(now[0] - w) < 2 && Math.abs(now[1] - h) < 2; });
  picture("window");
  const move = (dx, dy) => real(`move ${Math.round(x + dx)} ${Math.round(y + dy)}`);
  const video = (what) => film.eval(`document.querySelector("video").${what}`);
  await move(w / 2, h / 4);
  await move(w / 2, h / 4 + 6);
  await sleep(500);
  picture("controls");
  const press = (dx, dy) => real(`click ${Math.round(x + dx)} ${Math.round(y + dy)}`);
  await press(w / 2, h / 2);
  await until("its button pauses", () => video("paused"));
  await sleep(300);
  picture("paused");
  // Dragged by its picture, it stays where it is let go: its button answers there, and again once it is back.
  const drag = async (from, to) => { const ends = [from, to].map(([dx, dy]) => `${Math.round(x + dx)} ${Math.round(y + dy)}`); await real(`drag ${ends.join(" ")}`); await sleep(300); await real(`release ${ends[1]}`); await sleep(500); };
  await drag([w / 2, h / 4], [w / 2 - 300, h / 4 + 200]);
  await press(w / 2 - 300, h / 2 + 200);
  await until("dragged away, its button plays there", async () => !(await video("paused")));
  await drag([w / 2 - 300, h / 4 + 200], [w / 2, h / 4]);
  await press(w / 2, h / 2);
  await until("and pauses once it is dragged back", () => video("paused"));
  await sleep(300);
  await press(16 + (w - 32) / 4, h - 10.5);
  await until("the scrubber seeks a quarter in", async () => Math.abs(await video("currentTime") - 1) < 0.15);
  await press(16 + (w - 32) * 0.75, h - 10.5);
  await until("and three quarters", async () => Math.abs(await video("currentTime") - 3) < 0.15);
  await press(w / 2 - 34 - 24 - 23, h / 2);
  await until("back 15 seconds is its start", async () => (await video("currentTime")) < 0.1);
  await press(w / 2, h / 2);
  await until("and plays", async () => !(await video("paused")));
  await press(40, 32);
  await until("Back to Tab", async () => (await shown(ui)) === "Film");
  await on(film, false);
  await plays(film);
  await row("Notes");
  await on(film, true);
  await sleep(700);
  await move(w / 2, h / 4);
  await press(w - 32 - 32, 32);
  await on(film, false);
  await until("Minimize leaves it playing in its tab", async () => (await shown(ui)) === "Notes" && !(await video("paused")));
  await row("Film");
  await row("Notes");
  await on(film, true);
  await sleep(700);
  await move(w / 2, h / 4);
  await press(w - 32, 32);
  await on(film, false);
  await until("Close pauses it", () => video("paused"));
  await video("play()");
  await row("Film");
  await until("back on its tab", async () => (await shown(ui)) === "Film");
  await on(film, false);
  await plays(film);

  // The command.
  const command = async () => { await ui.key("t", 84, { ctrl: true }); await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`)); await ui.send("Input.insertText", { text: "picture in picture" });
    await until("offers the command", () => ui.eval(`document.querySelector(".bar .row.selected")?.textContent.includes("Picture in Picture")`)); await ui.key("Enter", 13); };
  await command();
  await on(film, true);
  await row("Notes");
  await until("on another tab", async () => (await shown(ui)) === "Notes");
  await row("Film");
  await until("back on its tab", async () => (await shown(ui)) === "Film");
  await sleep(500);
  await on(film, true);
  await command();
  await on(film, false);

  // The site's own switch, which a page without https has only with a choice of its own (showsAutoPictureInPicture).
  await ui.eval(`document.querySelector("[aria-label='Site Control Center']").click()`);
  const flip = `document.querySelector("[role=switch][aria-label^='Automatic Picture-In-Picture']")`;
  await until("its card is open, without it", () => ui.eval(`!!document.querySelector("[role=switch][aria-label^='Ad Blocking']") && !${flip}`));
  await ui.eval(`craEngine.send(JSON.stringify({ do: "siteAct", title: "autoPictureInPicture" }))`);
  await until("blocked, it says so", () => ui.eval(`${flip}?.getAttribute("aria-label").endsWith("Blocked")`));
  picture("switch");
  await real("tap Escape");
  await row("Notes");
  await sleep(1000);
  await on(film, false);
  await row("Film");
  await ui.eval(`document.querySelector("[aria-label='Site Control Center']").click()`);
  await until("the switch again", () => ui.eval(`!!${flip}`));
  await ui.eval(`${flip}.click()`);
  await until("allowed again, it goes", () => ui.eval(`!${flip}`));
  await real("tap Escape");
  await ui.eval(`document.querySelector(".veil")?.click()`);

  // A player in a frame.
  await film.eval(`document.querySelector("video").pause()`);
  const embed = await open("/embed"), inside = `document.querySelector("iframe").contentDocument`;
  await plays(embed, inside);
  await sleep(800);
  await row("Notes");
  await on(embed, true, inside);
  picture("frame");
  await row("Embed");
  await on(embed, false, inside);

  // Ctrl and the wheel over the window, as a pad's pinch, make it larger; it stays in its corner.
  await row("Film");
  await until("on the film", async () => (await shown(ui)) === "Film");
  await film.eval(`document.querySelector("video").play()`);
  await plays(film);
  await row("Notes");
  await on(film, true);
  await film.eval(`document.querySelector("video").requestPictureInPicture().then((p) => { window.pip = p; })`);
  await sleep(700);
  const was = (await size())[0];
  await move(w / 2, h / 2);
  await real("down Control_L");
  await real(`scroll ${Math.round(x + w / 2)} ${Math.round(y + h / 2)} -3`);
  await real("up Control_L");
  await until("larger under Ctrl and the wheel", async () => (await size())[0] > was + 20);
  picture("pinched");
  await row("Film");
  await on(film, false);

  // A video's subtitles are over its window, as its page shows them (PictureInPictureCaptions).
  await film.eval(`document.querySelector("video").pause()`);
  const subtitled = await open("/subtitled");
  await plays(subtitled);
  await row("Notes");
  await on(subtitled, true);
  await subtitled.eval(`document.querySelector("video").pause()`);
  await subtitled.eval(`document.querySelector("video").requestPictureInPicture().then((p) => { window.pip = p; })`);
  await real(`move ${Math.round(sx + sw / 2)} ${Math.round(sy + sh - 40)}`);
  await sleep(2500);
  picture("subtitles");
  await real("keep");
  await subtitled.eval(`document.querySelector("video").textTracks[0].mode = "hidden"`);
  await until("gone with the page's own", () => changed([x, y + h / 2, w, h / 2]));
  picture("no-subtitles");
  await row("Subtitled");
  await on(subtitled, false);
  await row("Film");
  await until("on the film again", async () => (await shown(ui)) === "Film");
  await film.eval(`document.querySelector("video").play()`);

  // Minimized, the window is out of sight: its video goes out, and comes home with it.
  await plays(film);
  await sleep(500);
  await ui.eval(`document.querySelector("[aria-label=Minimize]").click()`);
  await on(film, true);
  // As the dock brings it back.
  execFileSync("xdotool", ["search", "--name", " - Yor$", "windowmap", "windowactivate"]);
  await on(film, false);

  // A call has its page's own window, for as long as it is out of sight.
  // There is one window: the film gives it up.
  await film.eval("document.querySelector('video').pause()");
  // Chromium has it for https and files alone.
  writeFileSync(`${out}/call.html`, pages["/call"]);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, `file:///${process.argv[2].endsWith("yor-in-wine") ? "Z:" : ""}${out.slice(process.argv[2].endsWith("yor-in-wine") ? 0 : 1)}/call.html`);
  const call = await until("the call is loaded", () => target((url) => url.endsWith("/call.html")));
  await until("asks for the camera", () => ui.eval(`!!document.querySelector("[role=dialog] .allow")`));
  await ui.click("[role=dialog] .allow");
  await until("the call has it", () => call.eval("!!window.stream"));
  await sleep(500);
  await row("Notes");
  await until("the page's handler ran, and has its window", () => call.eval("window.asked === 1 && !!documentPictureInPicture.window"));
  picture("call");
  await row("Call");
  await until("which closes as the call shows", () => call.eval("!documentPictureInPicture.window"));
  void notes; void list;
  await quit();
});
