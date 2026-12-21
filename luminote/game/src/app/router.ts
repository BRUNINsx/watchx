/**
 * Router (Agent 4): screen registry, history stack and transition sequencing.
 *
 * Sequencing (ARCHITECTURE §9):
 *   transition.run(kind, async () => { await old.exit(to); old.unmount(); await next.mount(params) })
 *   then await next.enter(from)
 * Input is locked (#screens[data-transitioning] → pointer-events:none) while a
 * navigation runs. A navigation requested meanwhile is queued (latest wins; a
 * repeated request for the same target is dropped, e.g. double taps).
 *
 * History: "home" is the root (clears the stack). Transient screens (boot, title,
 * play, results) are never pushed, so back from results returns to the library.
 */

import type { Router, Screen, ScreenId, TransitionKind, TransitionLayer } from "@/contracts";

const ROOTS: ReadonlySet<ScreenId> = new Set<ScreenId>(["home"]);
const TRANSIENT: ReadonlySet<ScreenId> = new Set<ScreenId>(["boot", "title", "play", "results"]);

const EXIT_TIMEOUT_MS = 4000;
const ENTER_TIMEOUT_MS = 4000;
const MOUNT_TIMEOUT_MS = 20000;

export interface RouterHooks {
  /** Right after the new screen is mounted (still covered by the transition). */
  afterSwap?(from: ScreenId | null, to: ScreenId): void;
  /** After the enter animation finished (input unlocked). */
  afterEnter?(from: ScreenId | null, to: ScreenId): void;
  /** A navigation failed (mount threw…). */
  onError?(to: ScreenId, err: unknown): void;
}

interface Pending {
  id: ScreenId;
  params: unknown;
  kind: TransitionKind;
  resolve: () => void;
  promise: Promise<void>;
}

function withTimeout(p: void | Promise<void>, ms: number, label: string): Promise<void> {
  if (!p || typeof (p as Promise<void>).then !== "function") return Promise.resolve();
  return new Promise<void>((resolve, reject) => {
    const timer = window.setTimeout(() => {
      console.warn(`[router] ${label} demorou mais de ${ms} ms; seguindo em frente`);
      resolve();
    }, ms);
    (p as Promise<void>).then(
      () => {
        clearTimeout(timer);
        resolve();
      },
      (err: unknown) => {
        clearTimeout(timer);
        reject(err);
      },
    );
  });
}

export class AppRouter implements Router {
  private screens: Partial<Record<ScreenId, Screen>> = {};
  private cur: ScreenId | null = null;
  private activeScreen: Screen | null = null;
  private stack: ScreenId[] = [];
  private busy = false;
  private inflightTo: ScreenId | null = null;
  private inflight: Promise<void> = Promise.resolve();
  private queued: Pending | null = null;

  constructor(
    private readonly host: HTMLElement,
    private readonly transition: TransitionLayer,
    private readonly hooks: RouterHooks = {},
  ) {}

  register(screens: Partial<Record<ScreenId, Screen>>): void {
    this.screens = { ...this.screens, ...screens };
  }

  has(id: ScreenId): boolean {
    return this.screens[id] !== undefined;
  }

  get current(): ScreenId | null {
    return this.cur;
  }

  /** Screen whose update() the loop should call (null while swapping). */
  get active(): Screen | null {
    return this.activeScreen;
  }

  get transitioning(): boolean {
    return this.busy;
  }

  canGoBack(): boolean {
    return this.stack.some((id) => this.screens[id] !== undefined);
  }

  /** Copy of the history stack (oldest first). */
  history(): ScreenId[] {
    return [...this.stack];
  }

  go<P>(id: ScreenId, params?: P, transition: TransitionKind = "fade"): Promise<void> {
    if (!this.screens[id]) {
      console.warn(`[router] tela "${id}" não existe`);
      return Promise.resolve();
    }
    if (this.busy) {
      if (this.queued) {
        this.queued.id = id;
        this.queued.params = params;
        this.queued.kind = transition;
        return this.queued.promise;
      }
      if (this.inflightTo === id) return this.inflight; // double tap
      let resolve!: () => void;
      const promise = new Promise<void>((r) => (resolve = r));
      this.queued = { id, params, kind: transition, resolve, promise };
      return promise;
    }
    return this.navigate(id, params, transition, "push");
  }

  back(): Promise<void> {
    if (this.busy) return this.inflight;
    while (this.stack.length) {
      const prev = this.stack.pop()!;
      if (this.screens[prev]) return this.navigate(prev, undefined, "slide-right", "back");
    }
    return Promise.resolve();
  }

  private navigate(id: ScreenId, params: unknown, kind: TransitionKind, mode: "push" | "back"): Promise<void> {
    this.inflight = this.run(id, params, kind, mode);
    return this.inflight;
  }

  private async run(id: ScreenId, params: unknown, kind: TransitionKind, mode: "push" | "back"): Promise<void> {
    const next = this.screens[id]!;
    const from = this.cur;
    const old = from ? (this.screens[from] ?? null) : null;

    this.busy = true;
    this.inflightTo = id;
    this.host.setAttribute("data-transitioning", "");
    (document.activeElement as HTMLElement | null)?.blur?.();

    if (mode === "push") {
      if (ROOTS.has(id)) this.stack = [];
      else {
        const at = this.stack.indexOf(id);
        if (at >= 0) this.stack.length = at;
        if (from && from !== id && !TRANSIENT.has(from) && this.stack[this.stack.length - 1] !== from) {
          this.stack.push(from);
        }
      }
    }

    let swapped = false;
    let failed: unknown = null;
    const swap = async (): Promise<void> => {
      if (swapped) return;
      swapped = true;
      if (old) {
        try {
          await withTimeout(old.exit(id), EXIT_TIMEOUT_MS, `${old.id}.exit`);
        } catch (err) {
          console.error(`[router] ${old.id}.exit falhou`, err);
        }
        this.activeScreen = null;
        try {
          old.unmount();
        } catch (err) {
          console.error(`[router] ${old.id}.unmount falhou`, err);
        }
        old.el.remove();
      }
      this.cur = id;
      if (!next.el.isConnected) this.host.appendChild(next.el);
      await withTimeout(next.mount(params), MOUNT_TIMEOUT_MS, `${id}.mount`);
      this.activeScreen = next;
      try {
        this.hooks.afterSwap?.(from, id);
      } catch (err) {
        console.error("[router] afterSwap", err);
      }
    };

    try {
      try {
        await this.transition.run(kind, swap);
      } catch (err) {
        if (swapped) throw err;
        console.error("[router] transição falhou; trocando sem animação", err);
      }
      if (!swapped) await swap();
      await withTimeout(next.enter(from), ENTER_TIMEOUT_MS, `${id}.enter`);
    } catch (err) {
      failed = err;
      console.error(`[router] falha ao abrir "${id}"`, err);
    } finally {
      this.busy = false;
      this.inflightTo = null;
      this.host.removeAttribute("data-transitioning");
    }

    if (failed) {
      this.hooks.onError?.(id, failed);
      const fallback: ScreenId | null = id !== "home" && this.screens.home ? "home" : null;
      if (fallback && !this.queued) {
        void this.navigate(fallback, undefined, "fade", "push");
        return;
      }
    } else {
      try {
        this.hooks.afterEnter?.(from, id);
      } catch (err) {
        console.error("[router] afterEnter", err);
      }
    }

    const q = this.queued;
    if (q) {
      this.queued = null;
      const p = this.navigate(q.id, q.params, q.kind, "push");
      void p.then(q.resolve, q.resolve);
    }
  }
}
