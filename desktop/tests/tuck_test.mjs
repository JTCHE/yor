// Picture in Picture's window dragged past the screen's edge stays there but for a strip, playing, and a click on it brings it back
// (#2680; picture_gesture.cc, picture_tuck.h). Off by default: then it stays where it is let go.
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { go, out, page, pages, picture, quit, real, settled, sleep, start, test, until } from "./browser.mjs";

writeFileSync(`${out}/data/settings.json`, JSON.stringify({ ...settled, pictureInPictureTucksAway: true }));
const player = `<video id=v src=/clip.mp4 loop autoplay style="position:absolute;left:40px;top:120px;width:480px;height:270px"></video>`;
Object.assign(pages, { "/clip.mp4": readFileSync(new URL("tone.mp4", import.meta.url)), "/film": `<title>Film</title><h1>Film</h1>${player}`, "/notes": "<title>Notes</title><h1>Notes</h1>" });

test("tuck_test", async () => {
  const ui = await start("--window-size=800,600", "--autoplay-policy=no-user-gesture-required", "--disable-audio-output");
  const open = async (path) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); return page(path); };
  const film = await open("/film");
  await until("the video plays", () => film.eval("v.currentTime > 0.3"));
  await open("/notes");
  await until("its video is in the window", () => film.eval("!!document.pictureInPictureElement"));
  await sleep(700);
  const [sx, sy, sw, sh] = await ui.eval("[screen.availLeft, screen.availTop, screen.availWidth, screen.availHeight]");
  const w = Math.round(sh * (440 / 1084) * (16 / 9)), h = Math.round(w * 9 / 16), y = sy + 10, right = sx + sw;
  // The window's place on the screen: xwininfo's last pair, or xdotool's in the image with Wine, which has no xwininfo.
  const at = async () => {
    try {
      return execFileSync("xwininfo", ["-root", "-tree"]).toString().match(/"Picture in picture".*\s\+(-?\d+)\+(-?\d+)\s*$/m).slice(1).map(Number);
    } catch (e) {
      if (e.code !== "ENOENT") throw e;
      const said = execFileSync("xdotool", ["search", "--onlyvisible", "--name", "^Picture in picture$", "getwindowgeometry", "--shell"]).toString();
      return ["X", "Y"].map((of) => Number(said.match(new RegExp(`^${of}=(-?\\d+)`, "m"))[1]));
    }
  };
  // Openbox keeps a tenth of a window on the screen: the strip is as wide.
  const strip = Math.max(24, Math.floor(w / 10));
  const left = async (x, what) => until(what, async () => { const now = await at(); if (Math.abs(now[0] - x) > 2) throw new Error(`it is at ${now}, not ${x}`); return true; });
  // The clip's colours are full ones: darkened, they are the strip's.
  const dark = (what, ...xs) => until(what, () => {
    const seen = JSON.parse(execFileSync("python3", [fileURLToPath(new URL("pixels.py", import.meta.url)), ...xs.flatMap((x) => [String(Math.round(x)), String(Math.round(y + 60 + h * 0.35))])]).toString());
    if (seen.some((c) => Math.max(...c) > 200 || Math.max(...c) < 100)) throw new Error(`the colours there are ${JSON.stringify(seen)}`);
    return true;
  });
  const drag = async (from, to) => { await real(`drag ${from.map(Math.round).join(" ")} ${to.map(Math.round).join(" ")}`); await sleep(300); await real(`release ${to.map(Math.round).join(" ")}`); };
  const home = right - 10 - w;
  await left(home, "it opens in its corner");

  // Held in its middle, half of it is past the edge.
  const middle = [home + w / 2, y + h / 4];
  await drag(middle, [right - 1, y + h / 4 + 60]);
  await left(right - strip, "past the right edge a strip of it stays");
  await dark("the strip is all that is in sight", right - 6, right - strip + 6);
  picture("tucked");
  const was = await film.eval("v.currentTime");
  await sleep(400);
  if (await film.eval("v.paused") || (await film.eval("v.currentTime")) === was) throw new Error("the video stopped");

  await real(`click ${right - 12} ${y + 60 + Math.round(h / 2)}`);
  await left(home, "a click on the strip brings it back");
  picture("back");
  if (await film.eval("v.paused")) throw new Error("the click on the strip was the video's");

  await drag(middle, [sx, y + h / 4 + 60]);
  await left(sx + strip - w, "the left edge does too");
  await dark("and its strip is as wide", sx + 6, sx + strip - 6);
  picture("left");
  await drag([sx + 12, y + 60 + h / 2], [sx + 200, y + 60 + h / 2]);
  await left(home, "and a pull on its strip brings it back");
  await quit();
});
