globalThis.pressed = [];
chrome.commands.onCommand.addListener((name) => pressed.push(name));
// What a program says, or why none answers.
globalThis.ask = (name) => new Promise((done) => {
  const port = chrome.runtime.connectNative(name);
  port.onMessage.addListener((said) => { done(said); port.disconnect(); });
  port.onDisconnect.addListener(() => done(chrome.runtime.lastError?.message ?? "gone"));
  port.postMessage({ say: "hello" });
});
