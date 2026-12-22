chrome.runtime.sendMessage("tab").then((title) => { document.querySelector("#tab").textContent = title; });
