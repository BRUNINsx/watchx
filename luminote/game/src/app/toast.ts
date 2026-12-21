/**
 * Minimal app-level toast (Agent 4) for shell messages such as "press back again
 * to exit". Lives in #overlay with class `ln-app-toast` (UI CSS may restyle it).
 */

let el: HTMLDivElement | null = null;
let timer = 0;

export function showToast(text: string, ms = 1800): void {
  const host = document.getElementById("overlay") ?? document.body;
  if (!el) {
    el = document.createElement("div");
    el.className = "ln-app-toast";
    el.setAttribute("role", "status");
    el.style.cssText =
      "position:absolute;left:50%;bottom:max(28px,env(safe-area-inset-bottom));transform:translate(-50%,12px);" +
      "padding:10px 18px;border-radius:999px;background:rgba(11,8,32,.86);color:#eaf6ff;" +
      "font:600 14px/1.2 system-ui,sans-serif;letter-spacing:.02em;border:1px solid rgba(60,242,255,.35);" +
      "box-shadow:0 6px 24px rgba(0,0,0,.45),0 0 18px rgba(60,242,255,.18);opacity:0;pointer-events:none;" +
      "transition:opacity 180ms ease,transform 240ms cubic-bezier(.16,1,.3,1);z-index:40;white-space:nowrap";
  }
  if (!el.isConnected) host.appendChild(el);
  el.textContent = text;
  void el.offsetWidth;
  el.style.opacity = "1";
  el.style.transform = "translate(-50%,0)";
  clearTimeout(timer);
  timer = window.setTimeout(() => {
    if (!el) return;
    el.style.opacity = "0";
    el.style.transform = "translate(-50%,12px)";
  }, ms);
}
