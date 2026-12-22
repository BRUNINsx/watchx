/** Editor harness server without HMR/file watching (other agents edit files concurrently). */
import { defineConfig, mergeConfig } from "vite";
import base from "../../vite.config";

export default mergeConfig(
  base,
  defineConfig({
    root: new URL("../..", import.meta.url).pathname,
    server: { hmr: false, watch: null, port: 5191, host: "127.0.0.1" },
  }),
);
