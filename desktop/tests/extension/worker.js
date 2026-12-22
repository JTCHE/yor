chrome.runtime.onMessage.addListener((message, sender, reply) => {
  chrome.tabs.query({ active: true, currentWindow: true }).then((tabs) => reply(tabs[0]?.title ?? ""));
  return true;
});
