// Chrome's own windows over a page: the USB, serial, HID and Bluetooth choosers open in sight, Escape turns the page down, and Cra goes on.
import { createHash } from "node:crypto";
import { changed, go, inPlace, page, pages, picture, real, sleep, start, target, test, until } from "./browser.mjs";

const asks = { usb: "navigator.usb.requestDevice({ filters: [] })", serial: "navigator.serial.requestPort()", hid: "navigator.hid.requestDevice({ filters: [] })", bluetooth: "navigator.bluetooth.requestDevice({ acceptAllDevices: true })" };
pages["/devices"] = `<title>Devices</title><style>button{position:fixed;left:40px;width:200px;height:60px}</style><script>const said = {};</script>`
  + Object.entries(asks).map(([name, ask], i) => `<button id=${name} style="top:${40 + i * 80}px" onclick="said.${name} = 'asked'; ${ask}.then((d) => said.${name} = Array.isArray(d) ? 'none' : 'chosen', (e) => said.${name} = e.name)">${name}</button>`).join("");

// An unpacked extension's id is made of its folder, by its Windows name in Wine.
const folder = new URL("extension-windows", import.meta.url).pathname;
const place = process.argv[2].endsWith("yor-in-wine") ? Buffer.from(`Z:${folder.replaceAll("/", "\\")}`, "utf16le") : folder;
const id = [...createHash("sha256").update(place).digest("hex").slice(0, 32)].map((c) => String.fromCharCode(97 + parseInt(c, 16))).join("");
test("choosers_test", async () => {
  const ui = await start("--window-size=1200,820", `--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  await real("tap Control_L+t");
  await go(ui, "/devices");
  const shown = await page("/devices");
  await inPlace(ui, shown);
  for (const name of Object.keys(asks)) {
    await shown.click(`#${name}`);
    await until(`${name} is asked`, () => shown.eval(`!!said.${name}`));
    await sleep(1200);
    const at = await shown.eval(`said.${name}`);
    picture(name);
    console.log(`${name}: ${at}`);
    // A computer with no Bluetooth turns the page down by itself.
    if (at !== "asked" && name !== "bluetooth") throw new Error(`${name} was answered with nobody there: ${at}`);
    // And one whose Bluetooth service doesn't answer, as here, leaves it asking.
    if (name === "bluetooth") continue;
    await real("tap Escape");
    await until(`${name} is turned down`, () => shown.eval(`said.${name} !== "asked"`));
  }
  // An extension's own page in a tab (a wallet's pairing page): Chrome would hang its chooser from a button nobody sees.
  await real("tap Control_L+t");
  const wallet = `chrome-extension://${id}/devices.html`;
  await until("the command bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: wallet });
  await sleep(400);
  await ui.key("Enter", 13);
  const its = await until("an extension's page in a tab", () => target((url) => url === wallet));
  await sleep(500);
  const card = await ui.eval(`(({ x, y, width, height }) => [screenX + x, screenY + y, width, height].map(Math.round))(document.querySelector("main").getBoundingClientRect())`);
  await real("keep");
  await its.click("#usb");
  await until("its chooser is in sight, over the page's middle", async () => {
    // Beside the page's own button, at its left.
    const box = [card[0] + 250, card[1], card[2] - 500, card[3]], at = await changed(box);
    return at && at[2] > 200 && at[3] > 200 && Math.abs(at[0] + at[2] / 2 - card[0] - card[2] / 2) < 14;
  });
  picture("extension-usb");
  await real("tap Escape");
  await until("and is turned down", () => its.eval(`said === "NotFoundError"`));
  await real("tap Control_L+w");
  await until("and Cra goes on", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Devices")`));
});
