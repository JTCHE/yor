import { mount } from "svelte";
import App from "./App.svelte";
// The nearest free font to the Mac's, so its widths hold on a computer without either.
import "@fontsource-variable/inter/opsz.css";
import "./look.css";
import "./app.css";
import { demoHost } from "./demo";
import { engineHost } from "./host";

mount(App, { target: document.body, props: { host: engineHost() ?? demoHost() } });
