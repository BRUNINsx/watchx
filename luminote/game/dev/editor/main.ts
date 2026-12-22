/** Editor harness: real AppContext from startApp(), editor screen registered over the placeholder. */
import { startApp } from "@/app/app";
import { createEditorScreen } from "@/editor";

const ctx = await startApp();
const dbg = window.__luminote!;
dbg.router.register({ editor: createEditorScreen(ctx) });
await dbg.router.go("editor", undefined, "fade");
(window as unknown as { __editorReady?: boolean }).__editorReady = true;
