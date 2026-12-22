import { mount } from "svelte";
// The nearest free font to the Mac's, so its widths hold on a computer without either.
import "@fontsource-variable/inter/opsz.css";
import "./look.css";
import "./app.css";
import { demoHost } from "./demo";
import { engineHost } from "./host";
import { translated } from "./translated";

// After the language is known: what the interface's files keep as they load is in it too.
void translated(engineHost() ?? demoHost()).then(async (host) => mount((await import("./App.svelte")).default, { target: document.body, props: { host } }));
