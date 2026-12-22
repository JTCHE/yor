// The first thing said to the shell: which language Cra is in. Its translations come once, as a state's `texts`.
import type { Host, ShellState, WindowTold } from "./host";
import { install } from "./l10n";

/** How long the translations are waited for: without them the interface opens in English. */
const patience = 3000;

/** `host` once its language is in place, telling what it told meanwhile to whoever listens next. */
export function translated(host: Host): Promise<Host> {
  let state: ShellState | undefined, place: WindowTold | undefined;
  let told: ((s: ShellState) => void) | undefined, placed: ((w: WindowTold) => void) | undefined;
  return new Promise((done) => {
    let settled = false, asked = false;
    const finish = (language?: string, texts?: Record<string, string>) => {
      if (settled) return;
      settled = true;
      install(language, texts);
      document.documentElement.lang = language && language !== "pseudo" ? language : "en";
      done({
        send: host.send,
        listen: (listener) => { told = listener; if (state) listener(state); },
        ...(host.window ? { window: (listener: (w: WindowTold) => void) => { placed = listener; if (place) listener(place); } } : {}),
      });
    };
    host.window?.((w) => { place = w; placed?.(w); });
    host.listen((s) => {
      const { texts, ...rest } = s;
      state = rest;
      if (!settled) {
        if (!s.language) finish(); else if (texts) finish(s.language, texts);
        else if (!asked) { asked = true; setTimeout(finish, patience); host.send({ do: "texts" }); }
      }
      told?.(rest);
    });
  });
}
