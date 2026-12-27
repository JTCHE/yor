// What the browser asks the network for by itself: on a first start, at rest, after a page with a form and on the next start.
// Everything goes through a proxy of the test's own, which writes down who was asked for and answers nothing, so there is no
// network and no server learns of the test.
import { connect, createServer } from "node:net";
import { go, page, pages, quit, sleep, start, test, until } from "./browser.mjs";

/** The hosts asked for, with how many times. */
const wanted = new Map();
const proxy = createServer((socket) => {
  socket.on("error", () => {});
  socket.once("data", (data) => {
    const [method, address] = data.toString("latin1").split(" ");
    const host = method === "CONNECT" ? address.split(":")[0] : URL.canParse(address) ? new URL(address).hostname : address;
    wanted.set(host, (wanted.get(host) ?? 0) + 1);
    socket.end("HTTP/1.1 502 No network\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
  });
}).listen(0, "127.0.0.1");
await new Promise((done) => proxy.once("listening", done));

// As on the Mac: Chromium's components, by which Widevine, the revoked certificates and the lists of unsafe files come. Asked
// about a minute after the start, with nothing of the person's in it.
// And Google's lists of dangerous sites, with a key in the engine: a few minutes after a first start, then once a day.
const components = ["update.googleapis.com", "safebrowsing.googleapis.com"];
const quiet = (when) => {
  const others = [...wanted].filter(([host]) => !components.includes(host));
  if (others.length) throw new Error(`${when} it asked ${others.map(([host, n]) => `${host} (${n})`).join(", ")}`);
  console.log(`ok: ${when} it asks for nothing but Chromium's components and lists (${[...wanted].map(([host, n]) => `${host} ${n}`).join(", ") || "none"})`);
};

pages["/form"] = `<title>Form</title><form action="/sent"><input name=email type=email autocomplete=email><input name=name autocomplete=name><input name=phone autocomplete=tel>
  <input name=address autocomplete=street-address><button id=send>Send</button></form>`;
pages["/sent?email=&name=&phone=&address="] = "<title>Sent</title>sent";

test("network_test", async () => {
  // The proxy sees what goes out: else a quiet browser would prove nothing.
  await new Promise((done, fail) => { const c = connect(proxy.address().port, "127.0.0.1", () => c.write("CONNECT proof.example:443 HTTP/1.1\r\n\r\n")); c.on("data", done); c.on("error", fail); });
  if (!wanted.delete("proof.example")) throw new Error("the proxy sees nothing");
  const through = `--proxy-server=http://127.0.0.1:${proxy.address().port}`;
  let ui = await start(through);
  // Offline, Chromium keeps what it has to ask Google for later: a computer with no network at all proves nothing.
  if (!(await ui.eval("navigator.onLine"))) throw new Error("the browser takes itself for offline");
  await sleep(45000);
  quiet("on a first start and at rest");

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/form");
  const form = await page("/form");
  await form.eval(`document.querySelector("[name=email]").focus()`);
  await sleep(2000);
  await form.eval(`document.getElementById("send").click()`);
  await page("/sent?email=&name=&phone=&address=");
  await sleep(3000);
  quiet("with a form filled in and sent");

  // A page's own request does go through it.
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "http://asked.example/");
  await until("a page asked for goes out", () => wanted.delete("asked.example"));
  await quit();
  ui = await start(through);
  await sleep(15000);
  wanted.delete("asked.example"); // its tab, back
  quiet("on the next start");
  await quit();
});
