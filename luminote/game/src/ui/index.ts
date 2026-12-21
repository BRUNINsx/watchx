// STUB (lead) — Agent 3 replaces this with the real UI (screens, CSS, transitions).
import type { AppContext, Screen, ScreenId, TransitionLayer } from "../contracts";

export function installUi(): void {}

export function createScreens(_ctx: AppContext): Partial<Record<ScreenId, Screen>> {
  const el = document.createElement("div");
  el.textContent = "Luminote — UI em construção";
  el.style.cssText = "position:absolute;inset:0;display:grid;place-items:center;color:#eaf6ff;font:600 24px system-ui";
  const title: Screen = {
    id: "title",
    el,
    mount() {},
    enter: async () => {},
    exit: async () => {},
    unmount() {},
  };
  return { title };
}

export function createTransitionLayer(_el: HTMLElement): TransitionLayer {
  return { run: async (_k, swap) => swap() };
}
