// Chrome's own windows over a page: the USB, serial, HID and Bluetooth choosers open in sight, Escape turns the page down, and Cra goes on.
import { go, inPlace, page, pages, picture, real, sleep, start, test, until } from "./browser.mjs";

const asks = { usb: "navigator.usb.requestDevice({ filters: [] })", serial: "navigator.serial.requestPort()", hid: "navigator.hid.requestDevice({ filters: [] })", bluetooth: "navigator.bluetooth.requestDevice({ acceptAllDevices: true })" };
pages["/devices"] = `<title>Devices</title><style>button{position:fixed;left:40px;width:200px;height:60px}</style><script>const said = {};</script>`
  + Object.entries(asks).map(([name, ask], i) => `<button id=${name} style="top:${40 + i * 80}px" onclick="said.${name} = 'asked'; ${ask}.then((d) => said.${name} = Array.isArray(d) ? 'none' : 'chosen', (e) => said.${name} = e.name)">${name}</button>`).join("");

test("choosers_test", async () => {
  const ui = await start("--window-size=1200,820");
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
  await until("and Cra goes on", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Devices")`));
});
