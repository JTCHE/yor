// Copy, cut, paste, select all and undo with a person's own keys, on an English and a French keyboard: in a page, between a page
// and the interface's fields, and after a click on the interface or a quick Ctrl+Tab, which leave the keyboard to the page.
import { execFileSync } from "node:child_process";
import { go, list, page, pages, picture, quit, real, shown, sleep, start, Target, test, until } from "./browser.mjs";

const fields = (name) => `<title>${name}</title><style>body{margin:0;padding:20px}p,input,textarea{display:block;margin:0 0 20px;font:20px sans-serif;width:260px;height:30px}</style>
  <p id=text>words${name}</p><input id=field><textarea id=area></textarea><a id=link target=_blank href=/peeked>link</a><script>addEventListener("copy", () => window.copies = (window.copies ?? 0) + 1)</script>`;
Object.assign(pages, { "/one": fields("One"), "/two": fields("Two"), "/pane": fields("Pane"), "/peeked": fields("Peeked"), "/little": fields("Little"), "/private": fields("Private") });

test("clipboard_test", async () => {
  const ui = await start();
  const tap = async (...keys) => { for (const k of keys) await real(`tap ${k}`); };
  const C = "Control_L+c", V = "Control_L+v", X = "Control_L+x", A = "Control_L+a", Z = "Control_L+z";
  const value = (on, id) => on.eval(`document.querySelector("#${id}").value`);
  const bar = () => ui.eval(`document.querySelector(".bar input")?.value ?? null`);
  const barIs = (what, open) => until(what, async () => ((await bar()) !== null) === open);
  const keysIn = (what, on) => until(what, () => on.eval("document.hasFocus()"));
  /** An element on the screen, from where the pointer is said to be: a page isn't told its own place. `over`: a point over `on`. */
  const at = async (on, selector, over = [900, 500]) => {
    await on.eval(`window.follows ??= (addEventListener("pointermove", (e) => window.moved = [e.clientX, e.clientY], true), true), window.moved = null`);
    let n = 0;
    const [left, top] = await until(`the pointer is over ${selector}'s page`, async () => {
      const x = over[0] + (n++ % 2);
      await real(`move ${x} ${over[1]}`);
      const seen = await on.eval("window.moved");
      return seen && [x - seen[0], over[1] - seen[1]];
    });
    const [x, y] = await on.eval(`(({ x, y, width, height }) => [x + Math.min(40, width / 2), y + height / 2])(document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect())`);
    return `${Math.round(left + x)} ${Math.round(top + y)}`;
  };
  /** Its words picked by two clicks and copied; `text`: what they are. */
  const copies = async (on, text, over, keys = C) => {
    const place = await at(on, "#text", over);
    await real(`click ${place}`);
    await real(`click ${place}`);
    await until(`${text} is picked`, () => on.eval(`getSelection().toString().trim() === "${text}"`));
    await tap(keys);
  };
  const empty = (on) => on.eval(`document.querySelectorAll("input, textarea").forEach((e) => e.value = "")`);
  const inPage = async (what, on, text, over) => {
    await empty(on);
    await copies(on, text, over);
    await real(`click ${await at(on, "#field", over)}`);
    await tap(V);
    await until(`${what}: Ctrl+C, Ctrl+V in a field`, async () => (await value(on, "field")) === text);
    await tap(A, X);
    await until("Ctrl+A, Ctrl+X", async () => (await value(on, "field")) === "");
    await tap(Z);
    await until("Ctrl+Z", async () => (await value(on, "field")) === text);
    await real(`click ${await at(on, "#area", over)}`);
    await tap(V);
    await until("Ctrl+V in a text area", async () => (await value(on, "area")) === text);
  };
  const withInterface = async (what, on, text) => {
    await empty(on);
    await copies(on, text);
    await tap("Control_L+t");
    await barIs("the command bar opens", true);
    await keysIn("with the keys", ui);
    await tap(V);
    await until(`${what}: the page's words in the command bar`, async () => (await bar()) === text);
    await tap("e", A, C, "Escape", "Escape");
    await barIs("the bar closes", false);
    await real(`click ${await at(on, "#field")}`);
    await tap(V);
    await until("the bar's in the page", async () => (await value(on, "field")) === `${text}e`);
    await tap("Control_L+l");
    await barIs("the address opens", true);
    await keysIn("with the keys", ui);
    await tap(A, X);
    await until("Ctrl+X in the address", async () => (await bar()) === "");
    await tap(V);
    await until("Ctrl+V in it", async () => (await bar()).includes("127.0.0.1"));
    await tap("Escape", "Escape");
    await barIs("it closes", false);
    await real(`click ${await at(on, "#field")}`);
    await tap(A, V);
    await until("the address in the page", async () => (await value(on, "field")).includes("127.0.0.1"));
  };
  /** The keys are the page's with no click in it: what is picked there is copied, and pasted in the field it is in. */
  const keeps = async (what, on, text) => {
    await keysIn(`${what}: the page has the keys`, on);
    await on.eval(`document.activeElement.blur(), getSelection().selectAllChildren(document.querySelector("#text")), window.copies = 0`);
    await tap(C);
    await until("Ctrl+C copies its words", () => on.eval("window.copies === 1"));
    await on.eval(`((f) => { f.value = ""; f.focus(); })(document.querySelector("#field"))`);
    await tap(V);
    await until("Ctrl+V pastes them", async () => (await value(on, "field")).trim() === text);
  };
  const row = (name) => at(ui, `[data-test-row=${name}]`, [200, 600]);

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  const one = await page("/one");
  await until("its tab is shown", async () => (await shown(ui)) === "One");
  await keeps("a page just opened", one, "wordsOne");
  await inPage("English", one, "wordsOne");
  await copies(one, "wordsOne", undefined, "Control_L+Insert");
  await empty(one);
  await real(`click ${await at(one, "#field")}`);
  await tap("Shift_L+Insert");
  await until("Ctrl+Insert, Shift+Insert", async () => (await value(one, "field")) === "wordsOne");
  await withInterface("English", one, "wordsOne");
  execFileSync("setxkbmap", ["fr"]);
  await sleep(500);
  await inPage("French", one, "wordsOne");
  await withInterface("French", one, "wordsOne");
  await tap("Caps_Lock");
  await inPage("Caps Lock", one, "wordsOne");
  await tap("Caps_Lock");

  // The interface only borrows the keyboard for a click.
  await tap("Control_L+t");
  await go(ui, "/two");
  const two = await page("/two");
  await until("a second tab", async () => (await shown(ui)) === "Two");
  await ui.eval(`document.querySelectorAll("nav .title").forEach((e) => e.dataset.testRow = e.textContent)`);
  await real(`click ${await row("Two")}`);
  await keeps("a click on the open tab", two, "wordsTwo");
  await real("click 200 600");
  await keeps("a click on the sidebar's ground", two, "wordsTwo");
  const [x, y] = (await row("One")).split(" ").map(Number);
  await real(`drag ${x} ${y} ${x} 600`);
  await real(`release ${x} 600`);
  let step = 0;
  await until("the pointer moves on, the drag over", async () => { await real(`move ${x + 5 + (step++ % 9)} 560`); return one.eval("document.hasFocus()"); });
  // A tab is chosen on the press, one that is dragged too.
  await keeps("a tab dragged", one, "wordsOne");
  await real(`click ${await row("Two")}`);
  await keeps("a click on a tab", two, "wordsTwo");
  await tap("Control_L+Tab");
  await until("a quick Ctrl+Tab goes to the last tab", async () => (await shown(ui)) === "One");
  await keeps("after it", one, "wordsOne");
  await real(`click ${await at(ui, "[data-address]", [200, 600])}`);
  await until("the address, clicked, has the keys", () => ui.eval(`document.hasFocus() && document.activeElement?.matches("input")`));
  picture("address");
  await tap("Escape", "Escape");
  await keeps("once it closes", one, "wordsOne");

  // The interface's other fields.
  const tell = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  for (const [what, open, field, close] of [["a tab's name", { do: "perform", title: "renameTab" }, `nav input[aria-label="Name"]`, "Escape"], ["Settings' search", { do: "openSettings", title: "general" }, ".seek input", ""]]) {
    await tell(open);
    if (!close) await until("Settings opens", () => ui.eval(`!!document.querySelector(".setting")`)), await tap("Control_L+f");
    const holds = () => ui.eval(`document.querySelector(${JSON.stringify(field)}).value`);
    await until(`${what} has the keys`, () => ui.eval(`document.hasFocus() && document.activeElement?.matches(${JSON.stringify(field)})`));
    await tap("a", "b", A, C, "End", V);
    await until("Ctrl+A, Ctrl+C, Ctrl+V in it", async () => ((v) => v.length > 3 && v.slice(0, v.length / 2) === v.slice(v.length / 2))(await holds()));
    await tap(A, X);
    await until("Ctrl+X", async () => (await holds()) === "");
    await tap(Z);
    await until("Ctrl+Z", async () => (await holds()) !== "");
    if (close) await tap(close); else await tell({ do: "closeSettings" });
  }
  await keeps("once they close", one, "wordsOne");

  // The other places of a page.
  await tap("Control_L+Alt_L+Shift_L+equal");
  await go(ui, "/pane");
  await inPage("a pane", await page("/pane"), "wordsPane", [1000, 500]);
  await tap("Control_L+w");
  await until("the pane closes", () => ui.eval(`!document.querySelector("[data-pane]")`));
  const link = await at(one, "#link");
  await real("down Shift_L");
  await real(`click ${link}`);
  await real("up Shift_L");
  const peeked = await page("/peeked");
  await until("a Peek lands", () => ui.eval(`document.querySelector("[data-peek]")?.dataset.peek === "shown" && !document.querySelector("[data-peek] .page")`));
  await inPage("a Peek", peeked, "wordsPeeked", [780, 500]);
  await tap("Escape");
  await until("it closes", () => ui.eval(`!document.querySelector("[data-peek]")`));
  const known = (await list()).map((t) => t.id);
  for (const [what, keys, path, text] of [["a Little Window", "Control_L+Alt_L+n", "/little", "wordsLittle"], ["an incognito window", "Control_L+Shift_L+n", "/private", "wordsPrivate"]]) {
    await tap(keys);
    const other = await until(`${what} opens`, async () => {
      const found = (await list()).find((t) => t.url.startsWith("chrome://yor") && !known.includes(t.id));
      return found && known.push(found.id) && Target.open(found.webSocketDebuggerUrl);
    });
    await keysIn("with the keys", other);
    if (what.includes("incognito") && !(await other.eval(`!!document.querySelector(".bar input")`))) await tap("Control_L+t");
    await go(other, path);
    await inPage(what, await page(path), text, [900, 420]);
  }
  await quit();
});
