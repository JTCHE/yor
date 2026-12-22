// What page translation does inside a page, in Yor's own world of it, one per frame: the shell asks for the next texts
// (`take`), has them translated on the computer, and gives them back (`put`). A text is a block's whole sentence with its links
// and bold words in it, as `<b i="N">`, and comes back into the page's own elements: nothing of the page is replaced, so its
// scripts go on. Texts are given as they come near the screen; what the page adds later follows; `stop` puts its own words back.
(() => {
  if (globalThis.__craTranslate) return;
  const skipped = new Set(["SCRIPT", "STYLE", "NOSCRIPT", "TEXTAREA", "INPUT", "SELECT", "OPTION", "CODE", "PRE", "KBD", "SAMP", "SVG", "MATH", "TEMPLATE", "IFRAME", "OBJECT", "CANVAS", "VIDEO", "AUDIO"]);
  // Texts given at once, and their characters; times the page may rewrite one block before it is left alone; translations kept.
  const most = 40, characters = 2400, rewrites = 30, cached = 2000;
  const letters = /\p{L}/u;
  const word = (language) => (language || "").toLowerCase().split(/[-_]/)[0];

  let now; // { gen, target, rtl, units, of, next, near, watch, holders, counts, tired, roots, set }
  const cache = new Map(); // what a text became, for one the page writes again
  let cacheFor = "";
  let bare; // the translation asked for of a frame with no page in it

  const untouched = (el) => skipped.has(el.tagName.toUpperCase()) || el.isContentEditable || el.getAttribute("translate") === "no" || el.classList.contains("notranslate")
    || (el !== document.documentElement && el.hasAttribute("lang") && word(el.getAttribute("lang")) === word(now.target));
  function outside(node) {
    for (let el = node.nodeType === 1 ? node : node.parentNode ?? node.host; el; el = el.parentNode ?? el.host) if (el.nodeType === 1 && untouched(el)) return true;
    return false;
  }
  const inline = (el) => { const display = getComputedStyle(el).display; return display === "inline" || display === "contents" || display.startsWith("ruby"); };
  /** Inline, and so is all that is in it: part of a sentence. */
  const flows = (el) => inline(el) && !el.shadowRoot && [...el.children].every((child) => untouched(child) || flows(child));
  const says = (node) => (node.nodeType === 3 ? letters.test(node.data) : node.nodeType === 1 && !untouched(node) && [...node.childNodes].some(says));

  // MARK: Finding the texts

  function scan(holder) {
    if (now.tired.has(holder)) return;
    if (holder.shadowRoot) root(holder.shadowRoot);
    let run = [];
    const ends = () => {
      const nodes = run;
      run = [];
      if (!nodes.some(says)) return;
      // Links side by side are a menu, not a sentence; and one element alone is read inside.
      const own = nodes.some((node) => node.nodeType === 3 && node.data.trim()), elements = nodes.filter((node) => node.nodeType === 1);
      if (!own && (elements.length === 1 || elements.every((el) => el.tagName === "A" || el.tagName === "BUTTON"))) return elements.forEach((el) => { if (!untouched(el)) scan(el); });
      add(holder, nodes);
    };
    for (const node of [...holder.childNodes]) {
      if (node.nodeType === 3 || node.nodeType === 8) run.push(node);
      else if (node.nodeType === 1) {
        if (untouched(node) ? inline(node) : flows(node)) run.push(node);
        else {
          ends();
          if (!untouched(node)) scan(node);
        }
      }
    }
    ends();
  }

  function root(node) {
    if (now.roots.has(node)) return;
    now.roots.add(node);
    now.watch.observe(node, { childList: true, characterData: true, subtree: true });
    scan(node);
  }

  function add(holder, nodes) {
    // Read before: by the same text, or by others this one takes the place of.
    const old = new Set();
    let fresh = false;
    const visit = (node) => {
      const unit = now.of.get(node);
      if (unit) { old.add(unit); return; }
      if (node.nodeType === 1) { if (!node.childNodes.length) fresh = true; node.childNodes.forEach(visit); } else if (node.nodeType === 3 && node.data.trim()) fresh = true;
    };
    nodes.forEach(visit);
    if (old.size === 1 && !fresh && [...old][0].holder === holder) return;
    if (old.size) {
      for (const unit of old) restore(unit);
      nodes = nodes.filter((node) => node.parentNode === holder);
      if (!nodes.some(says)) return;
    }
    const unit = { id: ++now.next, holder, nodes, elements: [], kept: [], added: [], state: "far" };
    unit.html = write(unit, holder, nodes).trim();
    // The translator moves the spaces beside what it doesn't read.
    for (const [, before, number, after] of unit.html.matchAll(/(^|\s)?<img i="(\d+)">(?=($|\s)?)/g)) Object.assign(unit.elements[Number(number)], { before: before === " ", after: after === " " });
    now.units.set(unit.id, unit);
    let box = holder.nodeType === 1 ? holder : holder.host;
    while (box?.parentElement && getComputedStyle(box).display === "contents") box = box.parentElement;
    if (!box) return;
    if (!now.holders.has(box)) now.holders.set(box, new Set());
    now.holders.get(box).add(unit);
    // Again when it is watched already: the observer tells at once where it is.
    now.near.unobserve(box);
    now.near.observe(box);
    unit.box = box;
  }

  const escaped = (text) => text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  /** The nodes as the translator reads them; keeps how they were. */
  function write(unit, parent, nodes) {
    const kept = getComputedStyle(parent.nodeType === 1 ? parent : parent.host).whiteSpace.startsWith("pre"); // its lines are the author's
    unit.kept.push({ parent, nodes: [...nodes], texts: nodes.map((node) => (node.nodeType === 1 ? null : node.data)) });
    let html = "";
    for (const node of nodes) {
      now.of.set(node, unit);
      if (node.nodeType === 3) html += escaped(node.data.replace(kept ? /[^\S\n]+/g : /\s+/g, " "));
      else if (node.nodeType === 1) {
        const i = unit.elements.push({ node, parent, whole: false }) - 1;
        if (node.tagName === "BR") { unit.elements[i].whole = true; html += `<br i="${i}">`; }
        else if (untouched(node) || !node.childNodes.length) { unit.elements[i].whole = true; html += `<img i="${i}">`; }
        else html += `<b i="${i}">${write(unit, node, [...node.childNodes])}</b>`;
      }
    }
    return html;
  }

  // MARK: Putting them back

  const entities = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: "\u00a0" };
  const plain = (text) => text.replace(/&(#x?[0-9a-f]+|[a-z]+);/gi, (all, name) => {
    if (name[0] !== "#") return entities[name.toLowerCase()] ?? all;
    const code = /^#x/i.test(name) ? parseInt(name.slice(2), 16) : Number(name.slice(1));
    return code > 0 && code <= 0x10ffff ? String.fromCodePoint(code) : all;
  });

  /** What goes in each parent, in order: a text, or an element's number. No markup is parsed as such: only the numbers count. */
  function read(unit, html) {
    const into = new Map(unit.kept.map(({ parent }) => [parent, []])), open = [unit.holder];
    const seen = new Set();
    html = html.replace(/\s*<img i="(\d+)">\s*/g, (all, number) => { const e = unit.elements[Number(number)]; return e ? `${e.before ? " " : ""}<img i="${number}">${e.after ? " " : ""}` : all; });
    const say = (parent, text) => {
      if (!text) return;
      const list = into.get(parent);
      if (typeof list.at(-1) === "string") list[list.length - 1] += text; else list.push(text);
    };
    for (const [, tag, close, number, text] of html.matchAll(/(<(\/?)(?:b|img|br)(?:\s+i="(\d+)")?[^>]*>)|([^<]+|<)/g)) {
      if (!tag) { say(open.at(-1), plain(text)); continue; }
      if (close) { if (open.length > 1) open.pop(); continue; }
      const element = unit.elements[Number(number)];
      if (!element) { if (tag.startsWith("<b") && !tag.startsWith("<br")) open.push(open.at(-1)); continue; }
      if (!seen.has(number)) { seen.add(number); into.get(element.parent).push(element.node); if (!element.whole) open.push(element.node); continue; }
      if (element.whole) continue;
      // The translation says it in two places: the second is a copy.
      const copy = element.node.cloneNode(false);
      copy.removeAttribute("id");
      into.set(copy, []);
      into.get(element.parent).push(copy);
      unit.added.push(copy);
      now.of.set(copy, unit);
      open.push(copy);
    }
    // One the translation left out stays at the end, with no words.
    for (const { node, parent } of unit.elements) if (!into.get(parent).includes(node)) into.get(parent).push(node);
    return into;
  }

  /** `list` in the place of the nodes there, which stay the page's own: its texts take the new words in turn. */
  function place(unit, parent, held, list) {
    const texts = held.filter((node) => node.nodeType === 3 && node.parentNode === parent), others = held.filter((node) => node.nodeType === 8 && node.parentNode === parent);
    const first = held.find((node) => node.parentNode === parent);
    const mark = held.length ? document.createComment("") : null;
    if (mark) { if (first) parent.insertBefore(mark, first); else parent.append(mark); }
    const put = (node) => { if (mark) parent.insertBefore(node, mark); else parent.append(node); };
    for (const each of list) {
      if (typeof each !== "string") { put(each); continue; }
      const text = texts.shift();
      if (text) { text.data = each; put(text); } else {
        const made = document.createTextNode(each);
        unit.added.push(made);
        now.of.set(made, unit);
        put(made);
      }
    }
    for (const left of texts) { left.data = ""; put(left); }
    for (const left of others) put(left);
    mark?.remove();
  }

  const whole = (unit) => unit.kept.every(({ parent, nodes }) => nodes.every((node) => node.parentNode === parent)) && (unit.holder.isConnected ?? true);

  function show(unit, html) {
    const lead = /^\s*/.exec(firstText(unit))[0], trail = /\s*$/.exec(lastText(unit))[0];
    const into = read(unit, html.trim());
    const top = into.get(unit.holder);
    if (lead) { if (typeof top[0] === "string") top[0] = lead + top[0]; else top.unshift(lead); }
    if (trail) { if (typeof top.at(-1) === "string") top[top.length - 1] += trail; else top.push(trail); }
    for (const [parent, list] of into) place(unit, parent, unit.kept.find((each) => each.parent === parent)?.nodes ?? [], list);
    unit.state = "shown";
    turnRound(unit);
  }
  const firstText = (unit) => (unit.nodes[0].nodeType === 3 ? unit.nodes[0].data : "");
  const lastText = (unit) => (unit.nodes.length > 1 && unit.nodes.at(-1).nodeType === 3 ? unit.nodes.at(-1).data : "");

  /** A language read the other way: the block turns, but not one that lays others out. */
  function turnRound(unit) {
    const el = unit.box;
    if (now.set.has(el)) return;
    const style = getComputedStyle(el);
    if ((style.direction === "rtl") === now.rtl || /flex|grid/.test(style.display) || inline(el)) return;
    set(el, "dir", now.rtl ? "rtl" : "ltr");
  }
  function set(el, name, value) {
    now.set.set(el, { name, was: el.getAttribute(name), is: value });
    el.setAttribute(name, value);
  }

  /** The page's own words again, but where it wrote others since. */
  function restore(unit) {
    for (const node of unit.added) node.remove();
    for (const { parent, nodes, texts } of unit.kept) {
      const here = nodes.filter((node) => node.parentNode === parent);
      if (unit.state === "shown") {
        const mark = document.createComment("");
        if (here.length) {
          let first = here[0];
          for (const node of here) if (node.compareDocumentPosition(first) & 4) first = node;
          parent.insertBefore(mark, first);
          for (const node of here) parent.insertBefore(node, mark);
          mark.remove();
        }
        nodes.forEach((node, i) => { if (texts[i] !== null && !unit.rewritten?.has(node)) node.data = texts[i]; });
      }
      for (const node of nodes) if (now.of.get(node) === unit) now.of.delete(node);
    }
    forget(unit);
  }
  function forget(unit) {
    now.units.delete(unit.id);
    const units = now.holders.get(unit.box);
    units?.delete(unit);
    if (units && !units.size) { now.holders.delete(unit.box); now.near.unobserve(unit.box); }
  }

  // MARK: What the page does meanwhile

  function heard(records) {
    const again = new Set(), broken = new Set();
    const blockOf = (node) => { let at = node; while (at.nodeType === 1 && inline(at) && at.parentNode && at.parentNode.nodeType !== 9) at = at.parentNode; return at; };
    for (const record of records) {
      const unit = now.of.get(record.target);
      if (record.type === "characterData") {
        if (unit) { (unit.rewritten ??= new Set()).add(record.target); broken.add(unit); } else if (record.target.parentNode) again.add(blockOf(record.target.parentNode));
        continue;
      }
      if (unit) broken.add(unit);
      for (const node of record.removedNodes) if (now.of.has(node)) broken.add(now.of.get(node));
      for (const node of record.addedNodes) if (node.isConnected && !unit) again.add(node.nodeType === 1 && !inline(node) ? node : blockOf(record.target));
    }
    for (const unit of [...now.units.values()]) if (!unit.holder.isConnected) { forget(unit); broken.delete(unit); }
    for (const unit of broken) {
      if (!now.units.has(unit.id)) continue;
      restore(unit);
      // A page that puts its own words back each time wins.
      const count = (now.counts.get(unit.holder) ?? 0) + 1;
      now.counts.set(unit.holder, count);
      if (count <= rewrites) again.add(blockOf(unit.holder)); else now.tired.add(unit.holder);
    }
    const within = (node) => { for (let at = node.parentNode; at; at = at.parentNode) if (again.has(at)) return true; return false; };
    for (const holder of again) if (holder.isConnected && !within(holder) && !outside(holder)) scan(holder);
  }
  /** Ours, with none of the page's among them. */
  function quietly(work) {
    const pending = now.watch.takeRecords();
    if (pending.length) heard(pending);
    work();
    now?.watch.takeRecords();
  }

  function stop() {
    if (!now) return 0;
    const count = now.units.size;
    quietly(() => {
      for (const unit of [...now.units.values()].reverse()) restore(unit);
      for (const [el, { name, was, is }] of now.set) if (el.getAttribute(name) === is) { if (was === null) el.removeAttribute(name); else el.setAttribute(name, was); }
    });
    now.watch.disconnect();
    now.near.disconnect();
    now = undefined;
    return count;
  }

  globalThis.__craTranslate = {
    /** `gen`: the shell's number for this translation; an answer with another is late. */
    start(gen, target, rtl) {
      stop();
      if (cacheFor !== target) cache.clear();
      cacheFor = target;
      if (!document.body) { bare = gen; return ""; }
      now = { gen, target, rtl, units: new Map(), of: new WeakMap(), next: 0, holders: new Map(), counts: new WeakMap(), tired: new WeakSet(), roots: new Set(), set: new Map() };
      const mine = now;
      now.watch = new MutationObserver((records) => { if (now === mine) quietlyHeard(records); });
      now.near = new IntersectionObserver((entries) => {
        for (const { target: box, isIntersecting } of entries) for (const unit of mine.holders.get(box) ?? []) {
          if (unit.state === "far" && isIntersecting) unit.state = "near"; else if (unit.state === "near" && !isIntersecting) unit.state = "far";
        }
      }, { rootMargin: "60% 0px 100% 0px" });
      root(document.body);
      if (document.documentElement.hasAttribute("lang") || window === window.top) set(document.documentElement, "lang", target);
      return this.take(gen);
    },
    /** {"u":[[n, text]…], "more": others wait, "out": given and not back} in JSON, what is on the screen first; "" for another translation. */
    take(gen) {
      if (now?.gen !== gen) return bare === gen ? '{"u":[],"more":false,"out":0}' : "";
      const known = [];
      let near = [...now.units.values()].filter((unit) => unit.state === "near");
      near = near.filter((unit) => { if (!cache.has(unit.html)) return true; known.push(unit); return false; });
      if (known.length) quietly(() => { for (const unit of known) if (now.units.has(unit.id) && whole(unit)) show(unit, cache.get(unit.html)); });
      const far = new Map();
      for (const { box } of near) if (!far.has(box)) { const { top, bottom } = box.getBoundingClientRect(); far.set(box, bottom < 0 ? -bottom + innerHeight : top > innerHeight ? top - innerHeight : 0); }
      near.sort((a, b) => far.get(a.box) - far.get(b.box) || a.id - b.id);
      const texts = [];
      let size = 0;
      for (const unit of near) {
        if (texts.length && (texts.length >= most || size + unit.html.length > characters)) break;
        size += unit.html.length;
        unit.state = "asked";
        texts.push([unit.id, unit.html]);
      }
      return JSON.stringify({ u: texts, more: near.length > texts.length, out: [...now.units.values()].filter((unit) => unit.state === "asked").length });
    },
    /** `texts`: [[n, translation]…]; null: it stays as it is. */
    put(gen, texts) {
      if (now?.gen !== gen) return 0;
      let count = 0;
      quietly(() => {
        for (const [id, html] of texts) {
          const unit = now.units.get(id);
          if (!unit || unit.state !== "asked") continue;
          if (typeof html !== "string" || !whole(unit)) { unit.state = "left"; continue; }
          if (cache.size >= cached) cache.delete(cache.keys().next().value);
          cache.set(unit.html, html);
          show(unit, html);
          count++;
        }
      });
      return count;
    },
    stop,
  };
  function quietlyHeard(records) {
    heard(records);
    now.watch.takeRecords();
  }
})();
