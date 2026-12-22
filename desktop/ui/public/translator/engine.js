// The page no one sees that holds the translator: what the shell says goes to its worker, and what the worker says goes back
// (cra_desktop/translator.cc). It has no other way out: its content security policy leaves it its own files alone.
"use strict";
const tell = (what) => chrome.send("translator", [JSON.stringify(what)]);
const worker = new Worker("worker.js");
worker.onmessage = ({ data }) => tell(data);
worker.onerror = (e) => tell({ error: String(e.message ?? "the translator didn’t start") });
window.craTranslator = { say: (json) => worker.postMessage(JSON.parse(json)) };
tell({ ready: true });
