// Yor's small windows on desktops that lay every window out themselves: Sway, i3 and Hyprland, whichever WM says. Each floats in its
// corner, and the others keep their place and the keyboard. scripts/test-desktop-tiling.sh starts the desktop, and this in it.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { go, list, out, page, pages, quit, sleep, start, Target, test, until } from "./browser.mjs";

const wm = process.env.WM;
if (!wm) { console.log("not here: scripts/test-desktop-tiling.sh runs it"); process.exit(0); }
pages["/one"] = `<title>One</title><h1>One</h1><video id=v muted loop style="width:640px;height:360px"></video><canvas id=c width=640 height=360></canvas><script>
  const x = c.getContext("2d"); setInterval(() => { x.fillStyle = "hsl(" + (Date.now() / 20 % 360) + ",80%,60%)"; x.fillRect(0, 0, 640, 360) }, 50); v.srcObject = c.captureStream(20); v.play()</script>`;
pages["/two"] = "<title>Two</title><h1>Two</h1>";
const run = (...command) => execFileSync(command[0], command.slice(1), { encoding: "utf8" });
const message = wm === "i3" ? "i3-msg" : "swaymsg";
const command = (text) => wm === "hyprland" ? run("hyprctl", "dispatch", text) : run(message, text);
const every = (node, floating = false) => [{ ...node, floating }, ...(node.nodes ?? []).flatMap((n) => every(n, floating)), ...(node.floating_nodes ?? []).flatMap((n) => every(n, true))];
/** The desktop's windows. `name`: Wayland's app_id, or X11's. */
const windows = () => {
  if (wm === "hyprland") return JSON.parse(run("hyprctl", "clients", "-j")).map((c) => ({ id: c.address, name: c.class, floating: c.floating, front: c.focusHistoryID === 0, everywhere: c.pinned, at: [...c.at, ...c.size] }));
  return every(JSON.parse(run(message, "-t", "get_tree"))).filter((n) => n.app_id || n.window_properties).map((n) => ({ id: n.id, name: n.app_id ?? n.window_properties.instance, floating: n.floating,
    front: n.focused, everywhere: !!n.sticky, at: [n.rect.x, n.rect.y, n.rect.width, n.rect.height] }));
};
/** What the bars leave of the screen: x, y, width, height. */
const room = () => {
  if (wm === "hyprland") { const [m] = JSON.parse(run("hyprctl", "monitors", "-j")), [l, t, r, b] = m.reserved; return [m.x + l, m.y + t, m.width / m.scale - l - r, m.height / m.scale - t - b]; }
  const { rect } = JSON.parse(run(message, "-t", "get_workspaces")).find((w) => w.focused);
  return [rect.x, rect.y, rect.width, rect.height];
};
const near = (a, b, by = 2) => a.every((n, i) => Math.abs(n - b[i]) <= by);
const look = (name) => { try { wm === "i3" ? run("import", "-window", "root", `${out}/${name}.png`) : run("grim", `${out}/${name}.png`); } catch (e) { console.log(`no picture: ${e.message}`); } };
const name = (kind) => `yor-${kind}`, is = (kind) => (w) => w.name === name(kind);

test("tiling_test", async () => {
  const ui = await start(`--ozone-platform=${wm === "i3" ? "x11" : "wayland"}`);
  const send = (order) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(order))})`);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one"), area = room();
  const browser = () => windows().find((w) => w.name === "yor" && !w.floating), others = () => windows().filter((w) => !w.floating).map((w) => w.at.join()).join(" ");
  await until("its own window has its column", async () => browser());
  await sleep(700);
  const before = others();
  const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));
  const known = (await interfaces()).map((t) => t.id);
  const card = async () => {
    await send({ do: "perform", title: "newLittleWindow" });
    return until("a Little Window opens", async () => {
      const found = (await interfaces()).find((t) => !known.includes(t.id)), little = found && await Target.open(found.webSocketDebuggerUrl);
      if (!little || !(await little.eval(`!!document.querySelector(".little")`))) return false;
      known.push(found.id);
      return little;
    });
  };
  const floats = (what, kind, place) => until(what, async () => {
    const found = windows().filter(is(kind)), at = place(area);
    if (found.length !== 1 || !found[0].floating || !near(found[0].at, at)) throw new Error(`${JSON.stringify(windows())} for ${at}`);
    return found[0];
  });
  const cardPlace = ([x, y, w]) => [x + w - 20 - 490, y + 20, 490, 329];

  let little = await card();
  await floats("its card floats in the corner", "little", cardPlace);
  await until("with the keyboard", async () => windows().find(is("little")).front);
  if (others() !== before) throw new Error(`the others moved: ${before}, then ${others()}`);
  look("card");
  await go(little, "/two");
  await page("/two");
  const grown = await until("it grows from the same corner, floating", async () => {
    const [w] = windows().filter(is("little")), [x, y, width, height] = w.at, card = cardPlace(area);
    if (!w.floating || width <= 490 || height <= 329 || Math.abs(x + width - card[0] - card[2]) > 2 || Math.abs(y - card[1]) > 2 || y + height > area[1] + area[3] + 1) throw new Error(JSON.stringify(w));
    return w;
  });
  await sleep(2500);
  look("little");
  if (!near(windows().find(is("little")).at, grown.at)) throw new Error("it moved since");
  const saved = () => { try { return readFileSync(`${out}/data/windows.json`, "utf8").match(/"littleWindowSize" *: *"([^"]*)"/)?.[1]; } catch { return undefined; } };
  if (saved()) throw new Error(`a size nobody chose was kept: ${saved()}`);
  // The person's own size is theirs.
  command(wm === "hyprland" ? `hl.dsp.window.resize({x=700,y=520,window='address:${grown.id}'})` : `[con_id=${grown.id}] resize set 700 px 520 px`);
  await until("a size given by hand is kept", async () => { const s = saved(); if (s !== "{700, 520}") throw new Error(`${s} ${JSON.stringify(windows().find(is("little")))}`); return true; });
  await little.eval(`craEngine.send('{"do":"perform","title":"closeTab"}')`);
  await until("it closes", async () => !windows().some(is("little")));

  await until("the keyboard is the browser's again", async () => { if (!browser().front) command(wm === "hyprland" ? `hl.dsp.focus({window='address:${browser().id}'})` : `[con_id=${browser().id}] focus`); return browser().front; });
  await one.send("Runtime.evaluate", { expression: "v.requestPictureInPicture().then(() => 1)", userGesture: true, awaitPromise: true });
  const video = await until("the video window floats in its corner, on every workspace", async () => {
    const w = windows().find(is("picture"));
    if (!w?.floating || !w.everywhere || !near([w.at[0] + w.at[2], w.at[1]], [area[0] + area[2] - 10, area[1] + 10])) throw new Error(JSON.stringify(windows()));
    return w;
  });
  if (Math.abs(video.at[2] / video.at[3] - 16 / 9) > 0.03) throw new Error(`not the video's shape: ${video.at}`);
  if (!browser().front || others() !== before) throw new Error(`the browser lost the keyboard or its place: ${JSON.stringify(windows())}`);
  await sleep(1500);
  look("picture");
  await one.eval("document.exitPictureInPicture().then(() => 1)");
  await until("the video goes back to its page", async () => !windows().some(is("picture")));

  await send({ do: "openSettings" });
  const settings = await until("Settings floats in the middle", async () => {
    const w = windows().find(is("settings"));
    if (!w?.floating || !w.front || !near([w.at[0] + w.at[2] / 2, w.at[1] + w.at[3] / 2], [area[0] + area[2] / 2, area[1] + area[3] / 2])) throw new Error(JSON.stringify(windows()));
    return w;
  });
  if (others() !== before) throw new Error("the others moved for Settings");
  await sleep(700);
  look("settings");
  command(wm === "hyprland" ? `hl.dsp.window.close({window='address:${settings.id}'})` : `[con_id=${settings.id}] kill`);
  await until("it closes", async () => !windows().some((w) => w.floating));

  // Its configuration read again, the desktop has forgotten what it was asked.
  if (wm === "hyprland") run("hyprctl", "reload"); else command("reload");
  await sleep(500);
  little = await card();
  await floats("after a reload the next one floats too", "little", cardPlace);
  await sleep(300);
  await quit();
});
