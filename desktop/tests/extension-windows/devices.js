globalThis.said = "";
document.querySelector("#usb").onclick = () => {
  said = "asked";
  navigator.usb.requestDevice({ filters: [] }).then(() => { said = "chosen"; }, (e) => { said = e.name; });
};
