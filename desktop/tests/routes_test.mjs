// Air Traffic Control's routes put in order with a real pointer: held by the handle that shows left of a route, over the others, let go in
// a new place or put back with Escape.
import { picture, quit, real, sleep, start, test, until } from "./browser.mjs";

// promise: #2529
test("routes_test", async () => {
  const ui = await start("about:blank");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const order = () => ui.eval(`JSON.stringify([...document.querySelectorAll(".route input")].map((e) => e.value))`).then(JSON.parse);
  await send({ do: "openSettings", title: "behavior" });
  await send({ do: "setSetting", title: "routes", url: "" });
  await until("Air Traffic Control opens with Arc's first route", async () => (await order()).length === 1);
  if (await ui.eval(`!!document.querySelector(".route .handle")`)) throw new Error("one route alone has a handle");
  const ids = async () => ui.eval(`JSON.stringify([...document.querySelectorAll(".route")].length)`);
  for (const site of ["one.test", "two.test"]) {
    const n = Number(await ids());
    await send({ do: "routes", title: "add" });
    await until(`${site}'s is there`, async () => Number(await ids()) === n + 1);
    await ui.eval(`(() => { const e = [...document.querySelectorAll(".route input")].find((e) => !e.value); e.value = "${site}"; e.dispatchEvent(new Event("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true })); })()`);
    await until("with its site", async () => (await order()).includes(site));
  }
  const was = await order();
  /** The handle of the route at `n`, on the screen. */
  const handle = async (n) => ui.eval(`(() => { const r = document.querySelectorAll(".route .handle")[${n}].getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round); })()`);
  const pitch = await ui.eval(`(() => { const [a, b] = [...document.querySelectorAll(".route")].map((e) => e.getBoundingClientRect().y); return Math.round(b - a); })()`);
  const seen = (n) => ui.eval(`getComputedStyle(document.querySelectorAll(".route .handle")[${n}]).opacity`);
  const [x, y] = await handle(0);
  await real("move 5 5");
  await until("no handle shows by itself", async () => (await seen(0)) === "0");
  await real(`move ${x + 120} ${y}`);
  await until("the one under the pointer does", async () => (await seen(0)) === "1" && (await seen(1)) === "0");
  const lift = async (to) => { await real(`press ${x} ${y}`); for (let i = 1; i <= 10; i++) { await real(`move ${x} ${y + Math.round((to * i) / 10)}`); await sleep(20); } await sleep(250); };

  const places = () => ui.eval(`JSON.stringify([...document.querySelectorAll(".route")].map((e) => Math.round(e.getBoundingClientRect().y)))`).then(JSON.parse);
  const [first, second] = await places();
  await lift(pitch + 8);
  picture("held");
  const [held, next] = await places();
  if (Math.abs(held - first - pitch - 8) > 3 || Math.abs(next - first) > 3) throw new Error(`held at ${held}, the next at ${next}: they were at ${first} and ${second}`);
  console.log("ok: it follows the pointer, and the next one makes room");
  await real("tap Escape");
  await until("Escape puts it back", () => ui.eval(`!document.querySelector(".route.held")`));
  await real(`release ${x} ${y + pitch + 8}`);
  await sleep(300);
  if ((await order()).join() !== was.join()) throw new Error("and changed the order");

  await lift(pitch + 8);
  await real(`release ${x} ${y + pitch + 8}`);
  await until("let go, it is second", async () => (await order()).join() === [was[1], was[0], was[2]].join());
  await until("and at rest", () => ui.eval(`![...document.querySelectorAll(".route")].some((e) => e.style.translate)`));
  picture("dropped");
  await lift(pitch * 2 + 8);
  await real(`release ${x} ${y + pitch * 2 + 8}`);
  await until("the first one goes last", async () => (await order()).join() === [was[0], was[2], was[1]].join());
  await quit();
});
