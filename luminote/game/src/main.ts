/**
 * Luminote entry point (Agent 4). Boots the app; on a fatal error shows a
 * readable message on the boot splash instead of a blank screen.
 */

import { startApp } from "./app/app";
import { t } from "./app/i18n";

function showFatal(err: unknown): void {
  console.error("[luminote] falha fatal na inicialização", err);
  const boot = document.getElementById("boot");
  if (!boot) return;
  boot.classList.remove("is-done");
  const msg = document.createElement("div");
  msg.className = "boot-error";
  msg.textContent = `${t("app.error.fatal")}\n\n${err instanceof Error ? err.message : String(err)}`;
  boot.replaceChildren(msg);
}

window.addEventListener("unhandledrejection", (e) => {
  console.error("[luminote] promessa rejeitada sem tratamento", e.reason);
});

startApp().catch(showFatal);
