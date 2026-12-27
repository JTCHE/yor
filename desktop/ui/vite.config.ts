import { svelte } from "@sveltejs/vite-plugin-svelte";
import { defineConfig } from "vitest/config";
import { icons } from "./icons";

// Relative addresses: the engine serves the built files from its own folder.
export default defineConfig({
  base: "./",
  plugins: [svelte(), icons()],
  // The browsers' logos and the fonts are the Mac app's own (resources/), the mark and the icons are Yor's (desktop/brand).
  server: { fs: { allow: [".", "../../resources", "../brand"] } },
  build: { target: "esnext", modulePreload: false },
  resolve: process.env.VITEST ? { conditions: ["browser"] } : {},
  test: { environment: "jsdom", setupFiles: "./test/setup.ts" },
});
