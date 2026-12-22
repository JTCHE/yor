chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({ id: "panel", title: "Open the panel", contexts: ["action"] });
  chrome.contextMenus.create({ id: "often", type: "checkbox", title: "Often", contexts: ["action"] });
});
chrome.contextMenus.onClicked.addListener((info, tab) => {
  if (info.menuItemId === "panel") chrome.sidePanel.open({ tabId: tab.id });
});
chrome.action.onClicked.addListener(() => chrome.storage.local.set({ pressed: true }));
