import { defineConfig } from "vite";
import { fileURLToPath } from "node:url";

// Relative base so the build works from file://, the Android WebViewAssetLoader
// (https://appassets.androidplatform.net/assets/game/) and a future desktop shell.
export default defineConfig({
  base: "./",
  resolve: { alias: { "@": fileURLToPath(new URL("./src", import.meta.url)) } },
  build: {
    target: "es2022",
    outDir: "dist",
    assetsInlineLimit: 0,
    sourcemap: false,
    cssCodeSplit: false,
  },
  test: { include: ["tests/**/*.test.ts"], environment: "node" },
});
