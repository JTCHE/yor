// translator_engine.mjs <chrome> <the interface's translator folder> [models]: page.js in a real Chromium, with a stand-in that
// turns words round, then, given a folder of models, the translator itself (worker.js, Bergamot) under chrome://cra-translator's
// own content security policy. scripts/test-desktop-translator.sh runs it, with no network.
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { createServer } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [chrome, folder, models] = process.argv.slice(2);
const kinds = { js: "text/javascript", wasm: "application/wasm", html: "text/html" };
const policy = "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self'; connect-src 'self'";
const pages = {
  "/plain": `<!doctype html><html lang="fr"><title>Un titre</title><body>
    <h1 id="h">  Bonjour le monde  </h1>
    <p id="p">Voici <a id="a" href="#x">un <i id="i">bon</i> lien</a> et <img id="img" alt=""> une image.</p>
    <nav id="nav"><a id="n1" href="#1">Accueil</a> <a id="n2" href="#2">Contact</a></nav>
    <pre id="pre">let bonjour = 1;</pre><p id="no" class="notranslate">Garder ceci</p><p id="en" lang="en">Already there</p>
    <textarea id="t">Du texte</textarea><p id="br">Une ligne<br id="brk">une autre</p>
    <div id="mix">Avant le bloc<div id="inner">Dans le bloc</div>après le bloc</div>
    <p id="amp">Fish &amp; chips &lt;b&gt;</p><p id="wrap" style="white-space:pre-wrap">Premier vers
Second vers</p><div id="shadow"></div>
    <iframe id="frame" srcdoc="<p id=f>Dans le cadre</p>"></iframe>
    <div style="height:6000px"></div><p id="far">Tout en bas</p>
    <script>document.getElementById("shadow").attachShadow({ mode: "open" }).innerHTML = "<p>Dans l’ombre</p>";</script></body></html>`,
};
const server = createServer((request, answer) => {
  const path = request.url.split("?")[0];
  if (pages[path]) {
    // As strict as a site can be: nothing of ours is a script of the page's, and no text of it is parsed as markup.
    answer.setHeader("content-security-policy", "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'");
    answer.setHeader("content-type", "text/html; charset=utf-8");
    return answer.end(pages[path]);
  }
  answer.setHeader("content-security-policy", policy);
  try {
    const bytes = path === "/" ? Buffer.from("<!doctype html><title>translator</title>") : readFileSync(path.startsWith("/models/") ? join(models, path.slice(8)) : join(folder, path));
    answer.setHeader("content-type", path === "/" ? "text/html" : kinds[path.split(".").pop()] ?? "application/octet-stream");
    answer.end(bytes);
  } catch {
    answer.writeHead(404);
    answer.end();
  }
}).listen(0, "127.0.0.1");
await new Promise((ready) => server.on("listening", ready));
const site = `http://127.0.0.1:${server.address().port}`;

const data = mkdtempSync(join(tmpdir(), "translator-"));
const browser = spawn(chrome, ["--headless=new", "--no-sandbox", "--disable-gpu", "--no-first-run", "--window-size=1000,800", "--remote-debugging-port=9333", "--remote-allow-origins=*", `--user-data-dir=${data}`, "about:blank"],
  { stdio: "ignore", env: { ...process.env, CRA_DATA_DIR: join(data, "cra") } });
process.on("exit", () => { browser.kill("SIGKILL"); try { rmSync(data, { recursive: true, force: true }); } catch { /* it is a container's */ } });
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
let address;
for (let i = 0; i < 150 && !address; i++) {
  await wait(100);
  try { address = (await (await fetch("http://127.0.0.1:9333/json/version")).json()).webSocketDebuggerUrl; } catch { /* not yet */ }
}
if (!address) throw new Error("the browser doesn't start");
const socket = new WebSocket(address);
await new Promise((open) => (socket.onopen = open));
let calls = 0;
const waiting = new Map(), contexts = [];
socket.onmessage = ({ data: text }) => {
  const m = JSON.parse(text);
  if (m.id) { waiting.get(m.id)?.(m); waiting.delete(m.id); }
  if (m.method === "Runtime.executionContextCreated") contexts.push(m.params.context);
};
const call = (method, params = {}, sessionId) => new Promise((done, fail) => {
  const id = ++calls;
  waiting.set(id, (m) => (m.error ? fail(new Error(`${method}: ${m.error.message}`)) : done(m.result)));
  socket.send(JSON.stringify({ id, method, params, sessionId }));
});

async function page(url) {
  const { targetId } = await call("Target.createTarget", { url: "about:blank" });
  const { sessionId } = await call("Target.attachToTarget", { targetId, flatten: true });
  const on = (method, params) => call(method, params, sessionId);
  await on("Runtime.enable");
  await on("Page.enable");
  await on("Page.navigate", { url: site + url });
  await wait(600);
  const run = async (expression, contextId) => {
    const { result, exceptionDetails } = await on("Runtime.evaluate", { expression, contextId, awaitPromise: true, returnByValue: true });
    if (exceptionDetails) throw new Error(exceptionDetails.exception?.description ?? exceptionDetails.text);
    return result.value;
  };
  return { on, run };
}

let failed = 0, passed = 0;
function is(what, got, wanted) {
  if (JSON.stringify(got) === JSON.stringify(wanted)) { passed++; return; }
  failed++;
  console.error(`FAILED ${what}\n   got    ${JSON.stringify(got)}\n   wanted ${JSON.stringify(wanted)}`);
}

// MARK: page.js

{
  const { on, run } = await page("/plain");
  const { frameTree } = await on("Page.getFrameTree");
  const worlds = [];
  for (const frame of [frameTree.frame, ...frameTree.childFrames.map((c) => c.frame)]) worlds.push((await on("Page.createIsolatedWorld", { frameId: frame.id, worldName: "cra" })).executionContextId);
  const agent = readFileSync(join(folder, "page.js"), "utf8");
  // What the shell does, with words in capitals for a translation; links swap places when `swaps`.
  const capitals = (html) => html.replace(/<[^>]*>|&\w+;|[^<&]+/g, (part) => (/^[<&]/.test(part) ? part : part.toUpperCase()));
  const asked = [];
  async function round(gen, translate = capitals) {
    let count = 0;
    for (const world of worlds) {
      const said = await run(`globalThis.__craTranslate?.take(${gen}) || "new"`, world);
      if (said === "new") { await run(`${agent};__craTranslate.start(${gen}, "en", false)`, world); continue; }
      const { u } = JSON.parse(said);
      count += u.length;
      asked.push(...u.map(([, html]) => html));
      if (u.length) await run(`__craTranslate.put(${gen}, ${JSON.stringify(u.map(([id, html]) => [id, translate(html)]))})`, world);
    }
    return count;
  }
  const settle = async (gen, translate) => { for (let quiet = 0; quiet < 3;) { quiet = (await round(gen, translate)) ? 0 : quiet + 1; await wait(60); } };
  const text = (id) => run(`document.getElementById(${JSON.stringify(id)}).textContent`);
  await run(`globalThis.before = document.body.innerHTML; globalThis.nodes = ["a", "i", "img", "brk"].map((id) => document.getElementById(id)); globalThis.clicks = 0; document.getElementById("i").onclick = () => clicks++; globalThis.first = document.getElementById("p").firstChild; 0`);
  await settle(1);
  is("the heading, its spaces kept", await text("h"), "  BONJOUR LE MONDE  ");
  is("a sentence is asked whole, its markup numbered", asked.includes(`Voici <b i="0">un <b i="1">bon</b> lien</b> et <img i="2"> une image.`), true);
  is("the sentence", await run(`document.getElementById("p").innerHTML`), `VOICI <a id="a" href="#x">UN <i id="i">BON</i> LIEN</a> ET <img id="img" alt=""> UNE IMAGE.`);
  is("the page's own elements and texts", await run(`["a", "i", "img", "brk"].every((id, n) => document.getElementById(id) === nodes[n]) && document.getElementById("p").firstChild === first && (document.getElementById("i").click(), clicks)`), 1);
  is("links side by side are not a sentence", asked.includes("Accueil") && asked.includes("Contact"), true);
  is("what isn't to be translated", [await text("pre"), await text("no"), await text("en"), await run(`document.getElementById("t").value`)], ["let bonjour = 1;", "Garder ceci", "Already there", "Du texte"]);
  is("text around a block", [await text("mix"), asked.includes("Avant le bloc")], ["AVANT LE BLOCDANS LE BLOCAPRÈS LE BLOC", true]);
  is("a line break", asked.includes(`Une ligne<br i="0">une autre`), true);
  is("markup in the text stays text", [await text("amp"), await run(`document.getElementById("amp").children.length`)], ["FISH & CHIPS <B>", 0]);
  is("lines the author wrote", await text("wrap"), "PREMIER VERS\nSECOND VERS");
  is("shadow roots", await run(`document.getElementById("shadow").shadowRoot.textContent`), "DANS L’OMBRE");
  is("frames", await run(`document.getElementById("frame").contentDocument?.getElementById("f").textContent`), "DANS LE CADRE");
  is("the page's language", await run(`document.documentElement.lang`), "en");
  is("not what is far away", await text("far"), "Tout en bas");
  await run(`scrollTo(0, 5200)`);
  await wait(150);
  await settle(1);
  is("once it comes near", await text("far"), "TOUT EN BAS");
  await run(`scrollTo(0, 0); { const p = document.createElement("p"); p.id = "late"; p.textContent = "Arrivé plus tard"; document.getElementById("h").after(p); document.getElementById("n1").firstChild.data = "Maison"; document.getElementById("p").append(" Et la suite."); } 0`);
  await wait(150);
  await settle(1);
  is("what the page adds or changes", [await text("late"), await text("n1"), await text("p")], ["ARRIVÉ PLUS TARD", "MAISON", "VOICI UN BON LIEN ET  UNE IMAGE. ET LA SUITE."]);
  // A clock-like text that comes back each time isn't asked again.
  const times = asked.length;
  await run(`document.getElementById("n1").firstChild.data = "Maison"; 0`);
  await wait(100);
  await settle(1);
  is("a text already translated", [await text("n1"), asked.length], ["MAISON", times]);
  await run(`document.getElementById("late").remove(); document.getElementById("n1").firstChild.data = "Accueil"; document.getElementById("p").lastChild.data === "" || 0; 0`);
  for (const world of worlds) await run(`__craTranslate.stop()`, world);
  await run(`{ const p = document.getElementById("p"); p.normalize(); p.lastChild.data = p.lastChild.data.replace(" Et la suite.", ""); } 0`);
  is("the page's own words again", [await run(`document.body.innerHTML === before`), await run(`document.documentElement.lang`)], [true, "fr"]);
  is("an answer that comes late", await run(`__craTranslate.put(1, [[1, "X"]])`, worlds[0]), 0);

  // Another order of the words, a link said twice and one left out; right to left.
  await run(`document.getElementById("h").textContent = "Un deux"; document.getElementById("p").innerHTML = '<a id="x">rouge</a> et <b id="y">bleu</b> ici'; 0`);
  const other = { [`<b i="0">rouge</b> et <b i="1">bleu</b> ici`]: `ici <b i="1">bleu</b>, <b i="0">rou</b> et <b i="0">ge</b>`, "Un deux": "<script>alert(1)</script> &lt;i&gt;" };
  const start = (gen, target, rtl) => Promise.all(worlds.map((world) => run(`__craTranslate.start(${gen}, ${JSON.stringify(target)}, ${rtl})`, world)));
  await start(2, "ar", true);
  await settle(2, (html) => other[html] ?? html);
  is("words in another order", await run(`document.getElementById("p").innerHTML`), `ici <b id="y">bleu</b>, <a id="x">rou</a> et <a>ge</a>`);
  is("a translation is never markup", [await run(`document.getElementById("h").children.length`), await text("h")], [0, "<script>alert(1)</script> <i>".replace("<script>", "<script>")]);
  is("right to left", await run(`[document.getElementById("p").dir, getComputedStyle(document.getElementById("p")).direction, document.documentElement.lang]`), ["rtl", "rtl", "ar"]);
  for (const world of worlds) await run(`__craTranslate.stop()`, world);
  is("and back", await run(`[document.getElementById("p").innerHTML, document.getElementById("p").hasAttribute("dir"), document.getElementById("h").textContent]`), [`<a id="x">rouge</a> et <b id="y">bleu</b> ici`, false, "Un deux"]);
}

// MARK: The translator

if (models) {
  const { run } = await page("/");
  const kinds = (pair) => JSON.parse(readFileSync(join(models, pair, "model.json"), "utf8"));
  const pair = (id) => { const m = kinds(id); return { from: m.from, to: m.to, folder: id, files: Object.fromEntries(Object.entries(m.files).map(([kind, file]) => [kind, file.name])) }; };
  await run(`globalThis.jobs = {}; globalThis.w = new Worker("worker.js"); let n = 0;
    w.onmessage = ({ data }) => { const j = jobs[data.n]; if (data.error) return j.done({ error: data.error }); data.texts.forEach((t, i) => (j.out[data.from + i] = t)); if (data.done) j.done({ ms: Math.round(performance.now() - j.at), out: j.out }); };
    globalThis.say = (route, texts) => new Promise((done) => { jobs[++n] = { at: performance.now(), out: [], done }; w.postMessage({ n, route, texts }); }); 0`);
  const say = (route, ...texts) => run(`say(${JSON.stringify(route.map(pair))}, ${JSON.stringify(texts)})`);
  const has = (what, { out, error, ms }, ...patterns) => {
    console.log(`${what}: ${ms} ms, ${error ?? out.join(" | ")}`);
    patterns.forEach((pattern, i) => is(`${what}: ${pattern}`, pattern.test(out?.[i] ?? ""), true));
  };
  has("French to English", await say(["fr-en"], "Le chat dort sur le canapé.", `Voici <b i="0">un mot important</b> dans une <b i="1">phrase <b i="2">bien</b> plus longue</b>.`), /\bcat\b.*\b(sofa|couch)\b/i, /^Here.*<b i="0">.*important.*<\/b>.*<b i="1">.*<\/b>/);
  has("English to French", await say(["en-fr"], "Your text never leaves this computer.", "Fish &amp; chips &lt; 5 pounds"), /texte.*ordinateur/i, /&lt; ?5/);
  has("German to English", await say(["de-en"], "Die Regierung hat gestern neue Maßnahmen beschlossen."), /government.*yesterday|yesterday.*government/i);
  has("German to French, through English", await say(["de-en", "en-fr"], "Guten Morgen! Wie geht es dir?", `Der <b i="0">rote</b> Wagen steht vor dem Haus.`), /^Bonjour/, /voiture.*<b i="0">rouge<\/b>.*maison/i);
  is("text that isn't the markup expected fails, and no more than itself", [Boolean((await say(["fr-en"], "1 < 2 et 3")).error), /cat/i.test((await say(["fr-en"], "Le chat dort.")).out?.[0] ?? "")], [true, true]);
  const long = Array.from({ length: 60 }, (_, i) => `Le numéro ${i} présente les résultats d'une étude menée pendant trois ans par une équipe de chercheurs européens sur les forêts anciennes.`);
  const { ms } = await say(["fr-en"], ...long), words = long.join(" ").split(" ").length;
  console.log(`${words} words in ${ms} ms: ${Math.round(words / ms * 1000)} a second`);
}

console.log(`${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
