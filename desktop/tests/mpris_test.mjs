// The media panel of a Linux desktop, asked on the session bus as it asks: the player there is Yor, with the page's title, artist and picture,
// and its Pause and Next are the page's.
import { execFileSync } from "node:child_process";
import { existsSync } from "node:fs";
import { deflateSync, crc32 } from "node:zlib";
import { go, page, pages, quit, start, test, until } from "./browser.mjs";

const rate = 8000, n = rate * 10, wav = Buffer.alloc(44 + n, 128);
wav.write("RIFF", 0); wav.writeUInt32LE(36 + n, 4); wav.write("WAVEfmt ", 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(1, 22);
wav.writeUInt32LE(rate, 24); wav.writeUInt32LE(rate, 28); wav.writeUInt16LE(1, 32); wav.writeUInt16LE(8, 34); wav.write("data", 36); wav.writeUInt32LE(n, 40);
for (let i = 0; i < n; i++) wav[44 + i] += Math.round(60 * Math.sin((i * 2 * Math.PI * 440) / rate));
/** A red picture, `side` pixels square. */
function red(side) {
  const chunk = (name, data) => { const body = Buffer.concat([Buffer.from(name), data]), out = Buffer.alloc(body.length + 8); out.writeUInt32BE(data.length); body.copy(out, 4); out.writeUInt32BE(crc32(body), body.length + 4); return out; };
  const head = Buffer.alloc(13); head.writeUInt32BE(side); head.writeUInt32BE(side, 4); head[8] = 8; head[9] = 2;
  const row = Buffer.concat([Buffer.from([0]), Buffer.concat(Array(side).fill(Buffer.from([204, 0, 51])))]);
  return Buffer.concat([Buffer.from("89504e470d0a1a0a", "hex"), chunk("IHDR", head), chunk("IDAT", deflateSync(Buffer.concat(Array(side).fill(row)))), chunk("IEND", Buffer.alloc(0))]);
}
Object.assign(pages, {
  "/tone.wav": wav, "/cover.png": red(256),
  "/aria": `<title>Tab</title><h1>Aria</h1><audio src=/tone.wav loop autoplay></audio><script>
    navigator.mediaSession.metadata = new MediaMetadata({ title: "Aria", artist: "Someone", album: "Airs", artwork: [{ src: "/cover.png", sizes: "256x256", type: "image/png" }] });
    navigator.mediaSession.setActionHandler("nexttrack", () => { document.title = "Next"; });</script>`,
});
const bus = (...what) => execFileSync("dbus-send", ["--session", "--print-reply", ...what], { encoding: "utf8" });
const names = () => [...bus("--dest=org.freedesktop.DBus", "/", "org.freedesktop.DBus.ListNames").matchAll(/"(org\.mpris[^"]*)"/g)].map((m) => m[1]);

test("mpris_test", async () => {
  const ui = await start("--autoplay-policy=no-user-gesture-required", "--disable-audio-output");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/aria");
  const aria = await page("/aria");
  const name = await until("Yor is on the bus, and no Chromium", () => { const all = names(); if (all.some((x) => /chrom|cra/i.test(x))) throw new Error(all.join()); return all.find((x) => x.startsWith("org.mpris.MediaPlayer2.yor.instance")); });
  const get = (what, of = ".Player") => bus(`--dest=${name}`, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties.Get", `string:org.mpris.MediaPlayer2${of}`, `string:${what}`);
  await until("called Yor", () => /"Yor"/.test(get("Identity", "")));
  await until("with the page's words", () => { const all = get("Metadata"); return ["Aria", "Someone", "Airs"].every((w) => all.includes(`"${w}"`)); });
  await until("and its picture, in a file", () => { const file = get("Metadata").match(/"file:\/\/([^"]+)"/)?.[1]; return !!file && existsSync(decodeURIComponent(file)); });
  await until("playing", () => get("PlaybackStatus").includes('"Playing"'));
  const press = (what) => bus(`--dest=${name}`, "/org/mpris/MediaPlayer2", `org.mpris.MediaPlayer2.Player.${what}`);
  press("Pause");
  await until("Pause pauses the page", () => aria.eval("document.querySelector('audio').paused"));
  press("Next");
  await until("Next is the page's own", () => aria.eval("document.title === 'Next'"));
  await quit();
});
