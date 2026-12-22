// Yor's translator: Bergamot (Marian compiled to WebAssembly, SIMD included), Mozilla's build and models, as Firefox runs them.
// It lives in a worker of chrome://yor-translator, a page of its own process with no network, so a long text holds up no
// page and the memory goes back with the process. scripts/fetch-bergamot.sh brings the two bergamot-translator files.
/* global importScripts, loadBergamot, fzstd */
importScripts("fzstd.js", "bergamot-translator.js");

// Marian's own needs, by file (Firefox's MODEL_FILE_ALIGNMENTS).
const alignment = { model: 256, lex: 64, vocab: 64, srcvocab: 64, trgvocab: 64 };
// Characters handed to the engine at once: it answers nothing, and can't be stopped, before it is done with them.
const slice = 600;
// Pairs kept in memory: two languages through English and back.
const kept = 2;

let starting, bergamot, service;
/** By pair, the last used last. @type {Map<string, object>} */
const models = new Map();
/** @type {{ n: number, route: object[], texts: string[], next: number }[]} */
let jobs = [];
let running = false;

/** One of its own files. Not by `fetch`, which chrome:// addresses don't have. @returns {Promise<ArrayBuffer>} */
const file = (name) => new Promise((resolve, reject) => {
  const ask = new XMLHttpRequest(), none = () => reject(new Error(`no file ${name}`));
  ask.open("GET", name);
  ask.responseType = "arraybuffer";
  ask.onload = () => (ask.status < 400 && ask.response?.byteLength ? resolve(ask.response) : none());
  ask.onerror = none;
  ask.send();
});

function start() {
  starting ??= file("bergamot-translator.wasm").then((wasmBinary) => new Promise((resolve, reject) => {
    const made = loadBergamot({
      wasmBinary,
      // It grows as it needs to.
      INITIAL_MEMORY: 41_943_040,
      print() {},
      // It answers nothing any more: the next text starts another.
      onAbort(why) {
        starting = undefined;
        models.clear();
        reject(new Error(`the engine stopped: ${why}`));
      },
      // `made` is there on the next turn.
      onRuntimeInitialized: () => Promise.resolve().then(() => {
        bergamot = made;
        service = new bergamot.BlockingService({ cacheSize: 0 });
        resolve();
      }),
    });
  })).catch((error) => {
    starting = undefined;
    throw error;
  });
  return starting;
}

async function read(name) {
  const bytes = new Uint8Array(await file(`models/${name}`));
  return name.endsWith(".zst") ? fzstd.decompress(bytes) : bytes;
}

/** `pair`: { from, to, folder, files: { model, lex, vocab | srcvocab and trgvocab } }, the names of its files. */
async function model(pair) {
  const key = pair.folder;
  let found = models.get(key);
  if (!found) {
    await start();
    const held = {};
    await Promise.all(Object.entries(pair.files).map(async ([kind, name]) => {
      const bytes = await read(`${pair.folder}/${name}`);
      held[kind] = new bergamot.AlignedMemory(bytes.byteLength, alignment[kind]);
      held[kind].getByteArrayView().set(bytes);
    }));
    const vocabs = new bergamot.AlignedMemoryList();
    for (const kind of held.vocab ? ["vocab"] : ["srcvocab", "trgvocab"]) vocabs.push_back(held[kind]);
    const config = {
      "beam-size": 1, normalize: "1.0", "word-penalty": 0, "max-length-break": 128, "mini-batch-words": 1024, workspace: 128, "max-length-factor": "2.0",
      "skip-cost": true, "cpu-threads": 0, quiet: true, "quiet-translation": true,
      "gemm-precision": pair.files.model.includes("intgemm8.bin") ? "int8shiftAll" : "int8shiftAlphaAll", alignment: "soft",
    };
    found = new bergamot.TranslationModel(pair.from, pair.to, Object.entries(config).map((each) => each.join(": ")).join("\n") + "\n", held.model, held.lex ?? null, vocabs, null);
    // The model has taken their bytes: these are what is left of them.
    for (const memory of Object.values(held)) memory.delete();
    vocabs.delete();
    // The two of a route are asked for together.
    while (models.size >= kept) {
      const [old, gone] = models.entries().next().value;
      models.delete(old);
      gone.delete();
    }
  }
  models.delete(key);
  models.set(key, found);
  return found;
}

function translate(route, texts) {
  const messages = new bergamot.VectorString(), options = new bergamot.VectorResponseOptions();
  let answers;
  try {
    for (const text of texts) {
      messages.push_back(text);
      options.push_back({ qualityScores: false, alignment: true, html: true });
    }
    answers = route.length === 1 ? service.translate(route[0], messages, options) : service.translateViaPivoting(route[0], route[1], messages, options);
    return texts.map((_, i) => answers.get(i).getTranslatedText());
  } finally {
    if (starting) for (const each of [messages, options, answers]) each?.delete();
  }
}

// Lets the messages that came meanwhile in: a job dropped, or one that goes first.
const turn = () => new Promise((resolve) => {
  const { port1, port2 } = new MessageChannel();
  port1.onmessage = () => { port1.close(); resolve(); };
  port2.postMessage(0);
});

async function run() {
  if (running) return;
  running = true;
  while (jobs.length) {
    const job = jobs[0];
    try {
      const route = [];
      for (const pair of job.route) route.push(await model(pair));
      const from = job.next;
      let size = 0;
      while (job.next < job.texts.length && (job.next === from || size + job.texts[job.next].length <= slice)) size += job.texts[job.next++].length;
      const texts = translate(route, job.texts.slice(from, job.next));
      if (jobs.includes(job)) postMessage({ n: job.n, from, texts, done: job.next === job.texts.length });
      if (job.next === job.texts.length) jobs = jobs.filter((each) => each !== job);
    } catch (error) {
      jobs = jobs.filter((each) => each !== job);
      postMessage({ n: job.n, error: String(error?.message ?? error) });
    }
    await turn();
  }
  running = false;
}

onmessage = ({ data }) => {
  if (data.do === "drop") jobs = jobs.filter((each) => each.n !== data.n);
  else {
    // What was asked last goes first: it is what the person looks at now.
    jobs.unshift({ n: data.n, route: data.route, texts: data.texts, next: 0 });
    run();
  }
};
