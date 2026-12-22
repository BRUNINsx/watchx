#!/usr/bin/env node
/**
 * Dev server for the e2e suite: Vite with HMR off, so edits made while a long
 * test runs do not reload the page under test (new page loads still get fresh code).
 *   node e2e/serve.mjs [--port=5190]
 */
import { createServer } from "vite";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const port = Number(process.argv.find((a) => a.startsWith("--port="))?.slice(7) ?? 5190);
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const server = await createServer({ root, configFile: join(root, "vite.config.ts"), server: { port, strictPort: true, host: "127.0.0.1", hmr: false } });
await server.listen();
console.log(`e2e server http://127.0.0.1:${port}/`);
