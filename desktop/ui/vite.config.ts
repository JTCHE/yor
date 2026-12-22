import { svelte } from "@sveltejs/vite-plugin-svelte";
import { defineConfig } from "vitest/config";
import { icons } from "./icons";

// Relative addresses: the engine serves the built files from its own folder.
export default defineConfig({
  base: "./",
  plugins: [svelte(), icons()],
  // The logos and the mark are the Mac app's own (resources/).
  server: { fs: { allow: [".", "../../resources"] } },
  build: { target: "esnext", modulePreload: false },
  resolve: process.env.VITEST ? { conditions: ["browser"] } : {},
  test: { environment: "jsdom" },
});
