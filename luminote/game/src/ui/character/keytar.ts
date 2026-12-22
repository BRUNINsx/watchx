/**
 * Keytar idol — the user's own character art (design/character/keytar-original.jpg),
 * cut out (rembg isnet-anime) into keytar.webp, plus a painted closed-eye overlay
 * (keytar-blink.webp) for blinking.
 *
 * Same contract as Lumi (docs/WAVE3.md → createIdol). A raster can't be rigged, so
 * life comes from whole-body motion pivoting at the feet: breathing, a slow sway,
 * a beat bounce, spring reactions, an accent aura that pulses on the beat, floating
 * accent notes, and blinking. One rAF loop, time based (springs + BlinkScheduler),
 * paused when hidden/off screen; reduced motion keeps only blinking.
 */
import artUrl from "./keytar.webp";
import blinkUrl from "./keytar-blink.webp";
import { BlinkScheduler, Spring, accentVars, beatBob, beatPulse, mulberry32 } from "./anim";
import { BEATRIX, BLINK_RECT, IDLE_ART as ART, placePose, poseLayer, type BeatrixPose } from "./beatrix";
import type { IdolHandle, IdolOptions, IdolReaction } from "./index";

/** Poses the menu idol can switch to (the rest stay for gameplay/results). */
const STAGE_POSES: BeatrixPose[] = ["ready"];
/** Peace sign of the READY pose (pose px), for the twinkle. */
const READY_HAND = [185, 180] as const;
const NOTE_POOL = 6;
const NOTE_LIFE = 2.4; // s
const NOTE_GLYPHS = ["♪", "♫", "♬", "♩"];

const pct = (v: number, of: number): string => `${((v / of) * 100).toFixed(3)}%`;

let instances = 0;

export function createKeytarIdol(opts: IdolOptions = {}): IdolHandle {
  const n = ++instances;
  const size = opts.size ?? "home";
  const rng = mulberry32(opts.seed ?? ((Date.now() ^ (n * 2654435761)) >>> 0));

  const el = document.createElement("div");
  el.className = `lm-idol lm-idol--${size} lm-idol--keytar`;
  el.setAttribute("aria-hidden", "true");
  el.dataset.size = size;
  const st = el.style;
  st.position = "absolute";
  st.right = size === "home" ? "max(1vw, env(safe-area-inset-right))" : "4vw";
  st.bottom = "0";
  st.height = size === "home" ? "92vh" : "72vh";
  st.aspectRatio = `${ART.w} / ${ART.h}`;
  st.pointerEvents = "none";
  st.userSelect = "none";
  st.contain = "layout style";

  const aura = document.createElement("div");
  aura.style.cssText =
    "position:absolute;left:-18%;right:-18%;top:6%;bottom:-4%;border-radius:50%;" +
    "background:radial-gradient(closest-side, var(--ia-glow, rgba(255,79,163,.42)), transparent 72%);" +
    "filter:blur(2vh);opacity:.55;will-change:opacity,transform;";

  const floor = document.createElement("div");
  floor.style.cssText =
    "position:absolute;left:14%;right:10%;bottom:-1.2%;height:5%;border-radius:50%;" +
    "background:radial-gradient(closest-side, rgba(8,4,20,.55), transparent);";

  const body = document.createElement("div");
  body.style.cssText = "position:absolute;inset:0;transform-origin:52% 100%;will-change:transform;";

  const img = document.createElement("img");
  img.src = artUrl;
  img.alt = "";
  img.decoding = "async";
  img.draggable = false;
  img.style.cssText =
    "position:absolute;inset:0;width:100%;height:100%;display:block;" +
    "filter:drop-shadow(0 0 .9vh var(--ia-d, #7a1a55)) drop-shadow(0 1.2vh 2.4vh rgba(6,3,18,.55));";

  const lids = document.createElement("img");
  lids.src = blinkUrl;
  lids.alt = "";
  lids.decoding = "async";
  lids.draggable = false;
  lids.style.cssText =
    `position:absolute;left:${pct(BLINK_RECT.x, ART.w)};top:${pct(BLINK_RECT.y, ART.h)};` +
    `width:${pct(BLINK_RECT.w, ART.w)};height:${pct(BLINK_RECT.h, ART.h)};opacity:0;`;

  // idle layer (art + blink lids) and the extra poses, crossfaded by data-pose (styles/character.css)
  const idleLayer = document.createElement("div");
  idleLayer.className = "lm-bx__layer";
  idleLayer.dataset.p = "idle";
  idleLayer.style.cssText = "left:0;top:0;width:100%;height:100%;";
  idleLayer.append(img, lids);
  body.append(idleLayer);
  for (const p of STAGE_POSES) {
    const layer = poseLayer(p, "stage");
    const pimg = layer.querySelector("img");
    if (pimg) pimg.style.filter = img.style.filter;
    body.append(layer);
  }
  // READY twinkle by the peace sign
  const rb = placePose("ready", "stage");
  const rs = rb.w / BEATRIX.ready.w;
  const twinkle = document.createElement("span");
  twinkle.className = "lm-bx__twinkle";
  twinkle.style.cssText = "position:absolute;inset:0;z-index:2;font-size:2.4vh;";
  for (let i = 0; i < 2; i++) {
    const tw = document.createElement("i");
    tw.style.left = pct(rb.x + (READY_HAND[0] - 40 + i * 70) * rs, ART.w);
    tw.style.top = pct(rb.y + (READY_HAND[1] - 30 + i * 60) * rs, ART.h);
    twinkle.append(tw);
  }
  el.dataset.pose = "idle";

  const notesLayer = document.createElement("div");
  notesLayer.style.cssText = "position:absolute;inset:0;overflow:visible;";
  const notes: { el: HTMLSpanElement; born: number; x: number; y: number; dx: number; rot: number }[] = [];
  for (let i = 0; i < NOTE_POOL; i++) {
    const s = document.createElement("span");
    s.textContent = NOTE_GLYPHS[i % NOTE_GLYPHS.length]!;
    s.style.cssText =
      "position:absolute;left:0;top:0;font-size:4.2vh;line-height:1;color:var(--ia-l,#ffc0dd);opacity:0;" +
      "text-shadow:0 0 1vh var(--ia,#ff4fa3),0 0 2.4vh var(--ia,#ff4fa3);will-change:transform,opacity;";
    notesLayer.append(s);
    notes.push({ el: s, born: -99, x: 0, y: 0, dx: 0, rot: 0 });
  }
  let noteCursor = 0;

  el.append(aura, floor, body, notesLayer, twinkle);

  // ---- state
  const reducedOpt = !!opts.reducedMotion;
  const mq = typeof matchMedia === "function" ? matchMedia("(prefers-reduced-motion: reduce)") : null;
  const reduced = (): boolean =>
    reducedOpt || !!mq?.matches || document.documentElement.classList.contains("reduce-motion");

  const blink = new BlinkScheduler(rng, 0);
  const tilt = new Spring(7, 0.55);
  const hop = new Spring(14, 0.45);
  const squash = new Spring(18, 0.5);

  let t = 0;
  let last = -1;
  let raf = 0;
  let running = false;
  let visible = typeof IntersectionObserver === "undefined";
  let destroyed = false;

  let beatPhase = 0;
  let bpm = 120;
  let beatSetAt = -10;
  let lastBeatFloor = 0;
  let beatCount = 0;

  let reactKind: IdolReaction | null = null;
  let reactAt = -10;
  let poseTimer = 0;

  let lastBody = "";
  let lastAura = "";
  let lastLids = "";

  function setAccent(hex: string): void {
    const v = accentVars(hex);
    el.style.setProperty("--ia", v.a);
    el.style.setProperty("--ia-d", v.d);
    el.style.setProperty("--ia-l", v.l);
    const m = /^#?([0-9a-f]{6})$/i.exec(v.a);
    const c = m ? parseInt(m[1]!, 16) : 0xff4fa3;
    el.style.setProperty("--ia-glow", `rgba(${c >> 16},${(c >> 8) & 255},${c & 255},.42)`);
  }
  setAccent(opts.accent ?? "#ff4fa3");

  function spawnNote(burst = false): void {
    const nt = notes[noteCursor]!;
    noteCursor = (noteCursor + 1) % NOTE_POOL;
    nt.born = t;
    // emitted from the keytar (left-centre of the art), drifting up and toward the menu
    nt.x = 8 + rng() * 22;
    nt.y = 44 + rng() * 16;
    nt.dx = -(6 + rng() * (burst ? 18 : 10));
    nt.rot = (rng() - 0.5) * 40;
  }

  function update(dt: number): void {
    const still = reduced();
    // blink (also in reduced motion)
    const closed = blink.value(t);
    const lidOp = closed > 0.35 ? "1" : "0";
    if (lidOp !== lastLids) {
      lastLids = lidOp;
      lids.style.opacity = lidOp;
    }

    // beat: extrapolate between setBeat() calls; fade out if the caller stops
    const since = t - beatSetAt;
    const beatAlive = since < 1.5 ? 1 : Math.max(0, 1 - (since - 1.5) / 0.6);
    const phase = beatPhase + since * (bpm / 60);
    const fl = Math.floor(phase);
    if (fl !== lastBeatFloor) {
      lastBeatFloor = fl;
      if (beatAlive > 0.5) {
        beatCount++;
        if (!still && beatCount % 2 === 0) spawnNote();
      }
    }
    const p = phase - fl;
    const slow = bpm > 132 ? beatBob((phase / 2) % 1) : beatBob(p);
    const pulse = beatPulse(p) * beatAlive;

    if (still) {
      const s = "none";
      if (s !== lastBody) {
        lastBody = s;
        body.style.transform = s;
      }
      return;
    }

    // reactions
    const rt = t - reactAt;
    let tiltTarget = 0;
    let hopTarget = 0;
    if (reactKind) {
      switch (reactKind) {
        case "hover":
          if (rt < 1.2) tiltTarget = -1.6;
          break;
        case "select":
          if (rt < 0.5) tiltTarget = -1;
          break;
        case "back":
          if (rt < 0.6) {
            tiltTarget = 1.8;
            hopTarget = -0.6;
          }
          break;
        case "celebrate":
          if (rt < 1.6) tiltTarget = Math.sin(rt * 9) * 1.4;
          break;
      }
      if (rt > 2.4) reactKind = null;
    }
    tilt.step(tiltTarget, dt);
    hop.step(hopTarget, dt);
    squash.step(0, dt);

    const breathe = Math.sin((t * 2 * Math.PI) / 3.8);
    const sway = Math.sin((t * 2 * Math.PI) / 7.3) * 0.55 + Math.sin((t * 2 * Math.PI) / 3.1) * 0.15;
    const bob = slow * beatAlive; // 0..1
    const ty = -(bob * 0.9 + hop.x * 3.2); // % of height
    const sy = 1 + breathe * 0.0055 - squash.x * 0.02 + bob * 0.004;
    const sx = 1 - breathe * 0.002 + squash.x * 0.012;
    const rot = sway + tilt.x;
    const bodyTf = `translate3d(0,${ty.toFixed(3)}%,0) rotate(${rot.toFixed(3)}deg) scale(${sx.toFixed(4)},${sy.toFixed(4)})`;
    if (bodyTf !== lastBody) {
      lastBody = bodyTf;
      body.style.transform = bodyTf;
    }
    const auraOp = (0.42 + pulse * 0.3).toFixed(3);
    const auraTf = `scale(${(1 + pulse * 0.05).toFixed(4)})`;
    const a = auraOp + auraTf;
    if (a !== lastAura) {
      lastAura = a;
      aura.style.opacity = auraOp;
      aura.style.transform = auraTf;
    }

    for (let i = 0; i < NOTE_POOL; i++) {
      const nt = notes[i]!;
      const age = t - nt.born;
      if (age < 0 || age > NOTE_LIFE) {
        if (nt.el.style.opacity !== "0") nt.el.style.opacity = "0";
        continue;
      }
      const k = age / NOTE_LIFE;
      const op = k < 0.15 ? k / 0.15 : 1 - (k - 0.15) / 0.85;
      const x = nt.x + nt.dx * k;
      const y = nt.y - 26 * k;
      nt.el.style.opacity = (op * 0.95).toFixed(3);
      nt.el.style.transform = `translate3d(${x.toFixed(2)}cqw,${y.toFixed(2)}cqh,0) rotate(${(nt.rot * k).toFixed(1)}deg) scale(${(0.7 + k * 0.5).toFixed(3)})`;
    }
  }

  function frame(now: number): void {
    raf = 0;
    if (!running) return;
    const dt = last < 0 ? 0 : Math.min(0.1, (now - last) / 1000);
    last = now;
    t += dt;
    update(dt);
    raf = requestAnimationFrame(frame);
  }
  function start(): void {
    if (running || destroyed) return;
    running = true;
    last = -1;
    raf = requestAnimationFrame(frame);
  }
  function stop(): void {
    running = false;
    if (raf) cancelAnimationFrame(raf);
    raf = 0;
  }
  const sync = (): void => {
    if (destroyed) return;
    if (visible && !document.hidden) start();
    else stop();
  };
  el.style.containerType = "size";

  const io =
    typeof IntersectionObserver !== "undefined"
      ? new IntersectionObserver((entries) => {
          visible = entries[entries.length - 1]!.isIntersecting;
          sync();
        })
      : null;
  io?.observe(el);
  document.addEventListener("visibilitychange", sync);
  update(0);
  sync();

  return {
    el,
    setBeat(phase: number, newBpm: number): void {
      beatPhase = phase - Math.floor(phase);
      lastBeatFloor = 0;
      if (newBpm > 0 && Number.isFinite(newBpm)) bpm = newBpm;
      beatSetAt = t;
    },
    react(kind: IdolReaction): void {
      if (reactKind === kind && t - reactAt < 0.25) return;
      reactKind = kind;
      reactAt = t;
      if (reduced()) return;
      if (kind === "select") {
        hop.v += 9;
        squash.v += 6;
        spawnNote(true);
      } else if (kind === "celebrate") {
        hop.v += 14;
        squash.v += 8;
        for (let i = 0; i < 4; i++) spawnNote(true);
      } else if (kind === "hover") {
        hop.v += 3;
      } else if (kind === "back") {
        blink.trigger(t + 0.2);
      }
    },
    setAccent,
    pose(p: BeatrixPose, holdMs = 0): void {
      if (poseTimer) clearTimeout(poseTimer);
      poseTimer = 0;
      const target = p === "idle" || STAGE_POSES.includes(p) ? p : "idle";
      el.dataset.pose = target;
      if (target !== "idle" && holdMs > 0) {
        poseTimer = window.setTimeout(() => {
          poseTimer = 0;
          el.dataset.pose = "idle";
        }, holdMs);
      }
    },
    destroy(): void {
      destroyed = true;
      if (poseTimer) clearTimeout(poseTimer);
      stop();
      io?.disconnect();
      document.removeEventListener("visibilitychange", sync);
      el.remove();
    },
  };
}
