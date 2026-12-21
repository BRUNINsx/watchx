/**
 * Cover/brand art page (dev only). Renders a scene with the real renderer into
 * the square/wide canvas at a fixed moment, then the HTML typography overlay is
 * captured by tools/covers/make-covers.mjs.
 *   cover.html?art=yozakura-signal | hyperlane-2099 | hoshizora-orbit | splash
 */
import { createRenderer } from "../../src/render/index";

interface Art {
  scene: string;
  t: number;
  beat: number;
  par: [number, number];
  html: string;
  w: number;
  h: number;
}

const ARTS: Record<string, Art> = {
  "yozakura-signal": {
    scene: "neon-city",
    t: 31.4,
    beat: 0.02,
    par: [0.6, 0.2],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame"></div>
      <div class="jp-vert">夜桜シグナル</div>
      <div class="block bl">
        <div class="kicker">LUMINOTE SOUND LAB · 128 BPM</div>
        <div class="title t-sakura">YOZAKURA<br/>SIGNAL</div>
      </div>`,
  },
  "hyperlane-2099": {
    scene: "cyber-grid",
    t: 12.2,
    beat: 0.01,
    par: [0, 0],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame cyan"></div>
      <div class="block top-c">
        <div class="kicker c">LUMINOTE SOUND LAB · 150 BPM</div>
      </div>
      <div class="block bottom-c">
        <div class="title t-cyber">HYPERLANE</div>
        <div class="num">2099</div>
      </div>`,
  },
  "hoshizora-orbit": {
    scene: "cosmos",
    t: 44.0,
    beat: 0.05,
    par: [-0.4, 0.3],
    w: 1024,
    h: 1024,
    html: `
      <div class="frame violet"></div>
      <svg class="orbit" viewBox="0 0 1024 1024"><ellipse cx="560" cy="430" rx="400" ry="120" transform="rotate(-14 560 430)" /></svg>
      <div class="block tr">
        <div class="kicker r">LUMINOTE SOUND LAB · 100 BPM</div>
        <div class="title t-cosmos">HOSHIZORA<br/>ORBIT</div>
        <div class="jp">星空オービット</div>
      </div>`,
  },
  splash: {
    scene: "aurora-peaks",
    t: 26.0,
    beat: 0.1,
    par: [0, 0],
    w: 1920,
    h: 1080,
    html: `
      <div class="splash">
        <div class="logo" id="logo-slot"></div>
        <div class="tag">Toque no ritmo da luz</div>
      </div>`,
  },
};

const q = new URLSearchParams(location.search);
const art = ARTS[q.get("art") ?? "yozakura-signal"];
document.documentElement.style.setProperty("--w", art.w + "px");
document.documentElement.style.setProperty("--h", art.h + "px");
document.getElementById("overlay")!.innerHTML = art.html;
const canvas = document.getElementById("stage") as HTMLCanvasElement;
const r = createRenderer(canvas);
r.setQuality({ quality: "ultra", renderScale: 1, particles: "high", reduceEffects: false, reduceFlashing: false });
r.setScene(art.scene, { fadeMs: 0 });
let n = 0;
function loop() {
  r.frame(16, { timeSec: art.t, beat: art.beat, bpm: 120, energy: 0.8, intensity: 1, parallax: art.par, flash: 0 });
  if (++n === 30) {
    document.fonts.ready.then(() => ((window as unknown as { __ready: boolean }).__ready = true));
  }
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
